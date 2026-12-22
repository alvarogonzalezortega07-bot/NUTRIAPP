import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:cryptography/cryptography.dart';

import 'marca_modelo.dart';

/// Descarga resistente (modelo de IA y actualizaciones de la app): reanuda donde se quedó (cabecera Range)
/// tras cortes de red, cierres de la app o reinicios, reintenta con espera
/// creciente y verifica la huella SHA-256 publicada en el catálogo antes de
/// darlo por bueno.
/// Descarga de un archivo grande verificado (modelo de IA).
abstract interface class Descarga {
  File get destino;
  Future<bool> listo();
  Future<int> descargado();
  Future<void> ejecutar(void Function(int porcentaje) progreso);
}

class DescargaVerificada implements Descarga {
  DescargaVerificada({
    required this.url,
    required this.destino,
    required this.tamano,
    required this.sha256,
  });

  final String url;
  @override
  final File destino;
  final int tamano;
  final String sha256;

  File get _parte => File('${destino.path}.parte');
  File get _verificado => File('${destino.path}.ok');

  /// true si el modelo completo y verificado ya está en el dispositivo.
  /// Si tamaño + mtime + marca coinciden, no se re-hashean los 3,66 GB.
  /// Si el tamaño o el mtime cambiaron, se re-verifica SHA-256 en un aislado.
  @override
  Future<bool> listo() async {
    if (!await destino.exists() || await destino.length() != tamano) {
      return false;
    }
    if (!await _verificado.exists()) return false;
    final marca = MarcaModelo.parsear(await _verificado.readAsString());
    if (marca == null || marca.sha256 != sha256.toLowerCase()) return false;
    final mtime = (await destino.lastModified()).millisecondsSinceEpoch;
    if (marca.coincideSinRehash(
      shaEsperado: sha256,
      tamanoArchivo: tamano,
      mtimeArchivoMs: mtime,
    )) {
      if (marca.esLegado) {
        await _escribirMarca(mtime);
      }
      return true;
    }
    if (!marca.requiereRehash(tamanoArchivo: tamano, mtimeArchivoMs: mtime)) {
      return false;
    }
    return revalidar();
  }

  /// Recalcula SHA-256 del archivo ya presente (tamaño correcto) y actualiza
  /// la marca. No descarga de nuevo.
  Future<bool> revalidar() async {
    if (!await destino.exists() || await destino.length() != tamano) {
      return false;
    }
    final huella = await _calcularHuella(destino.path);
    if (huella != sha256) {
      if (await _verificado.exists()) await _verificado.delete();
      return false;
    }
    await _escribirMarca(
      (await destino.lastModified()).millisecondsSinceEpoch,
    );
    return true;
  }

  Future<void> _escribirMarca(int mtimeMs) => _verificado.writeAsString(
        MarcaModelo(sha256: sha256, tamano: tamano, mtimeMs: mtimeMs)
            .serializar(),
        flush: true,
      );

  /// Bytes ya descargados (para mostrar el progreso al reabrir la app).
  @override
  Future<int> descargado() async {
    if (await listo()) return tamano;
    return await _parte.exists() ? await _parte.length() : 0;
  }

  /// Descarga (o reanuda) y verifica. Emite el porcentaje 0–100.
  @override
  Future<void> ejecutar(void Function(int porcentaje) progreso) async {
    if (await listo()) {
      progreso(100);
      return;
    }
    await destino.parent.create(recursive: true);
    var intentos = 0;
    while (true) {
      try {
        await _tramo(progreso);
        break;
      } on _SinReanudar {
        if (await _parte.exists()) await _parte.delete();
      } on Object {
        intentos++;
        if (intentos > 12) rethrow;
        await Future<void>.delayed(
          Duration(seconds: (2 * intentos).clamp(2, 30)),
        );
      }
    }
    final huella = await _calcularHuella(_parte.path);
    if (huella != sha256) {
      await _parte.delete();
      throw StateError(
        'El modelo descargado no supera la verificación SHA-256.',
      );
    }
    if (await destino.exists()) await destino.delete();
    await _parte.rename(destino.path);
    await _escribirMarca(
      (await destino.lastModified()).millisecondsSinceEpoch,
    );
    progreso(100);
  }

  Future<void> _tramo(void Function(int) progreso) async {
    var desde = await _parte.exists() ? await _parte.length() : 0;
    if (desde >= tamano) return;
    final cliente = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30)
      ..idleTimeout = const Duration(seconds: 30);
    try {
      var uri = Uri.parse(url);
      late HttpClientResponse r;
      // Redirecciones manuales para conservar la cabecera Range (Hugging Face
      // redirige a su CDN).
      for (var saltos = 0;; saltos++) {
        final q = await cliente.getUrl(uri);
        q.followRedirects = false;
        q.headers.set(HttpHeaders.userAgentHeader, 'NUTRIAPP/1.0');
        if (desde > 0) q.headers.set(HttpHeaders.rangeHeader, 'bytes=$desde-');
        r = await q.close();
        if (r.isRedirect && saltos < 8) {
          final l = r.headers.value(HttpHeaders.locationHeader);
          await r.drain<void>();
          if (l == null) throw const HttpException('Redirección sin destino');
          uri = uri.resolve(l);
          continue;
        }
        break;
      }
      if (r.statusCode == 200 && desde > 0) {
        await r.drain<void>();
        throw const _SinReanudar(); // el servidor no admite reanudar
      }
      if (r.statusCode == 416) {
        await r.drain<void>();
        return;
      }
      if (r.statusCode != 200 && r.statusCode != 206) {
        await r.drain<void>();
        throw HttpException(
          'Respuesta ${r.statusCode} del servidor de modelos',
        );
      }
      final salida = _parte.openWrite(mode: FileMode.append);
      var ultimo = -1;
      try {
        await for (final trozo in r.timeout(const Duration(seconds: 60))) {
          salida.add(trozo);
          desde += trozo.length;
          final pct = (desde * 99 ~/ tamano).clamp(0, 99);
          if (pct != ultimo) {
            ultimo = pct;
            progreso(pct);
          }
        }
      } finally {
        await salida.flush();
        await salida.close();
      }
      if (desde < tamano) throw const HttpException('Descarga interrumpida');
    } finally {
      cliente.close(force: true);
    }
  }
}

class _SinReanudar implements Exception {
  const _SinReanudar();
}

/// SHA-256 del archivo en un aislado (no bloquea la interfaz).
Future<String> _calcularHuella(String ruta) => Isolate.run(() async {
      final sink = Sha256().newHashSink();
      await for (final b in File(ruta).openRead()) {
        sink.add(b);
      }
      sink.close();
      final h = await sink.hash();
      return h.bytes.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    });

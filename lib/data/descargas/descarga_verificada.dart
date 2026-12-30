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

  /// IA2-13/RA-47: single-flight GLOBAL por destino+huella, como en
  /// Android. El motor crea instancias nuevas en cada consulta; sin
  /// esto, varias consultas concurrentes podían re-hashear 3,66 GB en
  /// paralelo en varios isolates.
  static final _listoGlobal = <String, Future<bool>>{};
  static final _listoConfirmado = <String>{};
  File get _parte => File('${destino.path}.parte');
  File get _verificado => File('${destino.path}.ok');

  /// true si el modelo completo y verificado ya está en el dispositivo.
  /// Si tamaño + mtime + marca coinciden, no se re-hashean los 3,66 GB.
  /// Si el tamaño o el mtime cambiaron, se re-verifica SHA-256 en un aislado.
  @override
  Future<bool> listo() async {
    final clave = '${destino.path}|$sha256|$tamano';
    if (_listoConfirmado.contains(clave)) {
      // Confirmado en esta sesión: solo se comprueba que el archivo
      // sigue presente con su tamaño (1 stat, sin re-hash).
      try {
        return await destino.length() == tamano;
      } on Object {
        return false;
      }
    }
    // IA-04/IA2-13: el single-flight global por destino+huella ya
    // cubre esta instancia (su clave es fija); no hace falta otro.
    return _listoGlobal.putIfAbsent(clave, () => _listoYConfirmar(clave));
  }

  Future<bool> _listoYConfirmar(String clave) async {
    try {
      final ok = await _listoUnaVez();
      if (ok) _listoConfirmado.add(clave);
      return ok;
    } finally {
      _listoGlobal.removeWhere((k, _) => k == clave);
    }
  }

  Future<bool> _listoUnaVez() async {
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
    final mtimeMs = (await destino.lastModified()).millisecondsSinceEpoch;
    final huella = CacheHuellaModelo.obtener(destino.path, tamano, mtimeMs) ??
        await _calcularHuella(destino.path);
    CacheHuellaModelo.guardar(destino.path, tamano, mtimeMs, huella);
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
        // IA-10: 416/200-sin-rango cuenta como intento con espera; un
        // servidor que siempre responde 416 no crea un bucle apretado.
        if (await _parte.exists()) await _parte.delete();
        intentos++;
        if (intentos > 12) {
          throw const HttpException(
            'El servidor no permite reanudar la descarga.',
          );
        }
        await Future<void>.delayed(
          Duration(seconds: (2 * intentos).clamp(2, 30)),
        );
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
    await promoverAtomico(_parte, destino); // IA-08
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
        if (desde == tamano) return;
        throw const _SinReanudar(); // IA-10: se cuenta y se espera
      }
      if (r.statusCode != 200 && r.statusCode != 206) {
        await r.drain<void>();
        throw HttpException(
          'Respuesta ${r.statusCode} del servidor de modelos',
        );
      }
      // IA-09: validar Content-Range/Content-Length antes de escribir.
      validarRespuestaDescarga(
        codigo: r.statusCode,
        desde: desde,
        tamano: tamano,
        contentRange: r.headers.value('content-range'),
        contentLength: r.contentLength,
      );
      final salida =
          _parte.openWrite(mode: desde > 0 ? FileMode.append : FileMode.write);
      var ultimo = -1;
      try {
        await for (final trozo in r.timeout(const Duration(seconds: 60))) {
          // IA-09: cota durante la recepción, no solo al final.
          if (desde + trozo.length > tamano) {
            throw const HttpException(
              'La descarga supera el tamaño esperado del modelo.',
            );
          }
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
      if (desde != tamano) throw const HttpException('Descarga interrumpida');
    } finally {
      cliente.close(force: true);
    }
  }
}

/// IA-09: la respuesta debe declarar exactamente el tramo pedido.
/// 206 exige `Content-Range: bytes desde-(tamano-1)/tamano`; 200 solo
/// desde cero y con longitud total coherente si la declara.
void validarRespuestaDescarga({
  required int codigo,
  required int desde,
  required int tamano,
  String? contentRange,
  int contentLength = -1,
}) {
  if (codigo == 206) {
    final m = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$')
        .firstMatch((contentRange ?? '').trim());
    if (m == null ||
        int.parse(m.group(1)!) != desde ||
        int.parse(m.group(2)!) != tamano - 1 ||
        int.parse(m.group(3)!) != tamano) {
      throw const HttpException('Content-Range no válido en la descarga.');
    }
    if (contentLength >= 0 && contentLength != tamano - desde) {
      throw const HttpException('Content-Length no válido en la descarga.');
    }
  } else if (codigo == 200) {
    if (desde != 0) {
      throw const HttpException('El servidor no admite reanudar.');
    }
    if (contentLength >= 0 && contentLength != tamano) {
      throw const HttpException('Content-Length no válido en la descarga.');
    }
  } else {
    throw HttpException('Respuesta $codigo del servidor de modelos');
  }
}

/// IA-08: promoción sin ventana sin archivo: respaldo del destino, renombrado
/// y restauración si el renombrado falla.
Future<void> promoverAtomico(File parte, File destino) async {
  final respaldo = File('${destino.path}.anterior');
  if (await respaldo.exists()) await respaldo.delete();
  final habiaDestino = await destino.exists();
  if (habiaDestino) await destino.rename(respaldo.path);
  try {
    await parte.rename(destino.path);
  } on Object {
    if (habiaDestino && await respaldo.exists()) {
      await respaldo.rename(destino.path);
    }
    rethrow;
  }
  if (await respaldo.exists()) await respaldo.delete();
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

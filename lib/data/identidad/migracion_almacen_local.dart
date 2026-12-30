import 'dart:convert';
import 'dart:io';

import 'package:cryptography/dart.dart';

import '../../domain/identidad/politica_copia.dart';

/// Pasa el almacén plano de versiones anteriores a `cuentas/local/`.
///
/// Copia, comprueba tamaño y solo entonces retira el origen. `llave_auto.json`
/// se conserva: es el respaldo si falla el Keystore. No toca `modelos/` ni
/// `actualizacion/`. Es idempotente.
abstract final class MigracionAlmacenLocal {
  static const marca = 'cuentas/migracion_local_v1.json';

  static const _archivosClave = [
    RutasCopia.llaveAuto,
    RutasCopia.llaveRespaldo,
    // RA3-SEG-14: la credencial local legada también migra; sin ella
    // la puerta ofrecía crear acceso nuevo sobre datos existentes.
    'credencial_acceso.json',
    'cuarentena_migracion.json',
    'respaldo_clave_invalidado.json',
  ];

  static const _carpetas = [
    RutasCopia.historial,
    RutasCopia.originales,
    RutasCopia.instantaneas,
    RutasCopia.registro,
    '.restauracion_nutriapp',
  ];

  /// PERF-ARQ-01: una sola pasada por raíz y proceso. Antes cada acceso
  /// al almacén repetía listado + escritura con flush de la marca.
  static final _enCurso = <String, Future<void>>{};
  static final _hechas = <String>{};

  static Future<void> aplicar(Directory raiz) {
    final clave = raiz.absolute.path;
    if (_hechas.contains(clave)) return Future<void>.value();
    return _enCurso.putIfAbsent(clave, () async {
      try {
        await _aplicarUnaVez(raiz);
        // RA3-SEG-14: solo se marca hecha si terminó; antes un fallo
        // a mitad quedaba «hecha» para todo el proceso.
        _hechas.add(clave);
      } finally {
        final _ = _enCurso.remove(clave);
      }
    });
  }

  static Future<void> _aplicarUnaVez(Directory raiz) async {
    // RA3-SEG-14: la marca no basta. Si quedaron archivos legados en
    // la raíz (cierre a mitad, conflicto de destino), se procesan
    // aunque la marca exista; antes quedaban huérfanos para siempre
    // y los datos parecían perdidos.
    final marcaPrevia = File('${raiz.path}${Platform.pathSeparator}$marca');
    final hayMarca = await marcaPrevia.exists();
    if (hayMarca && !await _quedaLegado(raiz)) return;
    if (!await raiz.exists()) {
      await raiz.create(recursive: true);
    }
    final destino = Directory(
      '${raiz.path}${Platform.pathSeparator}cuentas${Platform.pathSeparator}local',
    );
    await destino.create(recursive: true);

    final pendientes = <_Movimiento>[];
    await for (final e in raiz.list()) {
      final nombre = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (nombre == RutasCopia.cuentas ||
          nombre == RutasCopia.modelos ||
          nombre == RutasCopia.actualizacion) {
        continue;
      }
      if (e is File &&
          (nombre.endsWith('.cifrado') ||
              nombre.endsWith('.cifrado.tmp') ||
              nombre.endsWith('.cuarentena') ||
              _archivosClave.contains(nombre))) {
        pendientes.add(
          _Movimiento(
            e,
            File('${destino.path}${Platform.pathSeparator}$nombre'),
          ),
        );
      } else if (e is Directory && _carpetas.contains(nombre)) {
        pendientes.add(
          _Movimiento(
            e,
            Directory('${destino.path}${Platform.pathSeparator}$nombre'),
          ),
        );
      }
    }

    for (final m in pendientes) {
      await _moverVerificado(m);
    }

    final marcaArchivo = File(
      '${raiz.path}${Platform.pathSeparator}cuentas${Platform.pathSeparator}migracion_local_v1.json',
    );
    await marcaArchivo.parent.create(recursive: true);
    await marcaArchivo.writeAsString(
      jsonEncode({
        'v': 1,
        'destino': RutasCopia.local,
        'llave_auto_conservada': await File(
              '${destino.path}${Platform.pathSeparator}${RutasCopia.llaveAuto}',
            ).exists() ||
            await File(
              '${raiz.path}${Platform.pathSeparator}${RutasCopia.llaveAuto}',
            ).exists(),
      }),
      flush: true,
    );
  }

  static Future<bool> _quedaLegado(Directory raiz) async {
    if (!await raiz.exists()) return false;
    await for (final e in raiz.list()) {
      final nombre = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (nombre == RutasCopia.cuentas ||
          nombre == RutasCopia.modelos ||
          nombre == RutasCopia.actualizacion) {
        continue;
      }
      if (e is File &&
          (nombre.endsWith('.cifrado') ||
              nombre.endsWith('.cifrado.tmp') ||
              nombre.endsWith('.cuarentena') ||
              _archivosClave.contains(nombre))) {
        return true;
      }
      if (e is Directory && _carpetas.contains(nombre)) return true;
    }
    return false;
  }

  static Future<String> _huellaArchivo(File f) async {
    final hash = const DartSha256();
    final sink = hash.newHashSink();
    await for (final trozo in f.openRead()) {
      sink.add(trozo);
    }
    sink.close();
    final resultado = await sink.hash();
    return resultado.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// Destino ocupado con contenido distinto: el legado se aparta con
  /// marca de tiempo dentro de `cuentas/local/` en vez de quedarse en
  /// la raíz huérfano o pisar el destino (RA3-SEG-14).
  static Future<void> _apartarConflicto(File origen, File destino) async {
    final marca = DateTime.now().millisecondsSinceEpoch;
    final apartado = File('${destino.path}.conflicto_$marca');
    await origen.copy(apartado.path);
    if (await _huellaArchivo(apartado) != await _huellaArchivo(origen)) {
      await apartado.delete();
      throw StateError('La migración no verificó el conflicto apartado.');
    }
    await origen.delete();
  }

  static Future<void> _moverVerificado(_Movimiento m) async {
    if (m.origen is File) {
      final origen = m.origen as File;
      final destino = m.destino as File;
      if (!await origen.exists()) return;
      if (await destino.exists()) {
        // RA3-SEG-14: mismo contenido (hash, no solo tamaño) = legado
        // duplicado y se retira; distinto = se aparta, nunca se pisa
        // el destino ni se abandona el origen en la raíz.
        if (await _huellaArchivo(origen) == await _huellaArchivo(destino)) {
          await origen.delete();
        } else {
          await _apartarConflicto(origen, destino);
        }
        return;
      }
      await destino.parent.create(recursive: true);
      final tmp = File('${destino.path}.migrando');
      await origen.copy(tmp.path);
      if (await tmp.length() != await origen.length()) {
        await tmp.delete();
        throw StateError(
          'La migración de ${origen.path} no conservó el tamaño.',
        );
      }
      await tmp.rename(destino.path);
      if (await destino.length() != await origen.length()) {
        throw StateError(
          'La migración de ${origen.path} no verificó el destino.',
        );
      }
      await origen.delete();
      return;
    }

    final origen = m.origen as Directory;
    final destino = m.destino as Directory;
    if (!await origen.exists()) return;
    await destino.create(recursive: true);
    await for (final e in origen.list(recursive: true)) {
      final rel = e.path.substring(origen.path.length);
      if (e is Directory) {
        await Directory('${destino.path}$rel').create(recursive: true);
      } else if (e is File) {
        final destFile = File('${destino.path}$rel');
        if (await destFile.exists()) {
          if (await _huellaArchivo(e) == await _huellaArchivo(destFile)) {
            await e.delete();
          } else {
            await _apartarConflicto(e, destFile);
          }
          continue;
        }
        await destFile.parent.create(recursive: true);
        final tmp = File('${destFile.path}.migrando');
        await e.copy(tmp.path);
        if (await tmp.length() != await e.length()) {
          await tmp.delete();
          throw StateError('La migración de ${e.path} no conservó el tamaño.');
        }
        await tmp.rename(destFile.path);
        await e.delete();
      }
    }
    if (await origen.exists() && await origen.list().isEmpty) {
      await origen.delete(recursive: true);
    }
  }
}

class _Movimiento {
  const _Movimiento(this.origen, this.destino);
  final FileSystemEntity origen;
  final FileSystemEntity destino;
}

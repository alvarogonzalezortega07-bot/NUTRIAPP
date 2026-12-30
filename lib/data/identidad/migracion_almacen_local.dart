import 'dart:convert';
import 'dart:io';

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
    return _enCurso.putIfAbsent(
      clave,
      () => _aplicarUnaVez(raiz).whenComplete(() {
        final _ = _enCurso.remove(clave);
        _hechas.add(clave);
      }),
    );
  }

  static Future<void> _aplicarUnaVez(Directory raiz) async {
    // Marca presente: la migración ya se hizo en una instalación anterior;
    // no listar ni reescribir nada en cada arranque/acceso.
    final marcaPrevia = File('${raiz.path}${Platform.pathSeparator}$marca');
    if (await marcaPrevia.exists()) return;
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

  static Future<void> _moverVerificado(_Movimiento m) async {
    if (m.origen is File) {
      final origen = m.origen as File;
      final destino = m.destino as File;
      if (!await origen.exists()) return;
      if (await destino.exists()) {
        // El destino ya tiene el archivo: no se pisa. Si el origen es el
        // mismo tamaño, se retira el legado; si no, se deja el origen.
        if (await origen.length() == await destino.length()) {
          await origen.delete();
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
          if (await destFile.length() == await e.length()) {
            await e.delete();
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

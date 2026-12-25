import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'credencial_local.dart';
import 'rutas_almacen.dart';

/// Persistencia del registro Argon2id del acceso local. Nunca guarda la
/// contraseña. El archivo vive en `cuentas/local/` (excluido de Auto Backup).
/// El archivo de credencial existe pero no se puede leer: nunca se
/// ofrece «crear» encima como si no hubiera acceso (SEG-04).
class CredencialCorrupta implements Exception {
  const CredencialCorrupta();
  @override
  String toString() =>
      'El acceso local guardado está dañado. No se ha creado uno nuevo '
      'sobre tus datos.';
}

abstract interface class AlmacenCredencialLocal {
  /// null solo si no hay credencial; [CredencialCorrupta] si existe y
  /// está dañada.
  Future<RegistroCredencialLocal?> leer();
  Future<void> guardar(RegistroCredencialLocal registro);
  Future<void> borrar();
}

class AlmacenCredencialLocalMemoria implements AlmacenCredencialLocal {
  RegistroCredencialLocal? _registro;

  @override
  Future<RegistroCredencialLocal?> leer() async => _registro;

  @override
  Future<void> guardar(RegistroCredencialLocal registro) async =>
      _registro = registro;

  @override
  Future<void> borrar() async => _registro = null;
}

class AlmacenCredencialLocalArchivo implements AlmacenCredencialLocal {
  AlmacenCredencialLocalArchivo({this.raiz});

  final Directory? raiz;
  static const nombre = 'credencial_acceso.json';

  Future<File> _archivo() async {
    final base = raiz ?? await getApplicationSupportDirectory();
    final dir = RutasAlmacen.directorioLocal(base);
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$nombre');
  }

  @override
  Future<RegistroCredencialLocal?> leer() async {
    final f = await _archivo();
    if (!await f.exists()) return null;
    try {
      final j = jsonDecode(await f.readAsString());
      if (j is! Map) throw const CredencialCorrupta();
      return RegistroCredencialLocal.deJson(j.cast<String, Object?>());
    } on CredencialCorrupta {
      rethrow;
    } on Object {
      throw const CredencialCorrupta();
    }
  }

  @override
  Future<void> guardar(RegistroCredencialLocal registro) async {
    final f = await _archivo();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(registro.aJson()), flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<void> borrar() async {
    final f = await _archivo();
    if (await f.exists()) await f.delete();
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'credencial_local.dart';
import 'rutas_almacen.dart';

/// Persistencia del registro Argon2id del acceso local. Nunca guarda la
/// contraseña. El archivo vive en `cuentas/local/` (excluido de Auto Backup).
abstract interface class AlmacenCredencialLocal {
  Future<RegistroCredencialLocal?> leer();
  Future<void> guardar(RegistroCredencialLocal registro);
}

class AlmacenCredencialLocalMemoria implements AlmacenCredencialLocal {
  RegistroCredencialLocal? _registro;

  @override
  Future<RegistroCredencialLocal?> leer() async => _registro;

  @override
  Future<void> guardar(RegistroCredencialLocal registro) async =>
      _registro = registro;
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
      if (j is! Map) return null;
      return RegistroCredencialLocal.deJson(j.cast<String, Object?>());
    } on Object {
      return null;
    }
  }

  @override
  Future<void> guardar(RegistroCredencialLocal registro) async {
    final f = await _archivo();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(registro.aJson()), flush: true);
    await tmp.rename(f.path);
  }
}

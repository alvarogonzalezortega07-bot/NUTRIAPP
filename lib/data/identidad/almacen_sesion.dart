import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/identidad/sesion_cuenta.dart';

/// Persistencia de la sesión (método + uid). No guarda datos clínicos.
abstract interface class AlmacenSesion {
  Future<SesionCuenta> leer();
  Future<void> guardar(SesionCuenta sesion);
}

class AlmacenSesionMemoria implements AlmacenSesion {
  AlmacenSesionMemoria([this._sesion = const SesionCuenta.local()]);
  SesionCuenta _sesion;

  @override
  Future<SesionCuenta> leer() async => _sesion;

  @override
  Future<void> guardar(SesionCuenta sesion) async => _sesion = sesion;
}

/// Archivo `cuentas/sesion.json` en la raíz de `filesDir` (fuera de las
/// carpetas de datos personales).
class AlmacenSesionArchivo implements AlmacenSesion {
  AlmacenSesionArchivo({this.raiz});

  final Directory? raiz;
  static const nombre = 'sesion.json';

  Future<File> _archivo() async {
    final base = raiz ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}cuentas');
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$nombre');
  }

  @override
  Future<SesionCuenta> leer() async {
    final f = await _archivo();
    if (!await f.exists()) return const SesionCuenta.local();
    try {
      final j = jsonDecode(await f.readAsString());
      if (j is! Map) return const SesionCuenta.local();
      return SesionCuenta.deJson(j.cast<String, Object?>());
    } on Object {
      return const SesionCuenta.local();
    }
  }

  @override
  Future<void> guardar(SesionCuenta sesion) async {
    final f = await _archivo();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(sesion.aJson()), flush: true);
    await tmp.rename(f.path);
  }
}

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/identidad/politica_copia.dart';
import 'migracion_almacen_local.dart';

/// Resuelve las carpetas segregadas de cada método de acceso.
abstract final class RutasAlmacen {
  static Directory directorioLocal(Directory raiz) => Directory(
        '${raiz.path}${Platform.pathSeparator}cuentas${Platform.pathSeparator}local',
      );

  static Directory directorioGoogle(Directory raiz, String uid) {
    final seguro = RutasCopia.uidGoogleSeguro(uid);
    return Directory(
      '${raiz.path}${Platform.pathSeparator}cuentas${Platform.pathSeparator}google${Platform.pathSeparator}$seguro',
    );
  }

  /// Prepara el almacén local: migra el diseño anterior y devuelve
  /// `cuentas/local`. El modelo Gemma sigue en `modelos/` de la raíz.
  static Future<Directory> prepararLocal({Directory? raiz}) async {
    final base = raiz ?? await getApplicationSupportDirectory();
    await MigracionAlmacenLocal.aplicar(base);
    final local = directorioLocal(base);
    await local.create(recursive: true);
    return local;
  }

  /// Crea `cuentas/google/<uid>/` sin tocar `cuentas/local/`.
  static Future<Directory> prepararGoogle(String uid, {Directory? raiz}) async {
    final base = raiz ?? await getApplicationSupportDirectory();
    await MigracionAlmacenLocal.aplicar(base);
    final google = directorioGoogle(base, uid);
    await google.create(recursive: true);
    return google;
  }
}

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/identidad/sesion_cuenta.dart';
import 'migracion_almacen_local.dart';
import 'rutas_almacen.dart';

/// Directorio activo según la sesión. Local y Google nunca comparten carpeta.
class ContextoAlmacen {
  ContextoAlmacen({this.raizFija, SesionCuenta? inicial})
      : sesion = inicial ?? const SesionCuenta.local();

  /// En pruebas, raíz temporal. En producción, `getApplicationSupportDirectory`.
  final Directory? raizFija;

  SesionCuenta sesion;

  Future<Directory> raiz() async =>
      raizFija ?? await getApplicationSupportDirectory();

  Future<Directory> directorioActivo() async {
    final base = await raiz();
    await MigracionAlmacenLocal.aplicar(base);
    if (sesion.esGoogle) {
      final d = RutasAlmacen.directorioGoogle(base, sesion.uid!);
      await d.create(recursive: true);
      return d;
    }
    return RutasAlmacen.prepararLocal(raiz: base);
  }

  /// Nombre de la clave en el Keystore. El modo local conserva el nombre
  /// histórico para no invalidar instalaciones existentes.
  String get nombreClave {
    if (sesion.esGoogle) {
      return 'nutriapp_clave_datos_google_${sesion.uid}';
    }
    return 'nutriapp_clave_datos_v1';
  }
}

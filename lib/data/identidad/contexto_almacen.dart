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

  Directory? _raizCache;
  Directory? _directorioCache;
  String? _claveDirectorio;

  Future<Directory> raiz() async =>
      _raizCache ??= raizFija ?? await getApplicationSupportDirectory();

  /// PERF-ARQ-01: directorio resuelto una vez por sesión; antes cada
  /// operación del almacén repetía path_provider + migración + create.
  Future<Directory> directorioActivo() async {
    final clave = sesion.esGoogle ? 'google:${sesion.uid}' : 'local';
    final cache = _directorioCache;
    if (cache != null && _claveDirectorio == clave) return cache;
    final base = await raiz();
    await MigracionAlmacenLocal.aplicar(base);
    final Directory d;
    if (sesion.esGoogle) {
      d = RutasAlmacen.directorioGoogle(base, sesion.uid!);
      await d.create(recursive: true);
    } else {
      d = await RutasAlmacen.prepararLocal(raiz: base);
    }
    _directorioCache = d;
    _claveDirectorio = clave;
    return d;
  }

  /// Nombre de la clave en el Keystore. El modo local conserva el nombre
  /// histórico para no invalidar instalaciones existentes.
  /// SEG-20: propietario para registros/instantáneas sin exponer el uid
  /// en claro: local o una huella corta de la cuenta Google.
  String get propietarioRegistro {
    if (!sesion.esGoogle) return 'perfil_local';
    var h = 0x811c9dc5;
    for (final c in (sesion.uid ?? '').codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return 'google_${h.toRadixString(16).padLeft(8, '0')}';
  }

  String get nombreClave {
    if (sesion.esGoogle) {
      return 'nutriapp_clave_datos_google_${sesion.uid}';
    }
    return 'nutriapp_clave_datos_v1';
  }
}

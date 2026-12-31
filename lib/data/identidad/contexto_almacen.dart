import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/identidad/sesion_cuenta.dart';
import 'migracion_almacen_local.dart';
import 'rutas_almacen.dart';

/// Directorio activo según la sesión. Local y Google nunca comparten carpeta.
class ContextoAlmacen {
  ContextoAlmacen({this.raizFija, SesionCuenta? inicial})
      : _sesion = inicial ?? const SesionCuenta.local();

  /// En pruebas, raíz temporal. En producción, `getApplicationSupportDirectory`.
  final Directory? raizFija;

  SesionCuenta _sesion;

  /// RA3-SEG-01: generación de sesión. Crece en cada cambio real de
  /// identidad; las operaciones multipaso fijan la suya al empezar y
  /// abortan si ya no es la vigente, en vez de aterrizar en la cuenta
  /// nueva con datos, token o clave de la anterior.
  int _generacion = 0;
  int get generacion => _generacion;

  SesionCuenta get sesion => _sesion;
  set sesion(SesionCuenta siguiente) {
    if (identidadDe(siguiente) == identidadDe(_sesion)) {
      _sesion = siguiente;
      return;
    }
    _sesion = siguiente;
    _generacion++;
    _directorioCache = null;
    _claveDirectorio = null;
  }

  /// Identidad de espacio (sin correo/nombre): `local` o `google:<uid>`.
  static String identidadDe(SesionCuenta s) =>
      s.esGoogle ? 'google:${s.uid}' : 'local';
  String get identidad => identidadDe(_sesion);

  Directory? _raizCache;
  Directory? _directorioCache;
  String? _claveDirectorio;

  Future<Directory> raiz() async =>
      _raizCache ??= raizFija ?? await getApplicationSupportDirectory();

  /// PERF-ARQ-01: directorio resuelto una vez por sesión; antes cada
  /// operación del almacén repetía path_provider + migración + create.
  Future<Directory> directorioActivo() async {
    // RA3-SEG-01: foto de la sesión al entrar. Releer `sesion` tras un
    // await resolvía el directorio de la cuenta nueva para una
    // operación que empezó en la anterior.
    final foto = _sesion;
    final clave = identidadDe(foto);
    final cache = _directorioCache;
    if (cache != null && _claveDirectorio == clave) return cache;
    final base = await raiz();
    await MigracionAlmacenLocal.aplicar(base);
    final Directory d;
    if (foto.esGoogle) {
      d = RutasAlmacen.directorioGoogle(base, foto.uid!);
      await d.create(recursive: true);
    } else {
      d = await RutasAlmacen.prepararLocal(raiz: base);
    }
    // Solo se cachea si la sesión sigue siendo la de la foto; si cambió
    // entretanto, la caché no debe apuntar al espacio anterior.
    if (identidad == clave) {
      _directorioCache = d;
      _claveDirectorio = clave;
    }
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

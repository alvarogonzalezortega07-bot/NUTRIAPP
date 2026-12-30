/// Política de copias por método de acceso (DAT-01).
///
/// Las reglas XML de Android son globales: no pueden ramificar según el
/// inicio de sesión. La separación se hace con rutas distintas bajo
/// `cuentas/`. El modo local nunca entrega datos personales, originales ni
/// claves a Auto Backup, sincronización ni transferencia directa.
library;

/// Cómo entra la persona en este dispositivo.
enum MetodoAcceso {
  /// Usuario y contraseña (o el perfil local actual, hasta que exista el
  /// acceso con Google). Datos solo en este terminal.
  local,

  /// Cuenta Google. La copia cifrada va a Drive `appDataFolder` de esa
  /// cuenta; Auto Backup de Android no mezcla estos datos con el modo local.
  google,
}

/// Rutas relativas a `getApplicationSupportDirectory()` / `filesDir`.
abstract final class RutasCopia {
  static const cuentas = 'cuentas';
  static const local = 'cuentas/local';
  static const google = 'cuentas/google';
  static const modelos = 'modelos';
  static const actualizacion = 'actualizacion';
  static const llaveAuto = 'llave_auto.json';
  static const llaveRespaldo = 'llave_respaldo.json';
  static const originales = 'originales';
  static const historial = 'historial';
  static const instantaneas = 'instantaneas';
  static const registro = 'registro';

  /// Prefijos personales del diseño anterior (archivos en la raíz de
  /// `filesDir`). Auto Backup puede ejecutarse antes de abrir la app nueva,
  /// así que las reglas XML también los excluyen.
  static const legadoPersonal = <String>[
    llaveAuto,
    llaveRespaldo,
    originales,
    historial,
    instantaneas,
    registro,
  ];

  /// Identificador de cuenta Google apto para un segmento de ruta.
  static String uidGoogleSeguro(String uid) {
    final limpio = uid.trim();
    // RA3-SEG-27: «.» (y «-», «_», «.algo») pasaba el filtro y
    // `cuentas/google/.` resolvía a `cuentas/google`, mezclando el
    // espacio con el de cualquier otra cuenta. El uid debe empezar
    // por alfanumérico y tener longitud acotada (Firebase: ≤128).
    if (limpio.isEmpty ||
        limpio.length > 128 ||
        limpio.contains('..') ||
        limpio.contains('/') ||
        limpio.contains('\\') ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$').hasMatch(limpio)) {
      throw ArgumentError.value(
        uid,
        'uid',
        'UID de Google no válido para almacenamiento.',
      );
    }
    return limpio;
  }

  static String directorioGoogle(String uid) =>
      '$google/${uidGoogleSeguro(uid)}';

  static String normalizar(String rutaRelativa) =>
      rutaRelativa.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');

  static bool bajoPrefijo(String ruta, String prefijo) {
    final n = normalizar(ruta);
    return n == prefijo || n.startsWith('$prefijo/');
  }
}

/// Qué puede salir del dispositivo según el método de acceso.
class PoliticaCopia {
  const PoliticaCopia(this.metodo, {this.uidGoogle});

  /// Sesión vigente: un único perfil local hasta el acceso con Google.
  static const local = PoliticaCopia(MetodoAcceso.local);

  final MetodoAcceso metodo;
  final String? uidGoogle;

  /// Carpeta de datos personales de esta sesión.
  String get directorioDatos => switch (metodo) {
        MetodoAcceso.local => RutasCopia.local,
        MetodoAcceso.google => RutasCopia.directorioGoogle(uidGoogle ?? ''),
      };

  /// Auto Backup, nube del sistema y transferencia directa.
  bool get incluyeDatosEnCopiaSistema => false;

  /// Copia cifrada propia de la app en Drive `appDataFolder`.
  bool get sincronizacionNubeApp => metodo == MetodoAcceso.google;

  /// Instantáneas diarias: permanecen en el dispositivo.
  bool get instantaneasSoloLocales => true;

  /// La copia `.nutriapp` exportada por la persona sigue disponible.
  bool get copiaManualCifrada => true;

  /// Prefijos que Android no debe copiar ni transferir.
  List<String> get prefijosExcluidosSistema => const [
        RutasCopia.cuentas,
        RutasCopia.local,
        RutasCopia.google,
        ...RutasCopia.legadoPersonal,
        RutasCopia.modelos,
      ];

  /// `true` si [rutaRelativa] (respecto a `filesDir`) no debe viajar en
  /// Auto Backup ni en la transferencia directa.
  bool excluyeDeCopiaSistema(String rutaRelativa) {
    final n = RutasCopia.normalizar(rutaRelativa);
    if (n.isEmpty || n == '.') return true;
    if (n.endsWith('.cifrado') || n.endsWith('.cifrado.tmp')) return true;
    if (n.endsWith('/${RutasCopia.llaveAuto}') || n == RutasCopia.llaveAuto) {
      return true;
    }
    if (n.endsWith('/${RutasCopia.llaveRespaldo}') ||
        n == RutasCopia.llaveRespaldo) {
      return true;
    }
    for (final p in prefijosExcluidosSistema) {
      if (RutasCopia.bajoPrefijo(n, p)) return true;
    }
    return false;
  }

  /// Texto de recuperación en modo local (pérdida del teléfono o borrado).
  static const recuperacionLocal =
      'En modo local, si pierdes el teléfono o se borra la instalación, '
      'solo puedes recuperar perfil, dietas, informes y documentos originales '
      'con una copia cifrada .nutriapp que hayas exportado tú y su contraseña. '
      'Las instantáneas diarias se quedan en este dispositivo. Android no '
      'sube esos datos a la nube ni los pasa a otro móvil.';
}

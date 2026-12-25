/// Usuario autenticado con Google / Firebase Auth.
class UsuarioGoogle {
  const UsuarioGoogle({required this.uid, this.correo, this.nombre});
  final String uid;
  final String? correo;
  final String? nombre;
}

/// Puerto de autenticación. Las pruebas usan un doble; producción usa
/// Firebase Auth + Google Sign-In. Nunca Firestore ni Storage.
abstract interface class AutenticacionGoogle {
  /// `false` si Firebase no está configurado (sin `google-services.json`).
  Future<bool> disponible();

  Future<UsuarioGoogle?> sesionActual();

  /// Interactivo: «Continuar con Google».
  Future<UsuarioGoogle> entrar();

  /// Recupera una sesión previa sin UI, si el sistema lo permite.
  Future<UsuarioGoogle?> entrarSilencioso();

  Future<void> salir();

  /// Elimina el usuario de Firebase Authentication y revoca el acceso
  /// de Google (SEG-08). No borra la cuenta de Google de la persona.
  Future<void> eliminarCuenta();

  /// Revoca el permiso OAuth concedido (incluido Drive).
  Future<void> revocarAcceso();

  /// Token OAuth para Drive `appDataFolder`, vinculado a la identidad
  /// Firebase activa (SEG-06): si la cuenta Google del token no es la
  /// de [uidEsperado]/[correoEsperado], se rechaza. Solo pide el alcance
  /// con UI si [interactivo] (gesto del usuario).
  Future<String> tokenDrive({
    bool interactivo = true,
    String? uidEsperado,
    String? correoEsperado,
  });

  Future<bool> tieneAlcanceDrive();
}

/// Firebase no inicializado: el modo local sigue funcionando.
class AutenticacionGoogleNoDisponible implements AutenticacionGoogle {
  const AutenticacionGoogleNoDisponible();

  @override
  Future<bool> disponible() async => false;

  @override
  Future<UsuarioGoogle?> sesionActual() async => null;

  @override
  Future<UsuarioGoogle> entrar() async => throw StateError(
        'El acceso con Google no está configurado en esta instalación.',
      );

  @override
  Future<UsuarioGoogle?> entrarSilencioso() async => null;

  @override
  Future<void> salir() async {}

  @override
  Future<void> eliminarCuenta() async => throw StateError(
        'El acceso con Google no está configurado en esta instalación.',
      );

  @override
  Future<void> revocarAcceso() async {}

  @override
  Future<String> tokenDrive({
    bool interactivo = true,
    String? uidEsperado,
    String? correoEsperado,
  }) async =>
      throw StateError(
        'El acceso con Google no está configurado en esta instalación.',
      );

  @override
  Future<bool> tieneAlcanceDrive() async => false;
}

/// Doble de pruebas: sin red ni Firebase.
class AutenticacionGoogleFalsa implements AutenticacionGoogle {
  AutenticacionGoogleFalsa({
    this.configurada = true,
    this.usuario,
    this.token = 'token-drive-prueba',
    this.alcanceDrive = true,
  });

  bool configurada;
  UsuarioGoogle? usuario;
  String token;
  bool alcanceDrive;
  int entradas = 0;
  int salidas = 0;
  int pedidosAlcance = 0;
  int eliminaciones = 0;
  int revocaciones = 0;

  /// Simula que el token pertenece a otra cuenta Google (SEG-06).
  String? correoToken;

  @override
  Future<bool> disponible() async => configurada;

  @override
  Future<UsuarioGoogle?> sesionActual() async => usuario;

  @override
  Future<UsuarioGoogle> entrar() async {
    if (!configurada) {
      throw StateError(
        'El acceso con Google no está configurado en esta instalación.',
      );
    }
    entradas++;
    return usuario ??= const UsuarioGoogle(
      uid: 'uid_prueba',
      correo: 'persona@ejemplo.test',
      nombre: 'Persona',
    );
  }

  @override
  Future<UsuarioGoogle?> entrarSilencioso() async => usuario;

  @override
  Future<void> salir() async {
    salidas++;
    usuario = null;
  }

  @override
  Future<void> eliminarCuenta() async {
    eliminaciones++;
    usuario = null;
    alcanceDrive = false;
  }

  @override
  Future<void> revocarAcceso() async {
    revocaciones++;
    alcanceDrive = false;
  }

  @override
  Future<String> tokenDrive({
    bool interactivo = true,
    String? uidEsperado,
    String? correoEsperado,
  }) async {
    final correo = correoToken ?? usuario?.correo;
    if (correoEsperado != null &&
        correo != null &&
        correo.toLowerCase() != correoEsperado.toLowerCase()) {
      throw StateError(
        'El permiso de Drive pertenece a otra cuenta de Google.',
      );
    }
    if (uidEsperado != null && usuario != null && usuario!.uid != uidEsperado) {
      throw StateError(
        'El permiso de Drive pertenece a otra cuenta de Google.',
      );
    }
    if (!alcanceDrive) {
      if (!interactivo) {
        throw StateError('Falta el permiso de Drive.');
      }
      pedidosAlcance++;
      alcanceDrive = true;
    }
    return token;
  }

  @override
  Future<bool> tieneAlcanceDrive() async => alcanceDrive;
}

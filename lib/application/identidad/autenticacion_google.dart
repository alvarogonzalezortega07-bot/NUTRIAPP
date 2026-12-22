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

  /// Token OAuth para Drive `appDataFolder`. Pide el alcance si falta.
  Future<String> tokenDrive({bool interactivo = true});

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
  Future<String> tokenDrive({bool interactivo = true}) async =>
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
  Future<String> tokenDrive({bool interactivo = true}) async {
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

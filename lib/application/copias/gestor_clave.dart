/// Estado de la clave que cifra los datos en este dispositivo.
enum EstadoClave {
  /// Clave disponible: la app funciona con normalidad.
  lista,

  /// No hay datos ni clave (primera instalación).
  sinDatos,

  /// Hay datos y la clave protegida con contraseña: se pide.
  requiereContrasena,

  /// Hay datos pero ni clave ni respaldo de clave: no se pueden abrir.
  irrecuperable,
}

/// Gestión de la clave de datos y de su respaldo protegido con contraseña.
abstract interface class GestorClave {
  Future<EstadoClave> estado();

  /// La clave tiene respaldo en este dispositivo (`llave_auto.json` o
  /// `llave_respaldo.json`). Eso no incluye Auto Backup.
  Future<bool> protegida();

  /// Respalda la clave cifrada con [contrasena] (Argon2id + AES-256-GCM).
  Future<void> proteger(String contrasena);

  /// Recupera la clave en un dispositivo nuevo. false si la contraseña no
  /// es correcta.
  Future<bool> recuperar(String contrasena);

  /// Aparta (sin borrar) los datos ilegibles y empieza de cero.
  Future<void> empezarDeCero();
}

class GestorClaveMemoria implements GestorClave {
  GestorClaveMemoria({
    this.estadoInicial = EstadoClave.lista,
    this.contrasena,
    this.automatica = true,
  });

  EstadoClave estadoInicial;
  String? contrasena;
  bool automatica;

  @override
  Future<EstadoClave> estado() async => estadoInicial;

  @override
  Future<bool> protegida() async => automatica || contrasena != null;

  @override
  Future<void> proteger(String c) async => contrasena = c;

  @override
  Future<bool> recuperar(String c) async {
    if (c != contrasena) return false;
    estadoInicial = EstadoClave.lista;
    return true;
  }

  @override
  Future<void> empezarDeCero() async => estadoInicial = EstadoClave.sinDatos;
}

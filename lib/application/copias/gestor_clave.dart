/// Estado de la clave que cifra los datos en este dispositivo.
enum EstadoClave {
  /// Clave disponible: la app funciona con normalidad.
  lista,

  /// No hay datos ni clave (primera instalación).
  sinDatos,

  /// Hay datos y la clave protegida con contraseña de copias: se pide.
  requiereContrasena,

  /// La clave de datos está envuelta con la contraseña de acceso local
  /// (SEG-04): solo se abre tras entrar con esa contraseña.
  bloqueadaPorContrasena,

  /// El Keystore falló al leer la clave. Error recuperable: nunca se
  /// genera una clave nueva sobre datos existentes (SEG-01).
  errorTemporal,

  /// Hay datos pero ni clave ni respaldo de clave: no se pueden abrir.
  irrecuperable,
}

/// Gestión de la clave de datos y de su respaldo protegido con contraseña.
abstract interface class GestorClave {
  Future<EstadoClave> estado();

  /// La clave tiene respaldo con contraseña en este dispositivo
  /// (`llave_respaldo.json`). Eso no incluye Auto Backup.
  Future<bool> protegida();

  /// Respalda la clave cifrada con [contrasena] (Argon2id + AES-256-GCM).
  Future<void> proteger(String contrasena);

  /// Recupera la clave en un dispositivo nuevo. false si la contraseña no
  /// es correcta.
  Future<bool> recuperar(String contrasena);

  /// Aparta los datos ilegibles (con caducidad) y empieza de cero.
  Future<void> empezarDeCero();

  /// Borra definitivamente los datos del espacio activo, su historial,
  /// instantáneas, originales y la clave (SEG-08).
  Future<void> borrarDefinitivamente();
}

/// La sesión cambió mientras una operación estaba en cola: la operación
/// se cancela en vez de aterrizar en el espacio de otra cuenta (SEG-07).
class SesionCambiada implements Exception {
  const SesionCambiada();
  @override
  String toString() =>
      'La sesión cambió; la operación se canceló para no mezclar cuentas.';
}

/// Puente entre el acceso local con contraseña y la clave de datos
/// (SEG-04): la contraseña envuelve la clave; sin ella la clave no está
/// ni en el Keystore ni en memoria.
abstract interface class ClaveDesbloqueable {
  /// Si es true, la clave solo puede venir de la contraseña de acceso:
  /// no se lee ni se crea en el Keystore.
  set requiereContrasenaParaClave(bool valor);
  bool get requiereContrasenaParaClave;

  /// Instala en memoria la clave ya desenvuelta con la contraseña.
  void fijarClaveEnMemoria(List<int> clave);

  /// Olvida la clave en memoria (bloqueo).
  void olvidarClave();

  /// Clave actual (creándola solo si no hay datos). Dispara la migración
  /// SEG-01 si aún existe el respaldo en claro heredado.
  Future<List<int>> claveActualBytes();

  /// Retira la clave del Keystore: queda solo envuelta con la contraseña.
  Future<void> retirarClaveDeKeystore();

  /// Hay documentos de usuario en el espacio activo.
  Future<bool> hayDatosUsuario();

  /// RA-12: aviso de rotación SEG-01 con contraseña activa. Quien
  /// desbloquea debe re-envolver la clave NUEVA en la credencial
  /// antes de que se borren `llave_auto.json` y el diario; si el
  /// aviso falla, la migración no borra nada y se reintenta.
  set alRotarClave(Future<void> Function(List<int> nueva)? aviso);
}

class GestorClaveMemoria implements GestorClave, ClaveDesbloqueable {
  GestorClaveMemoria({
    this.estadoInicial = EstadoClave.lista,
    this.contrasena,
    this.automatica = true,
  });

  EstadoClave estadoInicial;
  String? contrasena;
  bool automatica;
  List<int>? _claveMemoria;

  @override
  Future<void> Function(List<int> nueva)? alRotarClave;

  @override
  bool requiereContrasenaParaClave = false;

  @override
  Future<EstadoClave> estado() async => estadoInicial;

  @override
  Future<bool> protegida() async => contrasena != null;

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

  @override
  Future<void> borrarDefinitivamente() async {
    estadoInicial = EstadoClave.sinDatos;
    _claveMemoria = null;
    contrasena = null;
  }

  @override
  void fijarClaveEnMemoria(List<int> clave) => _claveMemoria = List.of(clave);

  @override
  void olvidarClave() => _claveMemoria = null;

  @override
  Future<List<int>> claveActualBytes() async =>
      _claveMemoria ??= List<int>.filled(32, 7);

  @override
  Future<void> retirarClaveDeKeystore() async {}

  @override
  Future<bool> hayDatosUsuario() async => estadoInicial != EstadoClave.sinDatos;
}

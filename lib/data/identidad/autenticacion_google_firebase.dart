import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../application/identidad/autenticacion_google.dart';
import 'arranque_firebase.dart';

/// RA3-SEG-15: vínculo token↔sesión por identidad del proveedor
/// Google, no por correo. Pura para poder probarla: exige proveedor
/// `google.com` cuyo uid (sub de Google) sea el id de la cuenta de
/// Google Sign-In que dio el token; el correo solo es control extra.
bool vinculoTokenGoogleValido({
  required Iterable<({String providerId, String? uid})> proveedores,
  required String idCuentaGoogle,
  String? correoCuenta,
  String? correoEsperado,
}) {
  final proveedor =
      proveedores.where((p) => p.providerId == 'google.com').firstOrNull;
  if (proveedor == null || proveedor.uid != idCuentaGoogle) return false;
  if (correoEsperado != null &&
      (correoCuenta == null ||
          correoCuenta.toLowerCase() != correoEsperado.toLowerCase())) {
    return false;
  }
  return true;
}

/// Firebase Authentication + Google Sign-In. Solo identidad: ningún dato
/// personal se escribe en el proyecto Firebase (plan Spark).
class AutenticacionGoogleFirebase implements AutenticacionGoogle {
  AutenticacionGoogleFirebase({FirebaseAuth? auth, GoogleSignIn? google})
      : _auth = auth ?? FirebaseAuth.instance,
        _google = google ?? GoogleSignIn.instance;

  final FirebaseAuth _auth;
  final GoogleSignIn _google;
  bool _iniciadoGoogle = false;
  GoogleSignInAccount? _cuentaGoogle;

  static const alcanceDrive = 'https://www.googleapis.com/auth/drive.appdata';
  static const _alcances = [alcanceDrive];

  Future<void> _asegurarGoogle() async {
    if (_iniciadoGoogle) return;
    await _google.initialize();
    _iniciadoGoogle = true;
  }

  UsuarioGoogle _deFirebase(User u) =>
      UsuarioGoogle(uid: u.uid, correo: u.email, nombre: u.displayName);

  @override
  Future<bool> disponible() async =>
      ArranqueFirebase.listo || await ArranqueFirebase.iniciar();

  @override
  Future<UsuarioGoogle?> sesionActual() async {
    if (!await disponible()) return null;
    final u = _auth.currentUser;
    return u == null ? null : _deFirebase(u);
  }

  @override
  Future<UsuarioGoogle> entrar() async {
    if (!await disponible()) {
      throw StateError(
        'El acceso con Google no está configurado en esta instalación.',
      );
    }
    await _asegurarGoogle();
    final cuenta = await _google.authenticate();
    _cuentaGoogle = cuenta;
    final idToken = cuenta.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google no devolvió el identificador de la cuenta.');
    }
    final cred = GoogleAuthProvider.credential(idToken: idToken);
    final resultado = await _auth.signInWithCredential(cred);
    final u = resultado.user;
    if (u == null) throw StateError('Firebase no abrió la sesión.');
    // SEG-16: el alcance de Drive NO se pide al iniciar sesión; solo al
    // activar la copia, con gesto y explicación previos.
    return _deFirebase(u);
  }

  @override
  Future<UsuarioGoogle?> entrarSilencioso() async {
    if (!await disponible()) return null;
    final actual = await sesionActual();
    if (actual != null) {
      await _asegurarGoogle();
      _cuentaGoogle ??= await _google.attemptLightweightAuthentication();
      return actual;
    }
    await _asegurarGoogle();
    final cuenta = await _google.attemptLightweightAuthentication();
    if (cuenta == null) return null;
    _cuentaGoogle = cuenta;
    final idToken = cuenta.authentication.idToken;
    if (idToken == null) return null;
    final resultado = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
    final u = resultado.user;
    return u == null ? null : _deFirebase(u);
  }

  @override
  Future<void> salir() async {
    try {
      await _asegurarGoogle();
      await _google.signOut();
    } on Object {
      // El cierre local sigue adelante aunque Google falle.
    }
    _cuentaGoogle = null;
    if (await disponible()) {
      await _auth.signOut();
    }
  }

  Future<GoogleSignInAccount> _cuenta() async {
    await _asegurarGoogle();
    final c = _cuentaGoogle ?? await _google.attemptLightweightAuthentication();
    if (c == null) throw StateError('No hay una cuenta de Google activa.');
    _cuentaGoogle = c;
    return c;
  }

  @override
  Future<void> eliminarCuenta() async {
    if (!await disponible()) {
      throw StateError(
        'El acceso con Google no está configurado en esta instalación.',
      );
    }
    final u = _auth.currentUser;
    if (u == null) throw StateError('No hay una sesión de Google activa.');
    // RA3-SEG-08: eliminar el usuario primero. Revocar OAuth antes
    // dejaba sin permiso para borrar la copia de Drive si Firebase
    // exigía reautenticación y había que reintentar el borrado.
    await u.delete();
    _cuentaGoogle = null;
    await revocarAcceso();
  }

  @override
  Future<void> revocarAcceso() async {
    try {
      await _asegurarGoogle();
      await _google.disconnect();
    } on Object {
      // Sin cuenta Google en el dispositivo no hay nada que revocar.
    }
    _cuentaGoogle = null;
  }

  @override
  Future<bool> tieneAlcanceDrive() async {
    try {
      final c = await _cuenta();
      final auth = await c.authorizationClient.authorizationForScopes(
        _alcances,
      );
      return auth != null;
    } on Object {
      return false;
    }
  }

  @override
  Future<String> tokenDrive({
    bool interactivo = true,
    String? uidEsperado,
    String? correoEsperado,
  }) async {
    final c = await _cuenta();
    // SEG-06: el token debe ser de la misma identidad que la sesión
    // Firebase activa; si Google Sign-In y Firebase divergen, se para
    // antes de tocar el appDataFolder de otra cuenta.
    final firebase = _auth.currentUser;
    if (firebase == null) {
      throw StateError('No hay una sesión de Google activa.');
    }
    if (uidEsperado != null && firebase.uid != uidEsperado) {
      throw StateError('La sesión de Google no coincide con la cuenta activa.');
    }
    // RA3-SEG-15: vínculo por identidad del proveedor Google
    // (`providerData.uid` = sub de Google = id de la cuenta de
    // Google Sign-In), no por correo: el correo puede cambiar o
    // reutilizarse y no identifica la cuenta. Sin proveedor Google
    // en la sesión Firebase no hay vínculo demostrable: se para.
    if (!vinculoTokenGoogleValido(
      proveedores: firebase.providerData.map(
        (p) => (providerId: p.providerId, uid: p.uid),
      ),
      idCuentaGoogle: c.id,
      correoCuenta: c.email,
      correoEsperado: correoEsperado,
    )) {
      throw StateError(
        'El permiso de Drive pertenece a otra cuenta de Google.',
      );
    }
    var auth = await c.authorizationClient.authorizationForScopes(_alcances);
    if (auth == null) {
      if (!interactivo) {
        throw StateError('Falta el permiso de Drive para la copia.');
      }
      auth = await c.authorizationClient.authorizeScopes(_alcances);
    }
    final token = auth.accessToken;
    if (token.isEmpty) {
      throw StateError('Google no devolvió el permiso de Drive.');
    }
    return token;
  }
}

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Inicializa Firebase Auth. Si falta `google-services.json` (CI pública,
/// fork o desarrollo local) no lanza: la app sigue en modo local.
abstract final class ArranqueFirebase {
  static bool _intentado = false;
  static bool _listo = false;

  static bool get listo => _listo;

  static Future<bool> iniciar() async {
    if (_intentado) return _listo;
    _intentado = true;
    if (kIsWeb) {
      _listo = false;
      return false;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _listo = Firebase.apps.isNotEmpty;
    } on Object {
      _listo = false;
    }
    return _listo;
  }

  /// Solo pruebas.
  static void reiniciarParaPruebas() {
    _intentado = false;
    _listo = false;
  }
}

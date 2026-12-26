import 'package:flutter/services.dart';

/// SEG-14: privacidad visual opcional. Con ella activa, Android aplica
/// FLAG_SECURE: sin capturas de pantalla ni miniatura con datos en
/// «recientes». Desactivada por defecto para no cambiar el uso actual;
/// el usuario la activa en Ajustes → Cuenta y seguridad.
abstract final class PrivacidadVisual {
  static const _canal = MethodChannel('nutriapp/privacidad');

  static Future<void> aplicar(bool activar) async {
    try {
      await _canal.invokeMethod<bool>('flagSecure', {'activar': activar});
    } on Object {
      // Web/pruebas sin canal nativo: sin efecto.
    }
  }
}

/// Sesión de acceso en este dispositivo.
///
/// El modo local («Continuar sin cuenta») y cada cuenta Google usan carpetas
/// distintas. Cambiar de sesión nunca copia datos de una carpeta a otra.
library;

import 'politica_copia.dart';

class SesionCuenta {
  const SesionCuenta.local()
      : metodo = MetodoAcceso.local,
        uid = null,
        correo = null,
        nombre = null;

  const SesionCuenta.google({required this.uid, this.correo, this.nombre})
      : metodo = MetodoAcceso.google;

  final MetodoAcceso metodo;
  final String? uid;
  final String? correo;
  final String? nombre;

  bool get esLocal => metodo == MetodoAcceso.local;
  bool get esGoogle => metodo == MetodoAcceso.google;

  PoliticaCopia get politica => PoliticaCopia(metodo, uidGoogle: uid);

  /// SEG-13: en disco solo método y uid. Correo y nombre viven en la
  /// sesión de Firebase y en memoria; `sesion.json` no los deja en claro.
  /// [deJson] sigue aceptando el formato legado con correo/nombre.
  Map<String, Object?> aJson() => {
        'metodo': esGoogle ? 'google' : 'local',
        if (uid != null) 'uid': uid,
      };

  static SesionCuenta deJson(Map<String, Object?> j) {
    if (j['metodo'] == 'google') {
      final uid = j['uid'] as String? ?? '';
      return SesionCuenta.google(
        uid: RutasCopia.uidGoogleSeguro(uid),
        correo: j['correo'] as String?,
        nombre: j['nombre'] as String?,
      );
    }
    return const SesionCuenta.local();
  }

  @override
  bool operator ==(Object other) =>
      other is SesionCuenta &&
      other.metodo == metodo &&
      other.uid == uid &&
      other.correo == correo &&
      other.nombre == nombre;

  @override
  int get hashCode => Object.hash(metodo, uid, correo, nombre);
}

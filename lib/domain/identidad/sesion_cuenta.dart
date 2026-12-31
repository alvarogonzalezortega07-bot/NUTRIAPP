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
        nombre = null,
        corrupta = false;

  const SesionCuenta.google({required this.uid, this.correo, this.nombre})
      : metodo = MetodoAcceso.google,
        corrupta = false;

  /// RA-50: `sesion.json` existía pero no se pudo interpretar. No es
  /// «modo local» en silencio: la puerta de acceso lo declara y se
  /// intenta restaurar Google antes de abrir el espacio local.
  const SesionCuenta.corrupta()
      : metodo = MetodoAcceso.local,
        uid = null,
        correo = null,
        nombre = null,
        corrupta = true;

  final MetodoAcceso metodo;
  final String? uid;
  final String? correo;
  final String? nombre;
  final bool corrupta;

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
      final uid = j['uid'];
      if (uid is! String || uid.isEmpty) {
        return const SesionCuenta.corrupta();
      }
      final String uidSeguro;
      try {
        uidSeguro = RutasCopia.uidGoogleSeguro(uid);
      } on ArgumentError {
        // RA3-SEG-27: uid «.»/con rutas = sesión corrupta declarada,
        // nunca una excepción ni el espacio compartido `cuentas/google`.
        return const SesionCuenta.corrupta();
      }
      return SesionCuenta.google(
        uid: uidSeguro,
        correo: j['correo'] is String ? j['correo'] as String : null,
        nombre: j['nombre'] is String ? j['nombre'] as String : null,
      );
    }
    if (j['metodo'] == 'local') return const SesionCuenta.local();
    return const SesionCuenta.corrupta();
  }

  @override
  bool operator ==(Object other) =>
      other is SesionCuenta &&
      other.metodo == metodo &&
      other.uid == uid &&
      other.correo == correo &&
      other.nombre == nombre &&
      other.corrupta == corrupta;

  @override
  int get hashCode => Object.hash(metodo, uid, correo, nombre, corrupta);
}

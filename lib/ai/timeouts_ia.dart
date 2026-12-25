/// IA-13: timeouts por fase de carga/apertura de sesión.
///
/// Un bloqueo nativo (inicializar el runtime, registrar el modelo, crear el
/// motor GPU/CPU u abrir la sesión) no puede ocupar la cola para siempre:
/// cada fase vence, el llamador recupera el motor y la cola sigue. Si la
/// operación nativa termina tarde, [alVencer] permite cerrar el recurso
/// tardío para no filtrar sesiones ni modelos.
library;

import 'dart:async';

/// La fase [fase] superó su tiempo máximo. Mensaje apto para la interfaz.
class TimeoutFaseIa implements Exception {
  const TimeoutFaseIa(this.fase, this.limite);

  final String fase;
  final Duration limite;

  @override
  String toString() =>
      'La IA tardó demasiado en $fase. Se ha recuperado el motor; '
      'puedes reintentarlo.';
}

/// Espera [futuro] como máximo [limite]. Al vencer lanza [TimeoutFaseIa] y,
/// si el futuro completa después, entrega su resultado a [alCompletarTarde]
/// (p. ej. para cerrar el modelo o la sesión que llegó tarde).
Future<T> conTimeoutFase<T>(
  Future<T> futuro, {
  required String fase,
  required Duration limite,
  void Function(T valor)? alCompletarTarde,
}) {
  var vencido = false;
  final vigilado = futuro.then((v) {
    if (vencido) alCompletarTarde?.call(v);
    return v;
  });
  return vigilado.timeout(
    limite,
    onTimeout: () {
      vencido = true;
      throw TimeoutFaseIa(fase, limite);
    },
  );
}

/// Límites por fase (conservadores frente a la medición física pendiente).
abstract final class LimitesFaseIa {
  static const inicializarRuntime = Duration(seconds: 30);
  static const registrarModelo = Duration(seconds: 60);
  static const crearMotor = Duration(seconds: 120);
  static const abrirSesion = Duration(seconds: 30);
  static const cerrarSesion = Duration(seconds: 5);
  static const contarTokens = Duration(seconds: 10);
  static const adquirirMutex = Duration(seconds: 120);

  /// Watchdog de una tarea encolada completa: carga + sesión + respuesta.
  static const tareaCompleta = Duration(minutes: 9);
}

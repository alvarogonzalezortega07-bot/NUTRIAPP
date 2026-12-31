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

/// RA-04: watchdog que NO libera al vencer. Devuelve el resultado
/// (error de timeout al vencer, tras ejecutar [alVencer], p. ej. parar
/// la generación) y [finReal], que solo completa cuando la tarea
/// subyacente termina DE VERDAD. Quien posea cola/mutex debe esperar
/// [finReal] antes de liberar: el timeout de Dart no cancela la tarea
/// nativa y liberar antes permitía dos sesiones concurrentes.
({Future<T> resultado, Future<void> finReal}) vigilarTarea<T>(
  Future<T> Function() tarea, {
  required String fase,
  required Duration limite,
  Future<void> Function()? alVencer,
  Future<void> Function()? alEscalar,
  Duration plazoGracia = const Duration(seconds: 20),
}) {
  final futuro = tarea();
  final finTarea = futuro.then<void>((_) {}, onError: (Object _) {});
  // RA3-IA-06: escalada acotada. Si `stopGeneration` no mata lo nativo,
  // esperar el fin real para siempre colgaba cola y mutex. Pasado el
  // plazo de gracia se escala (cerrar sesión/modelo) y finReal se
  // completa aunque la tarea nativa nunca vuelva: la cola se libera
  // sobre un motor ya invalidado, no sobre la sesión colgada.
  final finReal = () async {
    final espera = Completer<bool>();
    final temporizador = Timer(limite + plazoGracia, () {
      if (!espera.isCompleted) espera.complete(false);
    });
    unawaited(finTarea.then((_) {
      temporizador.cancel();
      if (!espera.isCompleted) espera.complete(true);
    }));
    if (await espera.future) return;
    try {
      await alEscalar?.call().timeout(const Duration(seconds: 10));
    } on Object {
      // Escalar es de mejor esfuerzo; la cota manda igualmente.
    }
  }();
  var vencido = false;
  final resultado = futuro.timeout(
    limite,
    onTimeout: () async {
      vencido = true;
      try {
        await alVencer?.call();
      } on Object {
        // La parada es de mejor esfuerzo; finReal sigue mandando.
      }
      throw TimeoutFaseIa(fase, limite);
    },
  );
  // Si venció, el error/valor tardío de la tarea no debe quedar sin
  // escuchar (error no capturado); finReal ya lo absorbe, y este
  // oyente evita que `resultado` tardío se reporte dos veces.
  unawaited(resultado.then((_) {}, onError: (Object _) {
    if (!vencido) return;
  }));
  return (resultado: resultado, finReal: finReal);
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

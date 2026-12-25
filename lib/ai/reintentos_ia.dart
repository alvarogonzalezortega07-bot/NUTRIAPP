/// IA-02: clasificación de fallos y política de reintentos de la IA local.
///
/// Antes el agente reintentaba cada 20 s sin tope, también ante fallos
/// terminales o sin red. Ahora cada fallo se clasifica: los terminales y la
/// pausa del usuario no se reintentan, la falta de red o de espacio espera
/// al evento (red recuperada / vuelta a la app) y el resto usa espera
/// exponencial con jitter y un tope de intentos.
library;

import 'dart:math' as math;

import 'motor_analisis.dart';

enum ClaseFalloIa {
  /// Sin red: se espera al evento de red, no a un temporizador.
  red,

  /// Sin espacio: reintentar solo tras liberar espacio / volver a la app.
  espacio,

  /// Pausa pedida por el usuario (IA-01): nunca reanudar sola.
  pausaUsuario,

  /// Temperatura, batería o memoria: recuperable con espera creciente.
  recursos,

  /// Verificación SHA-256 agotada u otro fallo que exige acción manual.
  terminal,

  /// Fallo transitorio desconocido: backoff con tope.
  transitorio,
}

ClaseFalloIa clasificarFalloIa(EstadoIa estado, String? detalle) {
  final d = (detalle ?? '').toLowerCase();
  if (estado == EstadoIa.enPausa || d.contains('en pausa')) {
    return ClaseFalloIa.pausaUsuario;
  }
  if (estado == EstadoIa.sinConexion ||
      d.contains('sin conexión') ||
      d.contains('sin conexion') ||
      d.contains('corte de red')) {
    return ClaseFalloIa.red;
  }
  if (estado == EstadoIa.sinEspacio ||
      d.contains('espacio insuficiente') ||
      d.contains('sin espacio')) {
    return ClaseFalloIa.espacio;
  }
  if (d.contains('sha-256') ||
      d.contains('desde ajustes') ||
      d.contains('no supera') ||
      d.contains('no disponible')) {
    return ClaseFalloIa.terminal;
  }
  if (d.contains('temperatura') ||
      d.contains('batería') ||
      d.contains('bateria') ||
      d.contains('memoria') ||
      d.contains('enfriar')) {
    return ClaseFalloIa.recursos;
  }
  return ClaseFalloIa.transitorio;
}

/// Política determinista e inyectable: el jitter se puede fijar en pruebas.
class PoliticaReintentosIa {
  const PoliticaReintentosIa({
    this.maxIntentos = 6,
    this.base = const Duration(seconds: 20),
    this.tope = const Duration(minutes: 10),
    this.jitter,
  });

  /// Reintentos automáticos máximos seguidos (sin contar eventos externos).
  final int maxIntentos;
  final Duration base;
  final Duration tope;

  /// Fracción de jitter en [0, 1); por defecto aleatoria.
  final double Function()? jitter;

  /// Espera antes del reintento número [intento] (1-based), o null si no
  /// debe programarse temporizador (terminal, pausa, espera por evento o
  /// tope de intentos alcanzado).
  Duration? esperaPara(
    ClaseFalloIa clase,
    int intento, {
    bool hayEventoRed = false,
  }) {
    switch (clase) {
      case ClaseFalloIa.pausaUsuario:
      case ClaseFalloIa.terminal:
      case ClaseFalloIa.espacio:
        return null;
      case ClaseFalloIa.red:
        // Con listener de red se espera al evento; sin él, backoff acotado.
        if (hayEventoRed) return null;
      case ClaseFalloIa.recursos:
      case ClaseFalloIa.transitorio:
        break;
    }
    if (intento < 1 || intento > maxIntentos) return null;
    final exponencial = base.inMilliseconds * (1 << (intento - 1));
    final acotada = math.min(exponencial, tope.inMilliseconds);
    final fraccion =
        (jitter?.call() ?? math.Random().nextDouble()).clamp(0.0, 0.999);
    // Jitter ±25 %: nunca por debajo del 75 % ni por encima del tope.
    final conJitter = acotada * (0.75 + 0.5 * fraccion);
    return Duration(
      milliseconds: math.min(conJitter.round(), tope.inMilliseconds),
    );
  }

  /// Mensaje coherente para la interfaz según la clase y el intento.
  String mensajePara(ClaseFalloIa clase, int intento) => switch (clase) {
        ClaseFalloIa.pausaUsuario =>
          'Descarga en pausa. Los bytes ya recibidos se conservan.',
        ClaseFalloIa.terminal =>
          'La preparación de la IA necesita tu intervención desde Ajustes.',
        ClaseFalloIa.espacio =>
          'Espacio insuficiente: libera espacio y la descarga continuará '
              'al volver a la app.',
        ClaseFalloIa.red =>
          'Sin conexión: la descarga se reanudará sola cuando vuelva la red.',
        ClaseFalloIa.recursos => intento > maxIntentos
            ? 'Gemma sigue en pausa por temperatura o memoria. '
                'Se reanudará al volver a la app.'
            : 'Gemma se pausó por temperatura o memoria; '
                'reintentará automáticamente.',
        ClaseFalloIa.transitorio => intento > maxIntentos
            ? 'La preparación de la IA se detuvo tras varios intentos. '
                'Se reintentará al volver a la app.'
            : 'La preparación de la IA se reintentará automáticamente.',
      };
}

import 'dart:async';

/// Prioridad de una petición a Gemma. Las interactivas (asistente, dieta,
/// prueba de Ajustes, interpretación de IMC) adelantan al análisis por lotes.
enum PrioridadInferencia { interactiva, fondo }

/// Zona que marca el análisis documental y la narrativa como trabajo de fondo.
abstract final class ZonaInferencia {
  static const _clave = #nutriappPrioridadInferencia;

  static PrioridadInferencia get actual {
    final v = Zone.current[_clave];
    return v is PrioridadInferencia ? v : PrioridadInferencia.interactiva;
  }

  static bool get esFondo => actual == PrioridadInferencia.fondo;

  static Future<T> fondo<T>(Future<T> Function() trabajo) =>
      runZoned(trabajo, zoneValues: {_clave: PrioridadInferencia.fondo});
}

/// La inferencia de fondo se canceló (el usuario cambió de tarea o pulsó
/// cancelar). El checkpoint del último folio guardado se conserva.
class InferenciaCancelada implements Exception {
  const InferenciaCancelada();

  @override
  String toString() => 'El análisis en segundo plano se canceló.';
}

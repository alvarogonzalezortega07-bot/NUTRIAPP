import 'dart:async';
import 'dart:collection';

import 'cancelacion_ia.dart';
import 'prioridad_inferencia.dart';

/// Cola serializada de inferencias: como máximo UNA sesión a la vez.
///
/// Las peticiones interactivas adelantan a las de fondo que aún no han
/// empezado. Cancelar el fondo completa esas esperas con [InferenciaCancelada]
/// y no interrumpe una petición interactiva en curso.
class ColaInferencia {
  ColaInferencia();

  final Queue<_Trabajo<dynamic>> _interactiva = Queue<_Trabajo<dynamic>>();
  final Queue<_Trabajo<dynamic>> _fondo = Queue<_Trabajo<dynamic>>();
  bool _ocupada = false;
  int _enCurso = 0;
  int _maxConcurrente = 0;
  PrioridadInferencia? _prioridadEnCurso;
  int _generacionFondo = 0;

  /// Sesiones ejecutándose ahora (0 o 1).
  int get enCurso => _enCurso;

  /// Máximo observado de sesiones simultáneas (debe permanecer en 1).
  int get maxConcurrente => _maxConcurrente;

  bool get ocupada => _ocupada;

  int get pendientes => _interactiva.length + _fondo.length;

  PrioridadInferencia? get prioridadEnCurso => _prioridadEnCurso;

  Future<T> ejecutar<T>(
    Future<T> Function() tarea, {
    PrioridadInferencia? prioridad,
    TokenCancelacion? token,
  }) {
    final p = prioridad ?? ZonaInferencia.actual;
    final c = Completer<T>();
    final trabajo = _Trabajo<T>(
      tarea: tarea,
      completer: c,
      prioridad: p,
      generacionFondo: _generacionFondo,
      token: token,
    );
    if (p == PrioridadInferencia.interactiva) {
      _interactiva.add(trabajo);
    } else {
      _fondo.add(trabajo);
    }
    _bombear();
    return c.future;
  }

  /// Descarta el trabajo de fondo aún no iniciado. La sesión en curso de
  /// fondo se marca para que el llamador la detenga.
  void cancelarFondo() {
    _generacionFondo++;
    while (_fondo.isNotEmpty) {
      final t = _fondo.removeFirst();
      if (!t.completer.isCompleted) {
        t.completer.completeError(const InferenciaCancelada());
      }
    }
  }

  bool get fondoEnCurso =>
      _ocupada && _prioridadEnCurso == PrioridadInferencia.fondo;

  void _bombear() {
    if (_ocupada) return;
    final siguiente = _interactiva.isNotEmpty
        ? _interactiva.removeFirst()
        : (_fondo.isNotEmpty ? _fondo.removeFirst() : null);
    if (siguiente == null) return;
    // IA-21: un token cancelado mientras esperaba en cola no ejecuta.
    if (siguiente.token?.cancelado == true ||
        (siguiente.prioridad == PrioridadInferencia.fondo &&
            siguiente.generacionFondo != _generacionFondo)) {
      if (!siguiente.completer.isCompleted) {
        siguiente.completer.completeError(const InferenciaCancelada());
      }
      _bombear();
      return;
    }
    _ocupada = true;
    _prioridadEnCurso = siguiente.prioridad;
    _enCurso++;
    if (_enCurso > _maxConcurrente) _maxConcurrente = _enCurso;
    () async {
      try {
        final r = await siguiente.tarea();
        if (!siguiente.completer.isCompleted) {
          siguiente.completer.complete(r);
        }
      } on Object catch (e, st) {
        if (!siguiente.completer.isCompleted) {
          siguiente.completer.completeError(e, st);
        }
      } finally {
        _enCurso--;
        _ocupada = false;
        _prioridadEnCurso = null;
        _bombear();
      }
    }();
  }
}

class _Trabajo<T> {
  _Trabajo({
    required this.tarea,
    required this.completer,
    required this.prioridad,
    required this.generacionFondo,
    this.token,
  });

  final Future<T> Function() tarea;
  final Completer<T> completer;
  final PrioridadInferencia prioridad;
  final int generacionFondo;
  final TokenCancelacion? token;
}

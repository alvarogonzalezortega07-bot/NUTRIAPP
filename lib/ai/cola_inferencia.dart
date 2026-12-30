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
  ColaInferencia({DateTime Function()? reloj}) : _reloj = reloj ?? DateTime.now;

  final DateTime Function() _reloj;

  /// IA-20: tras 3 interactivas seguidas, el fondo en espera pasa delante;
  /// y un fondo con >2 min de espera envejece por encima de interactivas.
  static const maxInteractivaConsecutiva = 3;
  static const envejecimientoFondo = Duration(minutes: 2);
  int _consecutivasInteractiva = 0;
  // RA3-IA-20: tras un fondo envejecido, una interactiva en espera no
  // puede quedar detrás de una cadena de fondos envejecidos.
  bool _ultimoFueFondoEnvejecido = false;
  final Map<String, Future<dynamic>> _porClave = {};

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
    String? clave,
  }) {
    final p = prioridad ?? ZonaInferencia.actual;
    // IA-20: deduplicación por clave mientras está en cola o en curso.
    // RA3-IA-20: la clave incluye la prioridad: una petición interactiva
    // no se une a un trabajo de fondo que cancelarFondo puede descartar,
    // ni un fondo hereda el hueco de una interactiva.
    final claveDedup = clave == null ? null : '${p.name}:$clave';
    if (claveDedup != null && _porClave[claveDedup] != null) {
      return _porClave[claveDedup]! as Future<T>;
    }
    final c = Completer<T>();
    if (claveDedup != null) {
      _porClave[claveDedup] = c.future;
      unawaited(
        c.future.then((_) {}, onError: (_) {}).whenComplete(() {
          // Solo se retira si sigue siendo ESTE trabajo: un reintento
          // con la misma clave tras cancelar no pierde su registro.
          if (identical(_porClave[claveDedup], c.future)) {
            final _ = _porClave.remove(claveDedup);
          }
        }),
      );
    }
    final trabajo = _Trabajo<T>(
      tarea: tarea,
      completer: c,
      prioridad: p,
      generacionFondo: _generacionFondo,
      claveDedup: claveDedup,
      token: token,
      encolado: _reloj(),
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
      // RA3-IA-20: liberar la clave ya, no al completar el futuro: un
      // reintento inmediato con la misma clave no hereda la cancelación.
      if (t.claveDedup != null &&
          identical(_porClave[t.claveDedup], t.completer.future)) {
        final _ = _porClave.remove(t.claveDedup);
      }
      if (!t.completer.isCompleted) {
        t.completer.completeError(const InferenciaCancelada());
      }
    }
  }

  bool get fondoEnCurso =>
      _ocupada && _prioridadEnCurso == PrioridadInferencia.fondo;

  void _bombear() {
    if (_ocupada) return;
    final fondoEnvejecido = _fondo.isNotEmpty &&
        !_ultimoFueFondoEnvejecido &&
        (_consecutivasInteractiva >= maxInteractivaConsecutiva ||
            _reloj().difference(_fondo.first.encolado) >= envejecimientoFondo);
    final siguiente = fondoEnvejecido
        ? _fondo.removeFirst()
        : _interactiva.isNotEmpty
            ? _interactiva.removeFirst()
            : (_fondo.isNotEmpty ? _fondo.removeFirst() : null);
    if (siguiente != null) {
      _ultimoFueFondoEnvejecido = fondoEnvejecido;
      _consecutivasInteractiva =
          siguiente.prioridad == PrioridadInferencia.interactiva
              ? _consecutivasInteractiva + 1
              : 0;
    }
    if (siguiente == null) return;
    // IA-21: un token cancelado mientras esperaba en cola no ejecuta.
    if (siguiente.token?.cancelado == true ||
        (siguiente.prioridad == PrioridadInferencia.fondo &&
            siguiente.generacionFondo != _generacionFondo)) {
      if (siguiente.claveDedup != null &&
          identical(
              _porClave[siguiente.claveDedup], siguiente.completer.future)) {
        final _ = _porClave.remove(siguiente.claveDedup);
      }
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
    unawaited(() async {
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
    }());
  }
}

class _Trabajo<T> {
  _Trabajo({
    required this.tarea,
    required this.completer,
    required this.prioridad,
    required this.generacionFondo,
    this.claveDedup,
    this.token,
    required this.encolado,
  });

  final Future<T> Function() tarea;
  final Completer<T> completer;
  final PrioridadInferencia prioridad;
  final int generacionFondo;
  final String? claveDedup;
  final TokenCancelacion? token;
  final DateTime encolado;
}

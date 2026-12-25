/// IA-21: token de cancelación comprobado antes de cada reintento,
/// fragmento y mitad de partición. Cancelar el fondo detiene el bloque en
/// curso y libera la cola; ningún reintento posterior lo resucita.
library;

import 'dart:async';

import 'prioridad_inferencia.dart';

class TokenCancelacion {
  bool _cancelado = false;
  final Completer<void> _alCancelar = Completer<void>();

  bool get cancelado => _cancelado;

  /// Se completa al cancelar (para despertar esperas).
  Future<void> get cuandoCancele => _alCancelar.future;

  void cancelar() {
    if (_cancelado) return;
    _cancelado = true;
    if (!_alCancelar.isCompleted) _alCancelar.complete();
  }

  /// Lanza [InferenciaCancelada] si ya se canceló.
  void comprobar() {
    if (_cancelado) throw const InferenciaCancelada();
  }
}

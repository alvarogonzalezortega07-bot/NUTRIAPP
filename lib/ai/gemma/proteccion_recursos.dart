import 'package:flutter/services.dart';

import '../motor_analisis.dart';
import '../presupuestos_rendimiento.dart';

class EstadoRecursos {
  const EstadoRecursos({
    required this.bateria,
    required this.cargando,
    required this.ramDisponibleMb,
    required this.ramBaja,
  });

  final int bateria;
  final bool cargando;
  final int ramDisponibleMb;
  final bool ramBaja;

  bool get bateriaCritica => !cargando && bateria <= bateriaCriticaPorcentaje;
  bool get memoriaInsuficiente =>
      ramBaja || ramDisponibleMb < ramDisponibleMinimaMb;

  String? get motivoPausa {
    if (bateriaCritica) {
      return 'Batería crítica ($bateria %). Gemma se pausa y reanudará al cargar o recuperar batería.';
    }
    if (memoriaInsuficiente) {
      return 'Poca memoria disponible ($ramDisponibleMb MB). Gemma se pausa y reanudará cuando Android libere RAM.';
    }
    return null;
  }
}

typedef LectorRecursos = Future<EstadoRecursos?> Function();

class ProteccionRecursos {
  ProteccionRecursos({LectorRecursos? leer}) : _leer = leer ?? _leerAndroid;

  static const _canal = MethodChannel('nutriapp/rendimiento');
  final LectorRecursos _leer;

  static Future<EstadoRecursos?> _leerAndroid() async {
    try {
      final r = await _canal.invokeMapMethod<Object?, Object?>(
        'estadoRecursos',
      );
      if (r == null) return null;
      return EstadoRecursos(
        bateria: (r['bateria'] as num?)?.toInt() ?? 100,
        cargando: r['cargando'] == true,
        ramDisponibleMb: (r['ramDisponibleMb'] as num?)?.toInt() ?? 4096,
        ramBaja: r['ramBaja'] == true,
      );
    } on Object {
      return null;
    }
  }

  Future<void> comprobarAntesDeInferir() async {
    final e = await _leer();
    final motivo = e?.motivoPausa;
    if (motivo != null) throw AnalisisPausadoPorRecursos(motivo);
  }
}

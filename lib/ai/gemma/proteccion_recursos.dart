import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

import '../motor_analisis.dart';
import '../presupuestos_rendimiento.dart';

/// IA-12: presupuesto de RAM por variante, backend y visión. El umbral
/// único de 512 MB era insuficiente para cargar E4B (3,66 GB en disco,
/// KV cache de 4 096 y, con visión, el codificador visual en GPU).
enum VarianteGemma { e4b, e2b }

enum BackendIa { gpu, cpu }

/// RAM libre mínima (MB) exigida según el trabajo que se va a hacer.
///
/// Conservador pero compatible con los dispositivos de referencia
/// (Pad 6S Pro 8 GB / Xiaomi 18 Pro 12 GB): cargar E4B exige más que
/// generar con el modelo ya cargado, visión suma el codificador visual y
/// CPU mantiene más pesos en RAM que GPU. Pendiente de medición física.
int ramRequeridaMb({
  required VarianteGemma variante,
  BackendIa backend = BackendIa.gpu,
  bool vision = false,
  bool modeloYaCargado = false,
}) {
  final base = switch ((variante, modeloYaCargado)) {
    (VarianteGemma.e4b, false) => 1536,
    (VarianteGemma.e4b, true) => 768,
    (VarianteGemma.e2b, false) => 1024,
    (VarianteGemma.e2b, true) => 512,
  };
  final extraVision = vision ? (variante == VarianteGemma.e4b ? 512 : 384) : 0;
  final extraCpu = backend == BackendIa.cpu && !modeloYaCargado ? 256 : 0;
  return base + extraVision + extraCpu;
}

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

  /// Umbral histórico mínimo; el presupuesto real es [ramRequeridaMb].
  bool get memoriaInsuficiente =>
      ramBaja || ramDisponibleMb < ramDisponibleMinimaMb;

  bool memoriaInsuficientePara({
    required VarianteGemma variante,
    BackendIa backend = BackendIa.gpu,
    bool vision = false,
    bool modeloYaCargado = false,
  }) =>
      ramBaja ||
      ramDisponibleMb <
          ramRequeridaMb(
            variante: variante,
            backend: backend,
            vision: vision,
            modeloYaCargado: modeloYaCargado,
          );

  String? motivoPausaPara({
    VarianteGemma variante = VarianteGemma.e4b,
    BackendIa backend = BackendIa.gpu,
    bool vision = false,
    bool modeloYaCargado = false,
  }) {
    if (bateriaCritica) {
      return 'Batería crítica ($bateria %). Gemma se pausa y reanudará al cargar o recuperar batería.';
    }
    if (memoriaInsuficientePara(
      variante: variante,
      backend: backend,
      vision: vision,
      modeloYaCargado: modeloYaCargado,
    )) {
      final requerida = ramRequeridaMb(
        variante: variante,
        backend: backend,
        vision: vision,
        modeloYaCargado: modeloYaCargado,
      );
      return 'Poca memoria disponible ($ramDisponibleMb MB; Gemma necesita '
          'unos $requerida MB libres para este trabajo). Gemma se pausa y '
          'reanudará cuando Android libere RAM.';
    }
    return null;
  }

  String? get motivoPausa => motivoPausaPara();
}

typedef LectorRecursos = Future<EstadoRecursos?> Function();

class ProteccionRecursos {
  ProteccionRecursos({LectorRecursos? leer, bool? exigirLectura})
      : _leer = leer ?? _leerAndroid,
        // RA3-IA-16: en Android, sin lectura de RAM/batería no se
        // infiere a ciegas (antes: fallo del canal = permiso, y los
        // valores por defecto eran batería 100 y 4 096 MB libres).
        _exigirLectura = exigirLectura ??
            (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final bool _exigirLectura;

  static const _canal = MethodChannel('nutriapp/rendimiento');
  final LectorRecursos _leer;

  static Future<EstadoRecursos?> _leerAndroid() async {
    try {
      final r = await _canal.invokeMapMethod<Object?, Object?>(
        'estadoRecursos',
      );
      if (r == null) return null;
      final bateria = (r['bateria'] as num?)?.toInt();
      final ram = (r['ramDisponibleMb'] as num?)?.toInt();
      // RA3-IA-16: campos ausentes o imposibles = lectura desconocida,
      // nunca valores optimistas inventados.
      if (bateria == null || bateria < 0 || bateria > 100) return null;
      if (ram == null || ram < 0) return null;
      return EstadoRecursos(
        bateria: bateria,
        cargando: r['cargando'] == true,
        ramDisponibleMb: ram,
        ramBaja: r['ramBaja'] == true,
      );
    } on Object {
      return null;
    }
  }

  /// Comprobación con presupuesto por variante/backend/visión. Se usa
  /// antes de cargar, durante la carga (antes de crear el motor CPU de
  /// retroceso) y antes de generar con el modelo ya cargado.
  Future<void> comprobar({
    VarianteGemma variante = VarianteGemma.e4b,
    BackendIa backend = BackendIa.gpu,
    bool vision = false,
    bool modeloYaCargado = false,
  }) async {
    final e = await _leer();
    if (e == null && _exigirLectura) {
      throw const AnalisisPausadoPorRecursos(
        'No se pudo comprobar la memoria y la batería del dispositivo. '
        'Gemma se pausa y reanudará cuando la comprobación responda.',
      );
    }
    final motivo = e?.motivoPausaPara(
      variante: variante,
      backend: backend,
      vision: vision,
      modeloYaCargado: modeloYaCargado,
    );
    if (motivo != null) throw AnalisisPausadoPorRecursos(motivo);
  }

  Future<void> comprobarAntesDeInferir() => comprobar();
}

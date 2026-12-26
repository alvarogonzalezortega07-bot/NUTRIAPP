/// Telemetría por etapa del agente (sin datos clínicos ni identificadores).
library;

enum EtapaIa {
  preparacion,
  descarga,
  verificacion,
  humo,
  carga,
  ocr,
  folio,
  inferencia,
  consolidacion,
  guardado,
  liberacionRam,
  termica,
  ram,
}

class MuestraEtapa {
  const MuestraEtapa(this.etapa, this.duracionMs, this.cuando);
  final EtapaIa etapa;
  final int duracionMs;
  final DateTime cuando;
}

class TelemetriaIa {
  TelemetriaIa({DateTime Function()? reloj}) : _reloj = reloj ?? DateTime.now;

  final DateTime Function() _reloj;
  final List<MuestraEtapa> _muestras = [];
  int inferencias = 0;
  int precargas = 0;
  int pausasTermicas = 0;
  int pausasRam = 0;

  List<MuestraEtapa> get muestras => List.unmodifiable(_muestras);

  T medir<T>(EtapaIa etapa, T Function() trabajo) {
    final t = Stopwatch()..start();
    try {
      return trabajo();
    } finally {
      registrar(etapa, t.elapsedMilliseconds);
    }
  }

  Future<T> medirAsync<T>(EtapaIa etapa, Future<T> Function() trabajo) async {
    final t = Stopwatch()..start();
    try {
      return await trabajo();
    } finally {
      registrar(etapa, t.elapsedMilliseconds);
    }
  }

  void registrar(EtapaIa etapa, int duracionMs) {
    _muestras.add(MuestraEtapa(etapa, duracionMs, _reloj()));
    if (_muestras.length > 400) {
      _muestras.removeRange(0, _muestras.length - 400);
    }
  }

  void contarInferencia() => inferencias++;
  void contarPrecarga() => precargas++;

  int? percentil(EtapaIa etapa, double p) {
    final v = [
      for (final m in _muestras)
        if (m.etapa == etapa) m.duracionMs,
    ]..sort();
    if (v.isEmpty) return null;
    final i = ((v.length - 1) * p).round().clamp(0, v.length - 1);
    return v[i];
  }

  /// IA-49: resumen local sin datos clínicos, exportable en diagnóstico
  /// con p50/p95 por etapa (carga, OCR, folio, térmica, RAM…).
  Map<String, Object?> resumen() => {
        'inferencias': inferencias,
        'precargas': precargas,
        'pausas_termicas': pausasTermicas,
        'pausas_ram': pausasRam,
        for (final e in EtapaIa.values) ...{
          '${e.name}_n': _muestras.where((m) => m.etapa == e).length,
          '${e.name}_p50': percentil(e, 0.50),
          '${e.name}_p95': percentil(e, 0.95),
        },
      };

  String diagnostico() {
    final r = resumen();
    return r.entries.map((e) => '${e.key}=${e.value}').join('\n');
  }
}

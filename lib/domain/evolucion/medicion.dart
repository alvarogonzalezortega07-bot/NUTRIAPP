/// Evolución y progreso (módulo 13): mediciones con fecha y origen, y
/// cálculos orientativos. Dart puro.
library;

import '../motor/imc.dart';
import '../motor/modelos.dart';

class Medicion {
  const Medicion({
    this.idPropio,
    required this.fecha,
    required this.pesoKg,
    this.cinturaCm,
    this.caderaCm,
    this.grasaPct,
    this.masaMuscularKg,
    this.grasaVisceral,
    this.nota,
    this.origen = 'manual',
    this.alturaCm,
  });

  /// Esquema de serialización: v1 = sin campo `esquema`; v2 = con
  /// `esquema: 2`; v3 (ARQ-31) = `id` propio y `fecha` como instante
  /// UTC (con Z). El lector acepta todas: una fecha antigua sin zona
  /// se interpreta como hora local, como hasta ahora.
  static const versionEsquema = 3;

  /// Identidad propia (ARQ-31): antes el id era el timestamp local
  /// sin zona, con colisiones y reinterpretación al viajar. Null en
  /// mediciones antiguas (se deriva del instante UTC).
  final String? idPropio;

  final DateTime fecha;
  final double pesoKg;
  final double? cinturaCm;
  final double? caderaCm;

  /// Porcentaje de grasa corporal (báscula de bioimpedancia u otro método):
  /// es una estimación del dispositivo.
  final double? grasaPct;

  /// Masa muscular (kg) y nivel de grasa visceral (escala 1–59 de las
  /// básculas de bioimpedancia): estimaciones del dispositivo.
  final double? masaMuscularKg;
  final int? grasaVisceral;
  final String? nota;
  final String origen;

  /// Altura usada para el IMC de esta medición (la del perfil cuando se
  /// registró). Las mediciones antiguas no la tienen: se usa la actual.
  final double? alturaCm;

  /// Copia con la altura usada (si aún no la tiene).
  Medicion conAltura(double? altura) =>
      (alturaCm != null || altura == null || !altura.isFinite)
          ? this
          : Medicion(
              idPropio: idPropio,
              fecha: fecha,
              pesoKg: pesoKg,
              cinturaCm: cinturaCm,
              caderaCm: caderaCm,
              grasaPct: grasaPct,
              masaMuscularKg: masaMuscularKg,
              grasaVisceral: grasaVisceral,
              nota: nota,
              origen: origen,
              alturaCm: altura,
            );

  /// IMC de esta medición con su altura (o [alturaActualCm] si no la tiene).
  EvaluacionImc imc({double? alturaActualCm}) => evaluarImc(
        pesoKg: pesoKg,
        alturaCm: alturaCm ?? alturaActualCm,
        fecha: fecha,
        origen: origen,
      );

  String get id => idPropio ?? fecha.toUtc().toIso8601String();

  /// Copia con identidad propia asignada (ARQ-31).
  Medicion conId(String nuevoId) => Medicion(
        idPropio: nuevoId,
        fecha: fecha,
        pesoKg: pesoKg,
        cinturaCm: cinturaCm,
        caderaCm: caderaCm,
        grasaPct: grasaPct,
        masaMuscularKg: masaMuscularKg,
        grasaVisceral: grasaVisceral,
        nota: nota,
        origen: origen,
        alturaCm: alturaCm,
      );

  Map<String, Object?> aJson() => {
        'esquema': versionEsquema,
        'id': id,
        // Instante UTC con Z (ARQ-31): el mismo momento en cualquier
        // zona; al leer se convierte a hora local para mostrar.
        'fecha': fecha.toUtc().toIso8601String(),
        'peso_kg': pesoKg,
        'cintura_cm': cinturaCm,
        'cadera_cm': caderaCm,
        'grasa_pct': grasaPct,
        'masa_muscular_kg': masaMuscularKg,
        'grasa_visceral': grasaVisceral,
        'nota': nota,
        'origen': origen,
        if (alturaCm != null) 'altura_cm': alturaCm,
      };

  /// Lector estricto: registro corrupto -> [FormatException] (antes un
  /// TypeError/NaN silencioso). Para listas, usar [deJsonTolerante] y
  /// poner en cuarentena solo el registro dañado (ARQ-27).
  static Medicion deJson(Map<String, Object?> j) {
    final m = deJsonTolerante(j);
    if (m == null) {
      throw const FormatException(
        'Medición sin fecha válida o peso finito.',
      );
    }
    return m;
  }

  /// Lector tolerante v1/v2/futuro (ARQ-08/ARQ-27): sin fecha válida o
  /// sin peso finito no hay medición (null, cuarentena); los campos
  /// opcionales no finitos se sanean a null sin contaminar el resto.
  static Medicion? deJsonTolerante(Object? valor) {
    if (valor is! Map) return null;
    final j = valor.cast<String, Object?>();
    final fechaTexto = j['fecha'];
    final fecha = fechaTexto is String ? DateTime.tryParse(fechaTexto) : null;
    final peso = numeroFinito(j['peso_kg']);
    if (fecha == null || peso == null) return null;
    final nota = j['nota'], origen = j['origen'];
    final idGuardado = j['id'];
    return Medicion(
      idPropio:
          idGuardado is String && idGuardado.isNotEmpty ? idGuardado : null,
      // Con Z/offset es un instante: se muestra en hora local. Sin
      // zona (formato antiguo) ya es hora local de entonces.
      fecha: fecha.isUtc ? fecha.toLocal() : fecha,
      pesoKg: peso,
      cinturaCm: numeroFinito(j['cintura_cm']),
      caderaCm: numeroFinito(j['cadera_cm']),
      grasaPct: numeroFinito(j['grasa_pct']),
      masaMuscularKg: numeroFinito(j['masa_muscular_kg']),
      grasaVisceral: enteroFinito(j['grasa_visceral']),
      nota: nota is String ? nota : null,
      origen: origen is String ? origen : 'manual',
      alturaCm: numeroFinito(j['altura_cm']),
    );
  }

  /// Validación de rangos plausibles (evita errores de tecleo).
  static List<String> validar({
    required double? peso,
    double? cintura,
    double? cadera,
    double? grasa,
    double? musculo,
    int? visceral,
  }) {
    final e = <String>[];
    // ARQ-08: NaN/Infinity fuera (las comparaciones con NaN son falsas).
    bool fuera(double? v, double min, double max) =>
        v != null && (!v.isFinite || v < min || v > max);
    if (musculo != null &&
        peso != null &&
        (!musculo.isFinite || musculo < 10 || musculo >= peso)) {
      e.add('Masa muscular entre 10 kg y el peso total.');
    }
    if (visceral != null && (visceral < 1 || visceral > 59)) {
      e.add('Grasa visceral entre 1 y 59 (nivel de la báscula).');
    }
    if (peso == null || fuera(peso, 25, 350)) {
      e.add('Peso entre 25 y 350 kg.');
    }
    if (fuera(cintura, 40, 250)) {
      e.add('Cintura entre 40 y 250 cm.');
    }
    if (fuera(cadera, 50, 250)) {
      e.add('Cadera entre 50 y 250 cm.');
    }
    if (fuera(grasa, 3, 70)) {
      e.add('Grasa corporal entre 3 y 70 %.');
    }
    return e;
  }
}

/// Nivel de grasa visceral de las básculas de bioimpedancia (Tanita y
/// similares): 1–12 saludable; 13–59 exceso. Es una escala del fabricante.
String categoriaVisceral(int nivel) => nivel <= 12 ? 'Saludable' : 'Elevada';

enum Riesgo {
  saludable('Saludable'),
  aumentado('Riesgo aumentado'),
  alto('Riesgo alto');

  const Riesgo(this.etiqueta);
  final String etiqueta;
}

/// Relación cintura/altura (NICE NG246): 0,40–0,49 saludable, 0,50–0,59
/// aumentado, ≥ 0,60 alto. Útil sobre todo con IMC < 35.
/// Un cociente no finito (NaN/Infinity) nunca se clasifica saludable
/// por accidente (ARQ-08): se devuelve el nivel más prudente.
Riesgo riesgoCinturaAltura(double ica) => !ica.isFinite || ica >= 0.6
    ? Riesgo.alto
    : ica >= 0.5
        ? Riesgo.aumentado
        : Riesgo.saludable;

/// Relación cintura/cadera (OMS, 2008): riesgo sustancialmente aumentado
/// con ≥ 0,90 en hombres y ≥ 0,85 en mujeres.
Riesgo riesgoCinturaCadera(double icc, Sexo sexo) =>
    !icc.isFinite || icc >= (sexo == Sexo.hombre ? 0.90 : 0.85)
        ? Riesgo.alto
        : Riesgo.saludable;

class ResumenEvolucion {
  const ResumenEvolucion({
    required this.actual,
    required this.inicial,
    required this.cambioKg,
    required this.cambioPct,
    this.ritmoKgSemana,
    this.imc,
    this.historialImc = const [],
    this.cinturaAltura,
    this.cinturaCadera,
    this.avisos = const [],
  });

  final Medicion actual;
  final Medicion inicial;
  final double cambioKg;
  final double cambioPct;

  /// Pendiente de la recta de mínimos cuadrados (kg/semana); null si hay
  /// menos de 2 mediciones o abarcan menos de 7 días.
  final double? ritmoKgSemana;
  final double? imc;

  /// IMC de cada medición en orden cronológico (cada una con su peso y su
  /// altura de entonces; nunca se reescriben con el peso actual).
  final List<(DateTime, double)> historialImc;
  final double? cinturaAltura;
  final double? cinturaCadera;
  final List<String> avisos;

  static ResumenEvolucion? de(List<Medicion> mediciones, {double? alturaCm}) {
    // ARQ-08: una medición con peso no finito no contamina el resumen.
    final validas = [
      for (final x in mediciones)
        if (x.pesoKg.isFinite && x.pesoKg > 0) x,
    ];
    if (validas.isEmpty) return null;
    final m = validas..sort((a, b) => a.fecha.compareTo(b.fecha));
    final ini = m.first;
    final act = m.last;
    double? ritmo;
    final dias = act.fecha.difference(ini.fecha).inHours / 24;
    if (m.length >= 2 && dias >= 7) {
      final xs = [
        for (final x in m) x.fecha.difference(ini.fecha).inHours / 24,
      ];
      final ys = [for (final x in m) x.pesoKg];
      final mx = xs.reduce((a, b) => a + b) / xs.length;
      final my = ys.reduce((a, b) => a + b) / ys.length;
      var sxy = 0.0, sxx = 0.0;
      for (var i = 0; i < xs.length; i++) {
        sxy += (xs[i] - mx) * (ys[i] - my);
        sxx += (xs[i] - mx) * (xs[i] - mx);
      }
      if (sxx > 0 && sxx.isFinite) ritmo = sxy / sxx * 7;
    }
    final avisos = <String>[];
    // Ritmo de pérdida > 1 % del peso por semana: orientación habitual de
    // pérdida gradual (0,5–1 kg/semana); consultar con un profesional.
    if (ritmo != null && ritmo < 0 && -ritmo > act.pesoKg * 0.01) {
      avisos.add(
        'Pérdida rápida (más del 1 % del peso por semana): conviene '
        'revisarla con un profesional.',
      );
    }
    // RA-52: también ganancia rápida y peso bajo, no solo pérdida.
    if (ritmo != null && ritmo > act.pesoKg * 0.01) {
      avisos.add(
        'Ganancia rápida (más del 1 % del peso por semana): conviene '
        'revisarla con un profesional.',
      );
    }
    final imcActual = evaluarImc(
      pesoKg: act.pesoKg,
      alturaCm: alturaCm ?? act.alturaCm,
    ).resultado?.valor;
    if (imcActual != null && imcActual < 18.5) {
      avisos.add(
        'IMC ${imcActual.toStringAsFixed(1).replaceAll('.', ',')} '
        '(< 18,5, bajo peso): conviene revisarlo con un profesional.',
      );
    }
    final h = (alturaCm != null && alturaCm.isFinite) ? alturaCm : null;
    return ResumenEvolucion(
      actual: act,
      inicial: ini,
      cambioKg: act.pesoKg - ini.pesoKg,
      cambioPct: (act.pesoKg - ini.pesoKg) / ini.pesoKg * 100,
      ritmoKgSemana: ritmo,
      // IMC actual con la altura vigente del perfil (misma fuente que PERFIL).
      imc: evaluarImc(
        pesoKg: act.pesoKg,
        alturaCm: h ?? act.alturaCm,
      ).resultado?.valor,
      historialImc: [
        for (final x in m)
          if (x.imc(alturaActualCm: h).resultado case final r?)
            (x.fecha, r.valor),
      ],
      cinturaAltura: (h == null ||
              act.cinturaCm == null ||
              !act.cinturaCm!.isFinite ||
              h <= 0)
          ? null
          : act.cinturaCm! / h,
      cinturaCadera: (act.cinturaCm == null ||
              act.caderaCm == null ||
              !act.cinturaCm!.isFinite ||
              !act.caderaCm!.isFinite ||
              act.caderaCm! <= 0)
          ? null
          : act.cinturaCm! / act.caderaCm!,
      avisos: avisos,
    );
  }
}

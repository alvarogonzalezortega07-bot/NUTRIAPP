/// Evolución y progreso (módulo 13): mediciones con fecha y origen, y
/// cálculos orientativos. Dart puro.
library;

import '../motor/modelos.dart';

class Medicion {
  const Medicion({
    required this.fecha,
    required this.pesoKg,
    this.cinturaCm,
    this.caderaCm,
    this.grasaPct,
    this.masaMuscularKg,
    this.musculoEsqueleticoKg,
    this.indiceGrasaVisceral,
    this.nota,
    this.origen = 'manual',
  });

  final DateTime fecha;
  final double pesoKg;
  final double? cinturaCm;
  final double? caderaCm;

  /// Porcentaje de grasa corporal (báscula de bioimpedancia u otro método):
  /// es una estimación del dispositivo.
  final double? grasaPct;
  final double? masaMuscularKg;
  final double? musculoEsqueleticoKg;

  /// Índice registrado por la báscula, en la escala del fabricante.
  final double? indiceGrasaVisceral;
  final String? nota;
  final String origen;

  String get id => fecha.toIso8601String();

  Map<String, Object?> aJson() => {
        'fecha': fecha.toIso8601String(),
        'peso_kg': pesoKg,
        'cintura_cm': cinturaCm,
        'cadera_cm': caderaCm,
        'grasa_pct': grasaPct,
        if (masaMuscularKg != null) 'masa_muscular_kg': masaMuscularKg,
        if (musculoEsqueleticoKg != null)
          'musculo_esqueletico_kg': musculoEsqueleticoKg,
        if (indiceGrasaVisceral != null)
          'indice_grasa_visceral': indiceGrasaVisceral,
        'nota': nota,
        'origen': origen,
      };

  static Medicion deJson(Map<String, Object?> j) => Medicion(
        fecha: DateTime.parse(j['fecha']! as String),
        pesoKg: (j['peso_kg']! as num).toDouble(),
        cinturaCm: (j['cintura_cm'] as num?)?.toDouble(),
        caderaCm: (j['cadera_cm'] as num?)?.toDouble(),
        grasaPct: (j['grasa_pct'] as num?)?.toDouble(),
        masaMuscularKg: (j['masa_muscular_kg'] as num?)?.toDouble(),
        musculoEsqueleticoKg: (j['musculo_esqueletico_kg'] as num?)?.toDouble(),
        indiceGrasaVisceral: (j['indice_grasa_visceral'] as num?)?.toDouble(),
        nota: j['nota'] as String?,
        origen: (j['origen'] as String?) ?? 'manual',
      );

  /// Validación de rangos plausibles (evita errores de tecleo).
  static List<String> validar({
    required double? peso,
    double? cintura,
    double? cadera,
    double? grasa,
    double? masaMuscular,
    double? musculoEsqueletico,
    double? indiceGrasaVisceral,
  }) {
    final e = <String>[];
    if (peso == null || !peso.isFinite || peso < 25 || peso > 350) {
      e.add('Peso entre 25 y 350 kg.');
    }
    if (cintura != null &&
        (!cintura.isFinite || cintura < 40 || cintura > 250)) {
      e.add('Cintura entre 40 y 250 cm.');
    }
    if (cadera != null && (!cadera.isFinite || cadera < 50 || cadera > 250)) {
      e.add('Cadera entre 50 y 250 cm.');
    }
    if (grasa != null && (!grasa.isFinite || grasa < 3 || grasa > 70)) {
      e.add('Grasa corporal entre 3 y 70 %.');
    }
    if (masaMuscular != null &&
        (!masaMuscular.isFinite ||
            masaMuscular <= 0 ||
            (peso != null && masaMuscular > peso))) {
      e.add('La masa muscular debe ser positiva y no superar el peso.');
    }
    if (musculoEsqueletico != null &&
        (!musculoEsqueletico.isFinite ||
            musculoEsqueletico <= 0 ||
            (masaMuscular != null && musculoEsqueletico > masaMuscular) ||
            (peso != null && musculoEsqueletico > peso))) {
      e.add('Comprueba el músculo esquelético registrado en kg.');
    }
    if (indiceGrasaVisceral != null &&
        (!indiceGrasaVisceral.isFinite || indiceGrasaVisceral < 0)) {
      e.add('El índice de grasa visceral debe ser un número positivo o cero.');
    }
    return e;
  }
}

enum Riesgo {
  saludable('Saludable'),
  aumentado('Riesgo aumentado'),
  alto('Riesgo alto');

  const Riesgo(this.etiqueta);
  final String etiqueta;
}

/// Relación cintura/altura (NICE NG246): 0,40–0,49 saludable, 0,50–0,59
/// aumentado, ≥ 0,60 alto. Útil sobre todo con IMC < 35.
Riesgo riesgoCinturaAltura(double ica) => ica >= 0.6
    ? Riesgo.alto
    : ica >= 0.5
        ? Riesgo.aumentado
        : Riesgo.saludable;

/// Relación cintura/cadera (OMS, 2008): riesgo sustancialmente aumentado
/// con ≥ 0,90 en hombres y ≥ 0,85 en mujeres.
Riesgo riesgoCinturaCadera(double icc, Sexo sexo) =>
    icc >= (sexo == Sexo.hombre ? 0.90 : 0.85) ? Riesgo.alto : Riesgo.saludable;

class ResumenEvolucion {
  const ResumenEvolucion({
    required this.actual,
    required this.inicial,
    required this.cambioKg,
    required this.cambioPct,
    this.ritmoKgSemana,
    this.imc,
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
  final double? cinturaAltura;
  final double? cinturaCadera;
  final List<String> avisos;

  static ResumenEvolucion? de(List<Medicion> mediciones, {double? alturaCm}) {
    if (mediciones.isEmpty) return null;
    final m = List.of(mediciones)..sort((a, b) => a.fecha.compareTo(b.fecha));
    final ini = m.first;
    final act = m.last;
    double? ritmo;
    final dias = act.fecha.difference(ini.fecha).inHours / 24;
    if (m.length >= 2 && dias >= 7) {
      final xs = [
        for (final x in m) x.fecha.difference(ini.fecha).inHours / 24
      ];
      final ys = [for (final x in m) x.pesoKg];
      final mx = xs.reduce((a, b) => a + b) / xs.length;
      final my = ys.reduce((a, b) => a + b) / ys.length;
      var sxy = 0.0, sxx = 0.0;
      for (var i = 0; i < xs.length; i++) {
        sxy += (xs[i] - mx) * (ys[i] - my);
        sxx += (xs[i] - mx) * (xs[i] - mx);
      }
      if (sxx > 0) ritmo = sxy / sxx * 7;
    }
    final avisos = <String>[];
    // Ritmo de pérdida > 1 % del peso por semana: orientación habitual de
    // pérdida gradual (0,5–1 kg/semana); consultar con un profesional.
    if (ritmo != null && ritmo < 0 && -ritmo > act.pesoKg * 0.01) {
      avisos.add('Pérdida rápida (más del 1 % del peso por semana): conviene '
          'revisarla con un profesional.');
    }
    final h = alturaCm;
    return ResumenEvolucion(
      actual: act,
      inicial: ini,
      cambioKg: act.pesoKg - ini.pesoKg,
      cambioPct: (act.pesoKg - ini.pesoKg) / ini.pesoKg * 100,
      ritmoKgSemana: ritmo,
      imc: h == null ? null : act.pesoKg / ((h / 100) * (h / 100)),
      cinturaAltura:
          (h == null || act.cinturaCm == null) ? null : act.cinturaCm! / h,
      cinturaCadera: (act.cinturaCm == null || act.caderaCm == null)
          ? null
          : act.cinturaCm! / act.caderaCm!,
      avisos: avisos,
    );
  }
}

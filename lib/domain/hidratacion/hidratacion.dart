/// Hidratación inteligente (módulo 18). Dart puro.
///
/// Referencia: EFSA (2010), ingesta adecuada de agua TOTAL 2,0 L/día en
/// mujeres y 2,5 L/día en hombres; los alimentos aportan ≈ 20 %, de modo
/// que el objetivo de BEBIDA es el 80 %: 1.600 ml y 2.000 ml. Se suma una
/// estimación orientativa por ejercicio (500 ml por hora) y por calor
/// (500 ml) y se limita a 4.000 ml para evitar objetivos excesivos.
library;

import '../motor/modelos.dart';

const mlPorHoraEjercicio = 500;
const mlPorCalor = 500;
const maximoObjetivoMl = 4000;

/// Tope prudente con restricción de líquidos registrada (RA-28): no
/// se suma ejercicio ni calor y nunca se supera este objetivo sin
/// confirmación profesional.
const maximoObjetivoRestriccionMl = 1500;

int objetivoBebidaMl({
  Sexo? sexo,
  int minutosEjercicio = 0,
  bool calor = false,
  bool restriccionLiquidos = false,
}) {
  if (restriccionLiquidos) return maximoObjetivoRestriccionMl;
  final base = switch (sexo) {
    Sexo.hombre => 2000, // 80 % de 2,5 L
    Sexo.mujer => 1600, // 80 % de 2,0 L
    null => 1800,
  };
  final ejercicio =
      (minutosEjercicio.clamp(0, 600) * mlPorHoraEjercicio / 60 / 50).round() *
          50;
  final total = base + ejercicio + (calor ? mlPorCalor : 0);
  return total > maximoObjetivoMl ? maximoObjetivoMl : total;
}

class DiaHidratacion {
  const DiaHidratacion({
    this.ml = 0,
    this.minutosEjercicio = 0,
    this.calor = false,
  });

  final int ml;
  final int minutosEjercicio;
  final bool calor;

  DiaHidratacion copiar({int? ml, int? minutosEjercicio, bool? calor}) =>
      DiaHidratacion(
        ml: ml ?? this.ml,
        minutosEjercicio: minutosEjercicio ?? this.minutosEjercicio,
        calor: calor ?? this.calor,
      );

  Map<String, Object?> aJson() => {
        'ml': ml,
        'ejercicio_min': minutosEjercicio,
        'calor': calor,
      };

  static DiaHidratacion deJson(Map<String, Object?> j) => DiaHidratacion(
        ml: (j['ml'] as num?)?.toInt() ?? 0,
        minutosEjercicio: (j['ejercicio_min'] as num?)?.toInt() ?? 0,
        calor: j['calor'] == true,
      );
}

String claveDia(DateTime f) =>
    '${f.year}-${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

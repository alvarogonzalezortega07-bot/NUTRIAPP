/// Panel de vitaminas y minerales (módulo 19). Dart puro.
///
/// Referencias EFSA para adultos (valores comprobados):
/// vitamina C PRI 110 mg (H) / 95 mg (M) · vitamina D AI 15 µg ·
/// vitamina B12 AI 4 µg · calcio PRI 1.000 mg (18–24 años) / 950 mg (≥ 25) ·
/// hierro PRI 11 mg (H y M ≥ 50 años, aprox. posmenopausia) / 16 mg (M <
/// 50) · magnesio AI 350 mg (H) / 300 mg (M) · potasio AI 3.500 mg ·
/// fibra AI 25 g · sodio: 2,0 g/día como ingesta segura y adecuada (límite).
/// Una ingesta baja no diagnostica una deficiencia.
library;

import '../alimentos/alimento.dart';
import '../dieta/plan.dart';
import '../motor/modelos.dart';

enum TipoReferencia { pri, ai, limite }

class Referencia {
  const Referencia(this.clave, this.nombre, this.unidad, this.valor, this.tipo);
  final String clave;
  final String nombre;
  final String unidad;
  final double valor;
  final TipoReferencia tipo;

  String get siglas => switch (tipo) {
        TipoReferencia.pri => 'PRI',
        TipoReferencia.ai => 'AI',
        TipoReferencia.limite => 'máx.',
      };
}

List<Referencia> referenciasEfsa({Sexo? sexo, int? edad}) {
  final mujer = sexo == Sexo.mujer;
  return [
    const Referencia('fibra_g', 'Fibra', 'g', 25, TipoReferencia.ai),
    Referencia(
      'vitamina_c_mg',
      'Vitamina C',
      'mg',
      mujer ? 95 : 110,
      TipoReferencia.pri,
    ),
    const Referencia(
      'vitamina_d_ug',
      'Vitamina D',
      'µg',
      15,
      TipoReferencia.ai,
    ),
    const Referencia(
      'vitamina_b12_ug',
      'Vitamina B12',
      'µg',
      4,
      TipoReferencia.ai,
    ),
    Referencia(
      'calcio_mg',
      'Calcio',
      'mg',
      (edad != null && edad < 25) ? 1000 : 950,
      TipoReferencia.pri,
    ),
    Referencia(
      'hierro_mg',
      'Hierro',
      'mg',
      (mujer && (edad == null || edad < 50)) ? 16 : 11,
      TipoReferencia.pri,
    ),
    Referencia(
      'magnesio_mg',
      'Magnesio',
      'mg',
      mujer ? 300 : 350,
      TipoReferencia.ai,
    ),
    const Referencia('potasio_mg', 'Potasio', 'mg', 3500, TipoReferencia.ai),
    const Referencia('sodio_mg', 'Sodio', 'mg', 2000, TipoReferencia.limite),
  ];
}

class Cobertura {
  const Cobertura(
    this.referencia,
    this.ingesta,
    this.datosCompletos,
    this.fuentes,
  );

  final Referencia referencia;

  /// Media diaria estimada (cada opción de una comida, igual de probable).
  final double ingesta;

  /// false si algún alimento del plan no tiene dato de este nutriente.
  final bool datosCompletos;

  /// Alimentos permitidos con más aporte por ración típica (sugerencias).
  final List<String> fuentes;

  double get porcentaje => ingesta / referencia.valor * 100;

  /// Bajo la referencia (o sobre el límite en el caso del sodio).
  bool get atencion => referencia.tipo == TipoReferencia.limite
      ? porcentaje > 100
      : porcentaje < 80;
}

/// Estimación diaria del plan y comparación con las referencias.
List<Cobertura> coberturaPlan(
  PlanMensual plan,
  BaseAlimentos base, {
  Sexo? sexo,
  int? edad,
}) {
  final refs = referenciasEfsa(sexo: sexo, edad: edad);
  return [for (final r in refs) _cobertura(r, plan, base)];
}

Cobertura _cobertura(Referencia r, PlanMensual plan, BaseAlimentos base) {
  var total = 0.0;
  var completo = true;
  for (final c in plan.comidas) {
    if (c.alternativas.isEmpty) continue;
    var suma = 0.0;
    for (final alt in c.alternativas) {
      for (final rac in alt.raciones) {
        double? v100;
        if (r.clave == 'fibra_g') {
          final g = rac.nutrientes.fibraG;
          v100 = g == null || rac.gramos == 0 ? null : g / rac.gramos * 100;
        } else {
          v100 = base.porId(rac.alimentoId)?.micros[r.clave];
        }
        if (v100 == null) {
          completo = false;
          continue;
        }
        suma += v100 * rac.gramos / 100;
      }
    }
    total += suma / c.alternativas.length;
  }
  final excluidos = plan.alergenosExcluidos;
  final candidatos = [
    for (final a in base.alimentos)
      if (a.roles.isNotEmpty &&
          a.alergenos.intersection(excluidos).isEmpty &&
          (r.clave == 'fibra_g' ? a.por100g.fibraG : a.micros[r.clave]) != null)
        a,
  ];
  double aporte(Alimento a) {
    final v = r.clave == 'fibra_g' ? a.por100g.fibraG! : a.micros[r.clave]!;
    final racion = a.racionMaxG ?? 150; // ración típica
    return v * racion / 100;
  }

  candidatos.sort((x, y) {
    final c = aporte(y).compareTo(aporte(x));
    return c != 0 ? c : x.id.compareTo(y.id);
  });
  return Cobertura(
    r,
    total,
    completo,
    r.tipo == TipoReferencia.limite
        ? const []
        : [for (final a in candidatos.take(3)) a.nombre],
  );
}

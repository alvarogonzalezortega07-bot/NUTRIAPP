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
  const Referencia(
    this.clave,
    this.nombre,
    this.unidad,
    this.valor,
    this.tipo, {
    this.valorMaximo,
  });
  final String clave;
  final String nombre;
  final String unidad;

  /// Referencia usada para el porcentaje. Sin sexo conocido es el
  /// extremo prudente del rango (ARQ-22), nunca «hombre por defecto»
  /// en silencio: [valorMaximo] guarda el otro extremo.
  final double valor;

  /// Otro extremo del rango cuando la referencia depende del sexo o
  /// la edad y no se conoce (ARQ-22). Null si es única.
  final double? valorMaximo;
  final TipoReferencia tipo;

  bool get esRango => valorMaximo != null && valorMaximo != valor;

  String get siglas => switch (tipo) {
        TipoReferencia.pri => 'PRI',
        TipoReferencia.ai => 'AI',
        TipoReferencia.limite => 'máx.',
      };
}

List<Referencia> referenciasEfsa({Sexo? sexo, int? edad}) {
  final mujer = sexo == Sexo.mujer;
  final hombre = sexo == Sexo.hombre;
  return [
    const Referencia('fibra_g', 'Fibra', 'g', 25, TipoReferencia.ai),
    Referencia(
      'vitamina_c_mg',
      'Vitamina C',
      'mg',
      // Sin sexo: rango 95–110; porcentaje contra 110 (prudente).
      mujer ? 95 : 110,
      TipoReferencia.pri,
      valorMaximo: sexo == null ? 95 : null,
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
      valorMaximo: edad == null ? 1000 : null,
    ),
    Referencia(
      'hierro_mg',
      'Hierro',
      'mg',
      // Sin sexo (o mujer sin edad): rango 11–16, porcentaje
      // prudente contra 16.
      (hombre || (mujer && edad != null && edad >= 50)) ? 11 : 16,
      TipoReferencia.pri,
      valorMaximo: (sexo == null || (mujer && edad == null)) ? 11 : null,
    ),
    Referencia(
      'magnesio_mg',
      'Magnesio',
      'mg',
      mujer ? 300 : 350,
      TipoReferencia.ai,
      valorMaximo: sexo == null ? 300 : null,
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

  /// Porcentaje como cota inferior cuando faltan datos (ARQ-22): la
  /// ingesta real es ≥ la estimada; nunca se presenta como cifra
  /// exacta si algún alimento no tiene el dato.
  String get porcentajeTexto {
    final p = porcentaje.round();
    if (!datosCompletos) return '≥ $p % (faltan datos)';
    if (referencia.esRango) {
      final otro = (ingesta / referencia.valorMaximo! * 100).round();
      final bajo = p < otro ? p : otro;
      final alto = p < otro ? otro : p;
      return '$bajo–$alto % (según sexo/edad)';
    }
    return '$p %';
  }

  /// Bajo la referencia (o sobre el límite en el caso del sodio).
  bool get atencion => referencia.tipo == TipoReferencia.limite
      ? porcentaje > 100
      : porcentaje < 80;

  /// RA-26: límite (sodio) con datos incompletos y cota inferior bajo
  /// el límite: no es «cumplido», es no verificable.
  bool get noVerificable =>
      referencia.tipo == TipoReferencia.limite &&
      !datosCompletos &&
      porcentaje <= 100;
}

/// Estimación diaria del plan y comparación con las referencias.
/// [alimentosExcluidos] y [alergenosExcluidos] acotan las fuentes
/// sugeridas igual que el generador (ARQ-22): nunca se sugiere un
/// alimento excluido por preferencia o clínica.
List<Cobertura> coberturaPlan(
  PlanMensual plan,
  BaseAlimentos base, {
  Sexo? sexo,
  int? edad,
  Set<String> alimentosExcluidos = const {},
  Set<Alergeno> alergenosExcluidos = const {},
  bool evitarPotasioAlto = false,
  bool embarazo = false,
  bool lactancia = false,
}) {
  final refs = referenciasEfsa(sexo: sexo, edad: edad);
  return [
    for (final r in refs)
      _cobertura(
        r,
        plan,
        base,
        alimentosExcluidos: alimentosExcluidos,
        alergenosExcluidos: alergenosExcluidos,
        evitarPotasioAlto: evitarPotasioAlto,
        embarazo: embarazo,
        lactancia: lactancia,
      ),
  ];
}

Cobertura _cobertura(
  Referencia r,
  PlanMensual plan,
  BaseAlimentos base, {
  Set<String> alimentosExcluidos = const {},
  Set<Alergeno> alergenosExcluidos = const {},
  bool evitarPotasioAlto = false,
  bool embarazo = false,
  bool lactancia = false,
}) {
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
  final excluidos = {...plan.alergenosExcluidos, ...alergenosExcluidos};
  final candidatos = [
    for (final a in base.alimentos)
      if (a.roles.isNotEmpty &&
          !alimentosExcluidos.contains(a.id) &&
          a.alergenos.intersection(excluidos).isEmpty &&
          // RA-26: con contexto renal/hiperpotasemia no se sugiere
          // potasio ni alimentos muy ricos en potasio como fuente.
          !(evitarPotasioAlto &&
              (r.clave == 'potasio_mg' ||
                  (a.micros['potasio_mg'] ?? 0) > 600)) &&
          // RA3-ARQ-21: en embarazo no se sugiere hígado como
          // fuente (vitamina A preformada en exceso).
          !(embarazo && a.id.contains('higado')) &&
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

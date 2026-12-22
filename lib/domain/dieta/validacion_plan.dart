/// Validación determinista de un plan antes de guardarlo (IA-04).
/// Comprueba alimentos, cantidades, energía, macros, alérgenos y exclusiones.
library;

import '../alimentos/alimento.dart';
import '../compra/lista_compra.dart';
import '../motor/modelos.dart';
import 'plan.dart';

class ResultadoValidacionPlan {
  const ResultadoValidacionPlan.ok() : errores = const [];
  const ResultadoValidacionPlan.error(this.errores);
  final List<String> errores;
  bool get esValido => errores.isEmpty;
}

ResultadoValidacionPlan validarPlanAntesDeGuardar(
  PlanMensual plan,
  BaseAlimentos base, {
  Set<Alergeno> alergenosExcluidos = const {},
  Set<String> alimentosExcluidos = const {},
}) {
  final errores = <String>[];
  if (plan.kcalObjetivo < 1000 || plan.kcalObjetivo > 5000) {
    errores.add('Energía fuera del rango seguro.');
  }
  if (plan.pctProteina + plan.pctGrasa + plan.pctCarbohidratos != 100) {
    errores.add('Los macros no suman 100 %.');
  }
  if (plan.comidas.isEmpty) errores.add('El plan no tiene comidas.');
  final excluidos = {...alergenosExcluidos, ...plan.alergenosExcluidos};
  for (final c in plan.comidas) {
    if (c.alternativas.isEmpty) {
      errores.add('${c.tipo.etiqueta}: sin alternativas.');
    }
    for (final alt in c.alternativas) {
      var kcal = 0.0, p = 0.0, g = 0.0, h = 0.0;
      for (final r in alt.raciones) {
        final a = base.porId(r.alimentoId);
        if (a == null) {
          errores.add('Alimento desconocido: ${r.alimentoId}');
          continue;
        }
        if (r.gramos <= 0) errores.add('${r.nombre}: cantidad no positiva.');
        if (a.alergenos.intersection(excluidos).isNotEmpty) {
          errores.add('${r.nombre} contiene un alérgeno excluido.');
        }
        if (alimentosExcluidos.contains(a.id)) {
          errores.add('${r.nombre} está excluido y aparece en el plan.');
        }
        final n = a.paraGramos(r.gramos);
        kcal += n.kcal;
        p += n.proteinaG;
        g += n.grasaG;
        h += n.carbohidratosG;
        // Coherencia ración ↔ nutrientes guardados.
        if ((n.kcal - r.nutrientes.kcal).abs() > 1.5) {
          errores.add(
            '${r.nombre}: las kcal de la ración no coinciden con ${r.gramos} g.',
          );
        }
      }
      if (alt.raciones.isNotEmpty && (kcal - alt.totales.kcal).abs() > 2) {
        errores.add(
          '${c.tipo.etiqueta}: la energía de la alternativa no cuadra.',
        );
      }
      final macrosKcal = p * 4 + g * 9 + h * 4;
      if (kcal > 0 && (macrosKcal - kcal).abs() / kcal > 0.12) {
        errores.add('${c.tipo.etiqueta}: macros e energía no son coherentes.');
      }
    }
  }
  // La lista de la compra debe poder calcularse con el mismo plan.
  final compra = CalculadoraCompra(base).calcular(plan, 1, 7);
  if (plan.comidas.isNotEmpty && compra.isEmpty) {
    errores.add('La lista de la compra quedó vacía a partir del plan.');
  }
  return errores.isEmpty
      ? const ResultadoValidacionPlan.ok()
      : ResultadoValidacionPlan.error(errores);
}

/// Firma de incompatibilidad: no se guarda un plan inválido ni se pisa el anterior.
Resultado<PlanMensual> aceptarPlanSiValido(
  Resultado<PlanMensual> generado,
  BaseAlimentos base, {
  Set<Alergeno> alergenosExcluidos = const {},
  Set<String> alimentosExcluidos = const {},
}) {
  final plan = generado.valor;
  if (!generado.esValido || plan == null) return generado;
  final v = validarPlanAntesDeGuardar(
    plan,
    base,
    alergenosExcluidos: alergenosExcluidos,
    alimentosExcluidos: alimentosExcluidos,
  );
  if (!v.esValido) {
    return Resultado.error([
      for (final e in v.errores) ErrorValidacion('validacion', e),
    ]);
  }
  return generado;
}

/// Validación determinista de un plan antes de guardarlo (IA-04).
/// Comprueba alimentos, cantidades, energía, macros, alérgenos y exclusiones.
///
/// Dos niveles (Fase 3, bloque A):
/// - `errores`: bloquean el guardado (alérgeno excluido, alimento
///   desconocido, cantidades no positivas, incoherencias de nutrientes).
/// - `avisos`: desviaciones nutricionales reales que no bloquean pero
///   nunca se silencian: macros del día fuera de ±5 puntos del reparto
///   (ARQ-03), sodio diario sobre el límite, azúcares y grasa saturada
///   sobre el 10 % de la energía cuando hay dato (ARQ-14), proteína
///   sobre el tope renal en gramos (ARQ-06) y raciones sobre su máximo
///   (ARQ-04). El generador ya avisa de lo mismo en el plan; esta
///   validación lo reverifica de forma independiente desde la base.
library;

import '../alimentos/alimento.dart';
import '../compra/lista_compra.dart';
import '../motor/modelos.dart';
import 'plan.dart';

class ResultadoValidacionPlan {
  const ResultadoValidacionPlan.ok({this.avisos = const []})
      : errores = const [];
  const ResultadoValidacionPlan.error(this.errores, {this.avisos = const []});
  final List<String> errores;

  /// Desviaciones nutricionales comprobadas (no bloquean el guardado).
  final List<String> avisos;
  bool get esValido => errores.isEmpty;
}

/// Totales reales de una alternativa, recalculados desde la base.
class _Totales {
  double kcal = 0, p = 0, g = 0, h = 0, fibra = 0;
  double sodio = 0, azucares = 0, saturada = 0;
  bool sodioConocido = true, azucaresConocidos = true, saturadaConocida = true;

  void sumar(_Totales o) {
    kcal += o.kcal;
    p += o.p;
    g += o.g;
    h += o.h;
    fibra += o.fibra;
    sodio += o.sodio;
    azucares += o.azucares;
    saturada += o.saturada;
    sodioConocido = sodioConocido && o.sodioConocido;
    azucaresConocidos = azucaresConocidos && o.azucaresConocidos;
    saturadaConocida = saturadaConocida && o.saturadaConocida;
  }
}

ResultadoValidacionPlan validarPlanAntesDeGuardar(
  PlanMensual plan,
  BaseAlimentos base, {
  Set<Alergeno> alergenosExcluidos = const {},
  Set<String> alimentosExcluidos = const {},
  double? limiteProteinaG,
  double limiteSodioMg = 2300,
}) {
  final errores = <String>[];
  final avisos = <String>[];
  // RA3-ARQ-10: límites no finitos/negativos desactivaban en
  // silencio las comprobaciones de sodio/proteína (comparar con
  // NaN siempre es falso).
  if (limiteProteinaG != null &&
      (!limiteProteinaG.isFinite || limiteProteinaG <= 0)) {
    errores.add('Límite de proteína no válido (debe ser finito y positivo).');
  }
  if (!limiteSodioMg.isFinite || limiteSodioMg <= 0) {
    errores.add('Límite de sodio no válido (debe ser finito y positivo).');
  }
  // RA3-ARQ-03/10: alérgenos en cuarentena del propio plan bloquean
  // guardar/sustituir igual que los del perfil bloquean generar.
  if (plan.alergenosDesconocidos.isNotEmpty) {
    errores.add(
      'El plan conserva alérgenos no reconocidos '
      '(${plan.alergenosDesconocidos.join(', ')}): su exclusión no '
      'es garantizable.',
    );
  }
  if (plan.kcalObjetivo < 1000 || plan.kcalObjetivo > 5000) {
    errores.add('Energía fuera del rango seguro.');
  }
  if (plan.pctProteina + plan.pctGrasa + plan.pctCarbohidratos != 100) {
    errores.add('Los macros no suman 100 %.');
  }
  // ARQ-11: invariantes del agregado que faltaban.
  if (plan.pctProteina < 0 || plan.pctGrasa < 0 || plan.pctCarbohidratos < 0) {
    errores.add('Ningún porcentaje de macros puede ser negativo.');
  }
  if (plan.pctProteina > 100 ||
      plan.pctGrasa > 100 ||
      plan.pctCarbohidratos > 100) {
    errores.add('Ningún porcentaje de macros puede superar el 100 %.');
  }
  if (plan.mes < 1 || plan.mes > 12) {
    errores.add('Mes del plan fuera de 1–12 (${plan.mes}).');
  }
  if (plan.anio < 2000 || plan.anio > 2100) {
    errores.add('Año del plan no plausible (${plan.anio}).');
  }
  if (plan.version < 1) {
    errores.add('La versión del plan debe ser ≥ 1.');
  }
  if (plan.comidas.isEmpty) errores.add('El plan no tiene comidas.');
  // RA3-ARQ-10: opciones desiguales entre comidas dejaban las
  // alternativas sobrantes sin validar como día completo.
  if (plan.comidas.isNotEmpty) {
    final cuentas = plan.comidas.map((c) => c.alternativas.length).toSet();
    if (cuentas.length > 1) {
      errores.add(
        'Las comidas tienen distinto número de opciones '
        '(${cuentas.join('/')}); el día completo no es validable.',
      );
    }
  }
  final tiposVistos = <TipoComida>{};
  for (final c in plan.comidas) {
    if (!tiposVistos.add(c.tipo)) {
      errores.add('${c.tipo.etiqueta}: comida repetida en el plan.');
    }
    if (c.kcalObjetivo <= 0) {
      errores.add('${c.tipo.etiqueta}: objetivo de kcal no positivo.');
    }
  }
  final excluidos = {...alergenosExcluidos, ...plan.alergenosExcluidos};
  final totalesPorComida = <List<_Totales>>[];
  for (final c in plan.comidas) {
    if (c.alternativas.isEmpty) {
      errores.add('${c.tipo.etiqueta}: sin alternativas.');
    }
    final totalesComida = <_Totales>[];
    for (var ai = 0; ai < c.alternativas.length; ai++) {
      final alt = c.alternativas[ai];
      if (alt.raciones.isEmpty) {
        errores.add('${c.tipo.etiqueta}, opción ${ai + 1}: alternativa vacía.');
      }
      final t = _Totales();
      for (final r in alt.raciones) {
        final a = base.porId(r.alimentoId);
        if (a == null) {
          errores.add('Alimento desconocido: ${r.alimentoId}');
          continue;
        }
        if (!r.gramos.isFinite || r.gramos <= 0) {
          errores.add('${r.nombre}: cantidad no positiva o no finita.');
        }
        // ARQ-11: gramos máximos absolutos por ración (el máximo del
        // alimento ya avisa abajo; esto bloquea lo absurdo).
        if (r.gramos > 1000) {
          errores.add(
            '${r.nombre}: ${r.gramos.round()} g en una ración supera '
            'el máximo absoluto de 1.000 g.',
          );
        }
        if (a.racionMinG != null &&
            r.gramos > 0 &&
            r.gramos < a.racionMinG! - 0.01) {
          avisos.add(
            '${c.tipo.etiqueta}, opción ${ai + 1}: ${r.nombre} '
            '${r.gramos.round()} g está bajo su ración mínima de '
            '${a.racionMinG!.round()} g.',
          );
        }
        if (a.alergenos.intersection(excluidos).isNotEmpty) {
          errores.add('${r.nombre} contiene un alérgeno excluido.');
        }
        if (alimentosExcluidos.contains(a.id)) {
          errores.add('${r.nombre} está excluido y aparece en el plan.');
        }
        // ARQ-04: ración sobre el máximo del alimento.
        if (a.racionMaxG != null && r.gramos > a.racionMaxG! + 0.01) {
          avisos.add(
            '${c.tipo.etiqueta}, opción ${ai + 1}: ${r.nombre} '
            '${r.gramos.round()} g supera su ración máxima de '
            '${a.racionMaxG!.round()} g.',
          );
        }
        final n = a.paraGramos(r.gramos);
        t.kcal += n.kcal;
        t.p += n.proteinaG;
        t.g += n.grasaG;
        t.h += n.carbohidratosG;
        t.fibra += n.fibraG ?? 0;
        final sodio = a.micros['sodio_mg'];
        if (sodio == null) {
          t.sodioConocido = false;
        } else {
          t.sodio += sodio * r.gramos / 100;
        }
        final azucares = a.micros['azucares_g'];
        if (azucares == null) {
          t.azucaresConocidos = false;
        } else {
          t.azucares += azucares * r.gramos / 100;
        }
        final saturada = a.micros['grasa_saturada_g'];
        if (saturada == null) {
          t.saturadaConocida = false;
        } else {
          t.saturada += saturada * r.gramos / 100;
        }
        // RA3-ARQ-10: el nombre guardado debe ser el del alimento
        // de la base (un nombre manipulado presentaba otro alimento).
        if (r.nombre != a.nombre) {
          errores.add(
            'La ración «${r.nombre}» no coincide con el alimento '
            '«${a.nombre}» de la base.',
          );
        }
        // Coherencia ración ↔ nutrientes guardados, todos los
        // macros y con finitud explícita: un NaN guardado pasaba
        // porque (x - NaN).abs() > tolerancia es falso.
        bool incoherente(double esperado, double guardado, double tol) =>
            !guardado.isFinite || (esperado - guardado).abs() > tol;
        if (incoherente(n.kcal, r.nutrientes.kcal, 1.5) ||
            incoherente(n.proteinaG, r.nutrientes.proteinaG, 0.6) ||
            incoherente(n.grasaG, r.nutrientes.grasaG, 0.6) ||
            incoherente(n.carbohidratosG, r.nutrientes.carbohidratosG, 0.6) ||
            (r.nutrientes.fibraG != null &&
                incoherente(n.fibraG ?? 0, r.nutrientes.fibraG!, 0.6))) {
          errores.add(
            '${r.nombre}: los nutrientes de la ración no coinciden '
            'con ${r.gramos} g según la base.',
          );
        }
      }
      totalesComida.add(t);
      if (alt.raciones.isNotEmpty &&
          (!alt.totales.kcal.isFinite ||
              !alt.totales.proteinaG.isFinite ||
              !alt.totales.grasaG.isFinite ||
              !alt.totales.carbohidratosG.isFinite ||
              (t.kcal - alt.totales.kcal).abs() > 2 ||
              (t.p - alt.totales.proteinaG).abs() > 1 ||
              (t.g - alt.totales.grasaG).abs() > 1 ||
              (t.h - alt.totales.carbohidratosG).abs() > 1)) {
        errores.add(
          '${c.tipo.etiqueta}: la energía de la alternativa no cuadra.',
        );
      }
      // ARQ-03: kcal reales de cada alternativa frente a su objetivo.
      if (c.kcalObjetivo > 0 && t.kcal > 0) {
        final desv = (t.kcal - c.kcalObjetivo) / c.kcalObjetivo * 100;
        if (desv.abs() > 10) {
          avisos.add(
            '${c.tipo.etiqueta}, opción ${ai + 1}: ${t.kcal.round()} kcal '
            'reales frente a ${c.kcalObjetivo} kcal objetivo '
            '(${desv.toStringAsFixed(0)} %).',
          );
        }
      }
      // La fibra va dentro de los carbohidratos pero aporta ~2
      // kcal/g, no 4: sin el ajuste, un desayuno con salvado y
      // fruta se rechazaba por incoherente (ARQ-37).
      final macrosKcal = t.p * 4 + t.g * 9 + t.h * 4 - t.fibra * 2;
      if (t.kcal > 0 && (macrosKcal - t.kcal).abs() / t.kcal > 0.12) {
        errores.add('${c.tipo.etiqueta}: macros e energía no son coherentes.');
      }
    }
    totalesPorComida.add(totalesComida);
  }
  // Día completo por opción (la misma k en todas las comidas), que es
  // como se come el plan rotando: macros, kcal, sodio, azúcar,
  // saturada y proteína en gramos.
  if (totalesPorComida.isNotEmpty &&
      totalesPorComida.every((l) => l.isNotEmpty)) {
    final opciones =
        totalesPorComida.map((l) => l.length).reduce((a, b) => a < b ? a : b);
    for (var k = 0; k < opciones; k++) {
      final dia = _Totales();
      for (final l in totalesPorComida) {
        dia.sumar(l[k]);
      }
      if (dia.kcal > 0) {
        final pctP = dia.p * 4 / dia.kcal * 100;
        final pctG = dia.g * 9 / dia.kcal * 100;
        final pctH = dia.h * 4 / dia.kcal * 100;
        if ((pctP - plan.pctProteina).abs() > 5 ||
            (pctG - plan.pctGrasa).abs() > 5 ||
            (pctH - plan.pctCarbohidratos).abs() > 5) {
          avisos.add(
            'Opción ${k + 1}: macros reales del día '
            'P ${pctP.toStringAsFixed(0)} % · G ${pctG.toStringAsFixed(0)} % · '
            'HC ${pctH.toStringAsFixed(0)} % frente al reparto '
            '${plan.pctProteina}/${plan.pctGrasa}/${plan.pctCarbohidratos} '
            '(desviación > 5 puntos).',
          );
        }
        final desvDia =
            (dia.kcal - plan.kcalObjetivo) / plan.kcalObjetivo * 100;
        if (desvDia.abs() > 10) {
          avisos.add(
            'Opción ${k + 1}: ${dia.kcal.round()} kcal reales del día '
            'frente a ${plan.kcalObjetivo} kcal objetivo '
            '(${desvDia.toStringAsFixed(0)} %).',
          );
        }
        // ARQ-14: azúcares y saturada solo si el dato existe para todo
        // el día (un null no se trata como cero). El dato de azúcares
        // es total (incluye fruta/lácteo), no solo libres: se dice.
        if (dia.azucaresConocidos) {
          final pctAzucares = dia.azucares * 4 / dia.kcal * 100;
          if (pctAzucares > 10) {
            avisos.add(
              'Opción ${k + 1}: azúcares totales estimados '
              '${dia.azucares.round()} g/día '
              '(${pctAzucares.toStringAsFixed(0)} % de la energía; la '
              'referencia OMS del 10 % es para azúcares libres).',
            );
          }
        }
        if (dia.saturadaConocida) {
          final pctSaturada = dia.saturada * 9 / dia.kcal * 100;
          if (pctSaturada > 10) {
            avisos.add(
              'Opción ${k + 1}: grasa saturada estimada '
              '${dia.saturada.toStringAsFixed(0)} g/día '
              '(${pctSaturada.toStringAsFixed(0)} % de la energía; '
              'OMS: < 10 %).',
            );
          }
        }
      }
      // ARQ-14: sodio diario. Con datos incompletos la suma es una cota
      // inferior: si ya supera el límite, la superación es segura; si
      // no, se avisa de que no es verificable del todo.
      if (dia.sodio > limiteSodioMg) {
        avisos.add(
          'Opción ${k + 1}: sodio estimado ${dia.sodio.round()} mg/día, '
          'por encima del límite de ${limiteSodioMg.round()} mg/día.',
        );
      } else if (!dia.sodioConocido) {
        avisos.add(
          'Opción ${k + 1}: sodio no verificable del todo '
          '(faltan datos de algún alimento).',
        );
      }
      // ARQ-06: proteína real en gramos frente al tope renal.
      if (limiteProteinaG != null && dia.p > limiteProteinaG) {
        avisos.add(
          'Opción ${k + 1}: proteína real ${dia.p.round()} g/día frente '
          'al tope de ${limiteProteinaG.toStringAsFixed(0)} g/día.',
        );
      }
    }
  }
  // La lista de la compra debe poder calcularse con el mismo plan.
  final compra = CalculadoraCompra(base).calcular(plan, 1, 7);
  if (plan.comidas.isNotEmpty && compra.isEmpty) {
    errores.add('La lista de la compra quedó vacía a partir del plan.');
  }
  return errores.isEmpty
      ? ResultadoValidacionPlan.ok(avisos: avisos)
      : ResultadoValidacionPlan.error(errores, avisos: avisos);
}

/// Firma de incompatibilidad: no se guarda un plan inválido ni se pisa el anterior.
Resultado<PlanMensual> aceptarPlanSiValido(
  Resultado<PlanMensual> generado,
  BaseAlimentos base, {
  Set<Alergeno> alergenosExcluidos = const {},
  Set<String> alimentosExcluidos = const {},
  double? limiteProteinaG,
  double limiteSodioMg = 2300,
}) {
  final plan = generado.valor;
  if (!generado.esValido || plan == null) return generado;
  final v = validarPlanAntesDeGuardar(
    plan,
    base,
    alergenosExcluidos: alergenosExcluidos,
    alimentosExcluidos: alimentosExcluidos,
    limiteProteinaG: limiteProteinaG,
    limiteSodioMg: limiteSodioMg,
  );
  if (!v.esValido) {
    return Resultado.error([
      for (final e in v.errores) ErrorValidacion('validacion', e),
    ]);
  }
  // RA-09: los avisos de la validación independiente (sodio,
  // proteína, macros fuera de rango) se guardan en el plan; antes
  // se descartaban si el plan era válido y la sustitución podía
  // superar un límite sin dejar aviso nuevo.
  final nuevos = v.avisos.where((a) => !plan.avisos.contains(a)).toList();
  if (nuevos.isEmpty) return generado;
  return Resultado.ok(plan.conMetadatos(avisos: [...plan.avisos, ...nuevos]));
}

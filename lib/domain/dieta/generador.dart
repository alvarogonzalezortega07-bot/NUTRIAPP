/// Generador autónomo de dietas (módulo 04, modo sin IA): reglas, base de
/// alimentos y optimización matemática. Determinista y verificable.
library;

import 'dart:math' as math;

import '../alimentos/alimento.dart';
import '../motor/calculadora.dart';
import '../motor/modelos.dart';
import '../perfil/perfil.dart';
import 'plan.dart';

class ParametrosDieta {
  const ParametrosDieta({
    required this.kcalDia,
    required this.reparto,
    required this.numeroComidas,
    this.alergenosExcluidos = const {},
    this.alimentosExcluidos = const {},
    this.alimentosPreferidos = const {},
    this.alternativas = 4,
    this.personalizacion = const [],
    this.nutrientesPrioritarios = const {},
    this.limiteProteinaG,
    this.limiteSodioMg = 2300,
  });

  /// Ajustes clínicos aplicados (se guardan en el plan).
  final List<String> personalizacion;

  final int kcalDia;
  final RepartoMacros reparto;
  final int numeroComidas;
  final Set<Alergeno> alergenosExcluidos;
  final Set<String> alimentosExcluidos;
  final Set<String> alimentosPreferidos;
  final int alternativas;

  /// Nutrientes a priorizar (ARQ-07): claves de `Alimento.micros`
  /// (`fibra_g`, `hierro_mg`, `vitamina_d_ug`, `vitamina_b12_ug`,
  /// `vitamina_c_mg`…) o el pseudo-nutriente `omega3` (pescado azul, sin
  /// dato EPA/DHA en la base). Los candidatos se ordenan por densidad del
  /// nutriente y la puntuación del intento premia su aporte real.
  final Set<String> nutrientesPrioritarios;

  /// Tope duro de proteína diaria en gramos (ARQ-06, renal: 0,8 g/kg de
  /// peso ajustado). Null = sin tope. Si el plan real lo supera, se avisa
  /// de forma explícita: nunca se anuncia como cumplido.
  final double? limiteProteinaG;

  /// Límite diario de sodio en mg (ARQ-14): 2.300 mg por defecto
  /// (referencia habitual); el ajuste clínico puede bajarlo a 2.000 mg
  /// (OMS/KDIGO). Penaliza en la puntuación y avisa si el día lo supera.
  final double limiteSodioMg;
}

/// Ajuste energético y reparto por objetivo. Valores por defecto revisables.
class PoliticaObjetivos {
  static double ajustePct(Objetivo? o) => switch (o) {
        Objetivo.bajarPeso => -15,
        Objetivo.tonificar => -10,
        Objetivo.recomposicion => 0,
        Objetivo.ganarMusculo => 10,
        Objetivo.subirPeso => 10,
        null => 0,
      };

  static RepartoMacros reparto(Objetivo? o) => switch (o) {
        Objetivo.bajarPeso ||
        Objetivo.tonificar ||
        Objetivo.recomposicion =>
          const RepartoMacros(
              pctProteina: 35, pctGrasa: 30, pctCarbohidratos: 35),
        Objetivo.ganarMusculo => const RepartoMacros(
            pctProteina: 30,
            pctGrasa: 25,
            pctCarbohidratos: 45,
          ),
        Objetivo.subirPeso || null => const RepartoMacros(
            pctProteina: 25,
            pctGrasa: 30,
            pctCarbohidratos: 45,
          ),
      };

  /// Pesos relativos de cada comida. Con 5 comidas se usa el ejemplo del
  /// documento maestro (400/250/550/250/450 sobre 1.900 kcal).
  static Map<TipoComida, double> distribucion(int numeroComidas) =>
      switch (numeroComidas) {
        3 => const {
            TipoComida.desayuno: 30,
            TipoComida.almuerzo: 40,
            TipoComida.cena: 30,
          },
        4 => const {
            TipoComida.desayuno: 25,
            TipoComida.almuerzo: 35,
            TipoComida.merienda: 15,
            TipoComida.cena: 25,
          },
        _ => const {
            TipoComida.desayuno: 400,
            TipoComida.mediaManana: 250,
            TipoComida.almuerzo: 550,
            TipoComida.merienda: 250,
            TipoComida.cena: 450,
          },
      };
}

/// Hueco de una plantilla de comida: rol culinario adecuado para ese
/// momento del día y límites en gramos (la ración propia del alimento, si
/// existe, prevalece).
class _Hueco {
  const _Hueco(this.rol, this.minG, this.maxG, {this.fijoG});
  final RolCulinario rol;
  final double minG;
  final double maxG;

  /// Si existe, la cantidad no se optimiza (p. ej. verduras).
  final double? fijoG;
}

const _plantillas = <TipoComida, List<_Hueco>>{
  TipoComida.desayuno: [
    // Lácteo, huevo, tofu, fiambre magro o queso, según exclusiones.
    _Hueco(RolCulinario.desayunoProteina, 100, 350),
    _Hueco(RolCulinario.desayunoCereal, 0, 120),
    _Hueco(RolCulinario.fruta, 80, 250),
  ],
  TipoComida.mediaManana: [
    _Hueco(RolCulinario.fruta, 80, 250),
    _Hueco(RolCulinario.frutoSeco, 10, 40),
    _Hueco(RolCulinario.lacteoTentempie, 0, 250),
  ],
  TipoComida.almuerzo: [
    _Hueco(RolCulinario.principalComida, 60, 300),
    _Hueco(RolCulinario.guarnicionComida, 40, 350),
    _Hueco(RolCulinario.verdura, 150, 150, fijoG: 150),
    _Hueco(RolCulinario.grasa, 0, 40),
  ],
  TipoComida.merienda: [
    _Hueco(RolCulinario.lacteoTentempie, 0, 350),
    _Hueco(RolCulinario.fruta, 80, 250),
    _Hueco(RolCulinario.frutoSeco, 0, 30),
  ],
  TipoComida.cena: [
    _Hueco(RolCulinario.principalCena, 60, 300),
    _Hueco(RolCulinario.guarnicionCena, 40, 350),
    _Hueco(RolCulinario.verdura, 150, 150, fijoG: 150),
    _Hueco(RolCulinario.grasa, 0, 40),
  ],
};

/// Calorías de referencia de cada comida (ejemplo de 1.900 kcal). Con más
/// calorías, las porciones máximas crecen en proporción.
const _kcalReferencia = <TipoComida, double>{
  TipoComida.desayuno: 400,
  TipoComida.mediaManana: 250,
  TipoComida.almuerzo: 550,
  TipoComida.merienda: 250,
  TipoComida.cena: 450,
};

class GeneradorDietas {
  const GeneradorDietas(this.base);

  final BaseAlimentos base;

  static const toleranciaKcalComidaPct = 10.0;

  /// Roles culinarios admitidos en cada momento del día.
  static Set<RolCulinario> rolesDe(TipoComida t) => {
        for (final h in _plantillas[t]!) h.rol,
      };

  /// Intentos de combinación por alternativa; se conserva la de menor
  /// puntuación conjunta kcal + macros + sodio (ARQ-03/ARQ-14). Solo se
  /// para antes si un intento ya es excelente en los tres frentes: parar
  /// solo por kcal ≤ 5 % dejaba los macros reales fuera del reparto.
  static const intentosPorAlternativa = 24;

  /// Suelo energético absoluto por sexo (ARQ-02), además de la TMB.
  static const sueloKcalMujer = 1200.0;
  static const sueloKcalHombre = 1500.0;

  /// Calcula los parámetros a partir del perfil con el motor autónomo.
  Resultado<ParametrosDieta> parametrosDesdePerfil(PerfilNutricional p) {
    const calc = CalculadoraNutricional();
    final datos = p.datosCorporales;
    if (datos == null) {
      return const Resultado.error([
        ErrorValidacion(
          'perfil',
          'Faltan datos esenciales: edad, sexo, altura y peso.',
        ),
      ]);
    }
    final tmb = calc.calcularTmb(datos);
    final valorTmb = tmb.valor;
    if (!tmb.esValido || valorTmb == null) return Resultado.error(tmb.errores);
    // ARQ-16: actividad y sesiones reconciliadas; turnos y ayuno se
    // declaran (no alteran las kcal: el ayuno cambia la ventana, no
    // el objetivo; los turnos cambian el horario, no el gasto).
    final (factorActividad, avisoActividad) = calc.factorActividadReconciliado(
      p.actividad,
      p.sesionesSemana,
    );
    final gasto = valorTmb.kcal * factorActividad;
    // ARQ-02: guardarraíl IMC/objetivo. Sin confirmación profesional en
    // la interfaz, un ajuste contraindicado por el IMC se neutraliza
    // (no se aplica en silencio ni se bloquea la dieta) y queda avisado
    // en la personalización del plan.
    final imc = calc.imc(datos.pesoKg, datos.alturaCm);
    var ajuste = PoliticaObjetivos.ajustePct(p.objetivo);
    final avisos = <String>[
      if (avisoActividad != null) avisoActividad,
      if (p.turnosRotatorios)
        'Turnos rotatorios: el plan no cambia las kcal por los '
            'turnos; adapta los horarios de las comidas a tu turno '
            'y coméntalo con un profesional si duermes de día.',
      if (p.interesAyuno && !p.embarazo && !p.lactancia && datos.edad >= 18)
        'Ayuno intermitente: el objetivo calórico no cambia; '
            'concentra las comidas del plan en tu ventana. No es '
            'recomendable sin supervisión si tomas medicación o '
            'tienes diabetes.',
      if (p.interesAyuno && p.numeroComidas >= 5)
        'Ayuno con ${p.numeroComidas} comidas: valora reducir el '
            'número de comidas en PERFIL para que la ventana sea '
            'realista.',
    ];
    // RA-10: cribado embarazo/lactancia y menores. Sin supervisión
    // profesional no se aplica déficit ni ayuno en embarazo o
    // lactancia, ni déficit/ayuno a menores (las categorías de IMC
    // y las fórmulas son de adulto). Se neutraliza y se avisa, no
    // se bloquea la dieta ni se aplica en silencio.
    final menor = datos.edad < 18;
    if (p.embarazo || p.lactancia) {
      final situacion = p.embarazo ? 'embarazo' : 'lactancia';
      avisos.add(
        'Guardarraíl $situacion (RA-10): no se aplica déficit '
        'calórico ni ayuno durante el $situacion; se calcula con el '
        'gasto total sin reducción. La dieta debe supervisarla un '
        'profesional sanitario.',
      );
      // RA3-ARQ-06: tampoco superávit de objetivo (ganar músculo /
      // subir peso +10 %): el guardarraíl neutraliza el ajuste
      // entero, no solo el déficit.
      if (ajuste != 0) {
        avisos.add(
          'Guardarraíl $situacion (RA3-ARQ-06): el ajuste del '
          'objetivo «${p.objetivo?.etiqueta}» '
          '(${ajuste > 0 ? '+' : ''}${ajuste.toStringAsFixed(0)} %) '
          'no se aplica durante el $situacion sin supervisión '
          'profesional; se calcula con el gasto total.',
        );
        ajuste = 0;
      }
    }
    if (menor) {
      avisos.add(
        'Guardarraíl menor de edad (RA-10): ${datos.edad} años. '
        'Esta app está diseñada para adultos (IMC y fórmulas de '
        'adulto); no se aplica déficit calórico ni ayuno y la dieta '
        'debe supervisarla un profesional sanitario/pediátrico.',
      );
      if (ajuste < 0) ajuste = 0;
    }
    if (p.interesAyuno && (p.embarazo || p.lactancia || menor)) {
      avisos.add(
        'Ayuno no aplicado (RA-10): no es recomendable en embarazo, '
        'lactancia ni en menores sin supervisión profesional.',
      );
    }
    final imcTxt = imc.toStringAsFixed(1).replaceAll('.', ',');
    if (ajuste < 0 && imc < 18.5) {
      avisos.add(
        'Guardarraíl IMC $imcTxt (< 18,5, bajo peso): no se aplica el '
        'déficit del objetivo «${p.objetivo?.etiqueta}»; se calcula con '
        'el gasto total sin reducción. Coméntalo con un profesional.',
      );
      ajuste = 0;
    } else if (ajuste > 0 && imc >= 30) {
      avisos.add(
        'Guardarraíl IMC $imcTxt (≥ 30, obesidad): no se aplica el '
        'superávit del objetivo «${p.objetivo?.etiqueta}»; se calcula '
        'con el gasto total sin aumento. Coméntalo con un profesional.',
      );
      ajuste = 0;
    }
    final objetivo = calc.objetivoCalorico(gasto, ajuste);
    // Seguridad: nunca por debajo del metabolismo basal ni del suelo
    // absoluto por sexo (1.200 mujer / 1.500 hombre).
    final sueloAbsoluto =
        datos.sexo == Sexo.mujer ? sueloKcalMujer : sueloKcalHombre;
    final suelo = math.max(valorTmb.kcal, sueloAbsoluto);
    final kcal = math.max(objetivo.valor!, suelo);
    if (kcal > objetivo.valor!) {
      avisos.add(
        'Suelo de seguridad aplicado: ${kcal.round()} kcal/día '
        '(máximo entre la TMB, ${valorTmb.kcal.round()} kcal, y el '
        'mínimo absoluto de ${sueloAbsoluto.round()} kcal).',
      );
    }
    // El redondeo a decenas nunca puede bajar del suelo.
    var kcalDia = (kcal / 10).round() * 10;
    if (kcalDia < suelo) kcalDia = (suelo / 10).ceil() * 10;
    // RA-52: techo declarado con aviso, no rechazo sin explicación al
    // generar (perfiles muy grandes/activos superaban 5.000 kcal).
    if (kcalDia > 5000) {
      avisos.add(
        'Objetivo calculado de $kcalDia kcal/día limitado a 5.000 '
        'kcal/día, el máximo que genera la app. Si tu gasto real es '
        'mayor, coméntalo con un profesional.',
      );
      kcalDia = 5000;
    }
    return Resultado.ok(
      ParametrosDieta(
        kcalDia: kcalDia,
        reparto: PoliticaObjetivos.reparto(p.objetivo),
        numeroComidas: p.numeroComidas,
        alergenosExcluidos: p.alergenosExcluidos,
        personalizacion: avisos,
      ),
    );
  }

  Resultado<PlanMensual> generar(
    ParametrosDieta par, {
    required int anio,
    required int mes,
    required int version,
    required DateTime ahora,
  }) {
    if (par.kcalDia < 1000 || par.kcalDia > 5000) {
      return const Resultado.error([
        ErrorValidacion(
          'kcal',
          'Objetivo calórico fuera del rango seguro (1.000–5.000 kcal).',
        ),
      ]);
    }
    // ARQ-12: fuera de 3–5 no se convierte en 5 en silencio.
    if (par.numeroComidas < 3 || par.numeroComidas > 5) {
      return Resultado.error([
        ErrorValidacion(
          'comidas',
          'El número de comidas debe estar entre 3 y 5 '
              '(ahora ${par.numeroComidas}). Revísalo en PERFIL.',
        ),
      ]);
    }
    if (par.reparto.suma != 100) {
      return const Resultado.error([
        ErrorValidacion('reparto', 'Los porcentajes deben sumar 100.'),
      ]);
    }
    // RA3-ARQ-11: parámetros que antes no se validaban y producían
    // planes absurdos o coste sin tope (alternativas 0/10000, reparto
    // 150/-25/-25 sumando 100, límites NaN/negativos, fecha inválida).
    final erroresParametros = <ErrorValidacion>[
      if (par.reparto.pctProteina < 0 ||
          par.reparto.pctProteina > 100 ||
          par.reparto.pctGrasa < 0 ||
          par.reparto.pctGrasa > 100 ||
          par.reparto.pctCarbohidratos < 0 ||
          par.reparto.pctCarbohidratos > 100)
        const ErrorValidacion(
          'reparto',
          'Cada porcentaje de macros debe estar entre 0 y 100.',
        ),
      if (par.alternativas < 1 || par.alternativas > 8)
        ErrorValidacion(
          'alternativas',
          'El número de alternativas debe estar entre 1 y 8 '
              '(ahora ${par.alternativas}).',
        ),
      if (par.limiteProteinaG != null &&
          (!par.limiteProteinaG!.isFinite || par.limiteProteinaG! <= 0))
        const ErrorValidacion(
          'limite_proteina',
          'El límite de proteína debe ser finito y positivo.',
        ),
      if (!par.limiteSodioMg.isFinite || par.limiteSodioMg <= 0)
        const ErrorValidacion(
          'limite_sodio',
          'El límite de sodio debe ser finito y positivo.',
        ),
      if (mes < 1 || mes > 12 || anio < 2000 || anio > 2100 || version < 1)
        const ErrorValidacion(
          'plan',
          'Año, mes o versión del plan no válidos.',
        ),
    ];
    if (erroresParametros.isNotEmpty) {
      return Resultado.error(erroresParametros);
    }
    final distribucion = PoliticaObjetivos.distribucion(par.numeroComidas);
    final pesos = distribucion.values.toList();
    final kcalComidas = const CalculadoraNutricional()
        .repartoComidas(par.kcalDia, pesos)
        .valor!;
    final avisos = <String>[];
    final comidas = <ComidaPlan>[];
    // Regla culinaria: dentro de la misma opción (k) del día no se repite
    // ningún alimento entre comidas (salvo la grasa culinaria), si hay
    // alternativas disponibles.
    final usadosDia = [for (var k = 0; k < par.alternativas; k++) <String>{}];
    final semilla = (anio * 12 + mes) * 7 + version * 5;
    var i = 0;
    for (final tipo in distribucion.keys) {
      final kcalComida = kcalComidas[i++];
      final alternativas = <Alternativa>[];
      // Candidatos por hueco una sola vez por comida (no por alternativa).
      final ciclos = [
        for (final h in _plantillas[tipo]!) _candidatos(h.rol, par),
      ];
      for (var k = 0; k < par.alternativas; k++) {
        final alt = _alternativa(
          tipo,
          kcalComida,
          par,
          k,
          semilla,
          usadosDia[k],
          ciclos,
        );
        if (alt == null) {
          avisos.add(
            '${tipo.etiqueta}: no hay alimentos compatibles con las '
            'exclusiones para la alternativa ${k + 1}.',
          );
          continue;
        }
        final desv = (alt.totales.kcal - kcalComida) / kcalComida * 100;
        if (desv.abs() > toleranciaKcalComidaPct) {
          avisos.add(
            '${tipo.etiqueta}, alternativa ${k + 1}: desviación de '
            '${desv.toStringAsFixed(0)} % respecto al objetivo.',
          );
        }
        alternativas.add(alt);
      }
      if (alternativas.isEmpty) {
        return Resultado.error([
          ErrorValidacion(
            'exclusiones',
            'No existe una solución viable para ${tipo.etiqueta}: revisa las exclusiones.',
          ),
        ]);
      }
      comidas.add(
        ComidaPlan(
          tipo: tipo,
          kcalObjetivo: kcalComida,
          alternativas: alternativas,
        ),
      );
    }
    // ARQ-15: con exclusiones fuertes el fallback puede repetir la
    // misma alternativa entera o el mismo alimento principal en
    // todas las opciones. No se disimula: variedad reducida avisada.
    for (final c in comidas) {
      final firmas = <String>{};
      var duplicada = false;
      for (final alt in c.alternativas) {
        final firma = [
          for (final r in alt.raciones) '${r.alimentoId}:${r.gramos}',
        ].join('|');
        if (!firmas.add(firma)) duplicada = true;
      }
      final principales = {
        for (final alt in c.alternativas)
          if (alt.raciones.isNotEmpty) alt.raciones.first.alimentoId,
      };
      if (duplicada || (c.alternativas.length > 1 && principales.length == 1)) {
        avisos.add(
          '${c.tipo.etiqueta}: variedad reducida por las exclusiones '
          '(${c.alternativas.length} opciones con '
          '${principales.length} alimento(s) principal(es) distinto(s)'
          '${duplicada ? ' y opciones repetidas' : ''}). Revisa las '
          'exclusiones si quieres más variedad.',
        );
      }
    }
    // ARQ-03/06/14: comprobación del día completo por opción (la misma
    // k en todas las comidas): macros reales frente al reparto (±5
    // puntos), kcal del día, sodio y tope de proteína. Lo que no se
    // alcanza se avisa con la cifra real; no se anuncia como cumplido.
    final personalizacion = [...par.personalizacion];
    final opcionesDia = comidas.fold<int>(
      par.alternativas,
      (m, c) => math.min(m, c.alternativas.length),
    );
    var proteinaMinDia = double.infinity;
    var proteinaMaxDia = 0.0;
    for (var k = 0; k < opcionesDia; k++) {
      var kcal = 0.0, p = 0.0, g = 0.0, h = 0.0, sodio = 0.0;
      var sodioConocido = true;
      for (final c in comidas) {
        final t = c.alternativas[k].totales;
        kcal += t.kcal;
        p += t.proteinaG;
        g += t.grasaG;
        h += t.carbohidratosG;
        for (final r in c.alternativas[k].raciones) {
          final s = base.porId(r.alimentoId)?.micros['sodio_mg'];
          if (s == null) {
            sodioConocido = false;
          } else {
            sodio += s * r.gramos / 100;
          }
        }
      }
      proteinaMinDia = math.min(proteinaMinDia, p);
      proteinaMaxDia = math.max(proteinaMaxDia, p);
      if (kcal > 0) {
        final pctP = p * 4 / kcal * 100;
        final pctG = g * 9 / kcal * 100;
        final pctH = h * 4 / kcal * 100;
        if ((pctP - par.reparto.pctProteina).abs() > 5 ||
            (pctG - par.reparto.pctGrasa).abs() > 5 ||
            (pctH - par.reparto.pctCarbohidratos).abs() > 5) {
          avisos.add(
            'Opción ${k + 1}: macros reales del día '
            'P ${pctP.toStringAsFixed(0)} % · G ${pctG.toStringAsFixed(0)} % · '
            'HC ${pctH.toStringAsFixed(0)} % frente al reparto '
            '${par.reparto.pctProteina}/${par.reparto.pctGrasa}/'
            '${par.reparto.pctCarbohidratos} (desviación > 5 puntos).',
          );
        }
        final desvDia = (kcal - par.kcalDia) / par.kcalDia * 100;
        if (desvDia.abs() > toleranciaKcalComidaPct) {
          avisos.add(
            'Opción ${k + 1}: ${kcal.round()} kcal reales frente a '
            '${par.kcalDia} kcal objetivo '
            '(${desvDia.toStringAsFixed(0)} %); las raciones no se '
            'escalan por encima de su máximo para forzar la cifra.',
          );
        }
      }
      if (sodio > par.limiteSodioMg) {
        avisos.add(
          'Opción ${k + 1}: sodio estimado ${sodio.round()} mg/día, '
          'por encima del límite de ${par.limiteSodioMg.round()} mg/día.',
        );
      } else if (!sodioConocido) {
        avisos.add(
          'Opción ${k + 1}: sodio no verificable del todo '
          '(faltan datos de algún alimento).',
        );
      }
    }
    final limiteP = par.limiteProteinaG;
    if (limiteP != null && opcionesDia > 0 && proteinaMaxDia > limiteP) {
      final rango = proteinaMinDia == proteinaMaxDia
          ? '${proteinaMaxDia.round()} g/día'
          : 'entre ${proteinaMinDia.round()} y ${proteinaMaxDia.round()} g/día';
      avisos.add(
        'Proteína real $rango frente al límite de '
        '${limiteP.toStringAsFixed(0)} g/día: no alcanzable con estas '
        'kcal y raciones mínimas sin bajar la energía.',
      );
      personalizacion.add(
        'Límite de proteína no alcanzable en este plan: proteína real '
        '$rango frente al tope de ${limiteP.toStringAsFixed(0)} g/día. '
        'Requiere ajuste profesional de kcal u objetivo; no se da por '
        'cumplido.',
      );
    }
    // Verificación independiente: ningún alimento del plan puede contener un
    // alérgeno excluido. Si ocurriera, el plan no se entrega.
    for (final c in comidas) {
      for (final alt in c.alternativas) {
        for (final r in alt.raciones) {
          final a = base.porId(r.alimentoId);
          if (a == null ||
              a.alergenos.intersection(par.alergenosExcluidos).isNotEmpty) {
            return Resultado.error([
              ErrorValidacion(
                'seguridad',
                'Validación de alérgenos fallida en ${r.nombre}: plan bloqueado.',
              ),
            ]);
          }
        }
      }
    }
    return Resultado.ok(
      PlanMensual(
        anio: anio,
        mes: mes,
        version: version,
        creado: ahora,
        kcalObjetivo: par.kcalDia,
        pctProteina: par.reparto.pctProteina,
        pctGrasa: par.reparto.pctGrasa,
        pctCarbohidratos: par.reparto.pctCarbohidratos,
        comidas: comidas,
        avisos: avisos,
        fuenteDatos: base.fuente,
        modo: personalizacion.isEmpty ? 'autonomo' : 'inteligente',
        alergenosExcluidos: par.alergenosExcluidos,
        personalizacion: personalizacion,
      ),
    );
  }

  bool _permitido(Alimento a, ParametrosDieta par) =>
      !par.alimentosExcluidos.contains(a.id) &&
      a.alergenos.intersection(par.alergenosExcluidos).isEmpty;

  /// Referencia diaria orientativa para normalizar la densidad de los
  /// nutrientes prioritarios (ARQ-07). `omega3` es un proxy: 1 = pescado
  /// azul (la base no trae EPA/DHA).
  static const _referenciaDiaria = <String, double>{
    'fibra_g': 25,
    'hierro_mg': 14,
    'vitamina_d_ug': 15,
    'vitamina_b12_ug': 2.4,
    'vitamina_c_mg': 80,
    'calcio_mg': 1000,
    'potasio_mg': 3500,
    'magnesio_mg': 375,
    'omega3': 1,
  };

  static const _pescadoAzul = [
    'sardina', 'caballa', 'salmon', 'atun', 'bonito', //
    'arenque', 'trucha', 'jurel', 'boqueron', 'anchoa',
  ];

  /// Valor del nutriente por 100 g; null/0 si no hay dato (un nutriente
  /// desconocido nunca se prioriza como si estuviera presente).
  double _valorNutriente(Alimento a, String clave) {
    if (clave == 'omega3') {
      return _pescadoAzul.any((x) => a.id.contains(x)) ? 1 : 0;
    }
    return a.micros[clave] ?? 0;
  }

  /// Densidad prioritaria: fracción de la referencia diaria que aporta
  /// el alimento por cada 100 kcal, sumada sobre los nutrientes pedidos.
  double _densidadPrioritaria(Alimento a, ParametrosDieta par) {
    if (par.nutrientesPrioritarios.isEmpty) return 0;
    var suma = 0.0;
    for (final clave in par.nutrientesPrioritarios) {
      final ref = _referenciaDiaria[clave];
      if (ref == null || ref <= 0) continue;
      suma += _valorNutriente(a, clave) / ref;
    }
    return suma / math.max(a.por100g.kcal, 1) * 100;
  }

  /// Aporte prioritario real de una combinación, en fracciones de la
  /// referencia diaria (para premiarlo en la puntuación del intento).
  double _aportePrioritario(
    List<Alimento> elegidos,
    List<double> gramos,
    ParametrosDieta par,
  ) {
    if (par.nutrientesPrioritarios.isEmpty) return 0;
    var suma = 0.0;
    for (var j = 0; j < elegidos.length; j++) {
      for (final clave in par.nutrientesPrioritarios) {
        final ref = _referenciaDiaria[clave];
        if (ref == null || ref <= 0) continue;
        suma += _valorNutriente(elegidos[j], clave) * gramos[j] / 100 / ref;
      }
    }
    return suma;
  }

  /// Candidatos de un rol, ponderados por frecuencia: los habituales
  /// aparecen 3 veces en el ciclo de rotación; los ocasionales, 1.
  /// Orden: preferidos, después densidad de nutrientes prioritarios
  /// (ARQ-07) y por último id (determinista).
  List<Alimento> _candidatos(RolCulinario rol, ParametrosDieta par) {
    final lista = [
      for (final a in base.alimentos)
        if (a.roles.contains(rol) && _permitido(a, par)) a,
    ];
    // Densidades una sola vez, no en cada comparación del sort.
    final densidades = par.nutrientesPrioritarios.isEmpty
        ? const <String, double>{}
        : {for (final a in lista) a.id: _densidadPrioritaria(a, par)};
    lista.sort((x, y) {
      final xp = par.alimentosPreferidos.contains(x.id);
      final yp = par.alimentosPreferidos.contains(y.id);
      if (xp != yp) return xp ? -1 : 1;
      final dx = densidades[x.id] ?? 0;
      final dy = densidades[y.id] ?? 0;
      if (dx != dy) return dy.compareTo(dx);
      return x.id.compareTo(y.id);
    });
    return [
      for (var ronda = 1; ronda <= 3; ronda++)
        for (final a in lista)
          if (a.frecuencia >= ronda) a,
    ];
  }

  Alternativa? _alternativa(
    TipoComida tipo,
    int kcalComida,
    ParametrosDieta par,
    int k,
    int semilla,
    Set<String> usadosDia,
    List<List<Alimento>> ciclos,
  ) {
    final huecos = _plantillas[tipo]!;
    final escala = math.max(1.0, kcalComida / _kcalReferencia[tipo]!);
    final repartoComida = _repartoComida(tipo, par);
    final objetivo = [
      kcalComida * repartoComida.$1 / 100 / 4,
      kcalComida * repartoComida.$3 / 100 / 4,
      kcalComida * repartoComida.$2 / 100 / 9,
    ];
    (double, List<Alimento>, List<double>)? mejor;
    for (var intento = 0; intento < intentosPorAlternativa; intento++) {
      final elegidos = <Alimento>[];
      final limites = <(double, double)>[];
      final minimosReales = <double>[];
      final usados = <String>{};
      var viable = true;
      for (var h = 0; h < huecos.length; h++) {
        final hueco = huecos[h];
        final ciclo = [
          for (final a in ciclos[h])
            if (!usados.contains(a.id)) a,
        ];
        if (ciclo.isEmpty) {
          if (hueco.minG == 0 || hueco.fijoG != null) continue; // opcional
          viable = false;
          break;
        }
        // Rotación determinista: mes y versión, comida, hueco, opción
        // (repartida a lo largo del ciclo) e intento.
        final n = ciclo.length;
        final paso = math.max(1, n ~/ par.alternativas);
        final inicio = (semilla + tipo.index * 3 + h + k * paso + intento) % n;
        Alimento? a;
        for (var o = 0; o < n; o++) {
          final c = ciclo[(inicio + o) % n];
          // La grasa (aceite de oliva, aceitunas) sí puede repetirse.
          if (hueco.rol == RolCulinario.grasa || !usadosDia.contains(c.id)) {
            a = c;
            break;
          }
        }
        a ??= ciclo[inicio];
        usados.add(a.id);
        elegidos.add(a);
        if (hueco.fijoG != null) {
          // ARQ-36: la verdura ya no es 150 g a cualquier kcal: escala
          // con la comida entre ×0,7 y ×1,5 (105–225 g). Ni siquiera
          // el hueco fijo supera la ración máxima (ARQ-04).
          final escalaVerdura = (kcalComida / _kcalReferencia[tipo]!).clamp(
            0.7,
            1.5,
          );
          final fijoBase = hueco.fijoG! * escalaVerdura;
          final fijo = math.min(fijoBase, a.racionMaxG ?? fijoBase);
          limites.add((fijo, fijo));
          minimosReales.add(fijo);
          continue;
        }
        final min = hueco.minG == 0 ? 0.0 : (a.racionMinG ?? hueco.minG);
        // ARQ-04: techo de ración. Nunca se supera la ración máxima del
        // alimento ni 1,5× el máximo del hueco (el menor de ambos); la
        // escala por kcal solo crece hasta ese 1,5×. A kcal extremas se
        // acepta desviar las kcal (con aviso) antes que servir raciones
        // absurdas (yogur 1.310 g, aceite 56 g en la réplica).
        final techo = math.min(
          a.racionMaxG ?? double.infinity,
          hueco.maxG * math.min(escala, 1.5),
        );
        limites.add((math.min(min, techo), techo));
        // ARQ-13: mínimo real de la ración aunque el hueco sea
        // opcional (minG 0): si se sirve, se sirve al menos esto.
        minimosReales.add(a.racionMinG ?? hueco.minG);
      }
      if (!viable) break;
      if (elegidos.isEmpty) continue;
      final gramos = _optimizar(elegidos, limites, objetivo, minimosReales);
      final puntuacion = _puntuarIntento(
        elegidos,
        gramos,
        kcalComida,
        par,
        repartoComida,
      );
      if (mejor == null || puntuacion.$1 < mejor.$1) {
        mejor = (puntuacion.$1, elegidos, gramos);
      }
      // Parada temprana solo si el intento ya es excelente en kcal,
      // macros y sodio a la vez (antes bastaba kcal ≤ 5 %: ARQ-03).
      if (puntuacion.$2) break;
    }
    if (mejor == null) return null;
    final (_, elegidos, gramos) = mejor;
    usadosDia.addAll(elegidos.map((a) => a.id));
    return Alternativa(
      raciones: [
        for (var j = 0; j < elegidos.length; j++)
          if (gramos[j] > 0)
            Racion(
              alimentoId: elegidos[j].id,
              nombre: elegidos[j].nombre,
              gramos: gramos[j],
              nutrientes: elegidos[j].paraGramos(gramos[j]),
            ),
      ],
    );
  }

  /// Reparto objetivo de una comida (% proteína, % grasa, % HC).
  ///
  /// Un tentempié de fruta/frutos secos no puede dar el 35 % de proteína
  /// del reparto diario y una comida principal sí puede pasarlo: pedir
  /// lo mismo a cada comida dejaba el día sistemáticamente bajo en
  /// proteína y alto en HC (ARQ-03). Se pide menos proteína en los
  /// tentempiés (×0,6) y más en almuerzo/cena (×1,2), normalizado por
  /// los pesos de las comidas para que la media ponderada del día siga
  /// siendo exactamente el reparto. Con tope renal de proteína no se
  /// aplica: ahí manda el tope en gramos en todas las comidas.
  (double, double, double) _repartoComida(
    TipoComida tipo,
    ParametrosDieta par,
  ) {
    final r = par.reparto;
    if (par.limiteProteinaG != null) {
      return (
        r.pctProteina.toDouble(),
        r.pctGrasa.toDouble(),
        r.pctCarbohidratos.toDouble(),
      );
    }
    const mult = <TipoComida, double>{
      TipoComida.desayuno: 1.0,
      TipoComida.mediaManana: 0.6,
      TipoComida.almuerzo: 1.2,
      TipoComida.merienda: 0.6,
      TipoComida.cena: 1.2,
    };
    final distribucion = PoliticaObjetivos.distribucion(par.numeroComidas);
    var sumaPesos = 0.0, sumaMult = 0.0;
    for (final e in distribucion.entries) {
      sumaPesos += e.value;
      sumaMult += e.value * (mult[e.key] ?? 1.0);
    }
    final factor = sumaPesos == 0 ? 1.0 : sumaMult / sumaPesos;
    final pctP = math.min(70.0, r.pctProteina * (mult[tipo] ?? 1.0) / factor);
    final resto = 100 - pctP;
    final denominador = r.pctGrasa + r.pctCarbohidratos;
    final pctG =
        denominador == 0 ? resto / 2 : r.pctGrasa * resto / denominador;
    return (pctP, pctG, resto - pctG);
  }

  /// Puntuación conjunta de un intento (menor = mejor) y si ya es
  /// excelente como para no seguir probando combinaciones.
  ///
  /// `desvKcal% + 0,5·Σ|%macro real − %reparto| + penalización de sodio
  /// + penalización de proteína sobre el tope − bonus de nutrientes
  /// prioritarios`. El sodio se mide contra el presupuesto de la comida
  /// (límite diario prorrateado por kcal): cada 100 % de exceso suma 8
  /// puntos, comparable a desviarse 8 % en kcal (ARQ-14). Calibrado con
  /// la base real: a 1.900 kcal 35/30/35 el día queda dentro de ±5
  /// puntos por macro y bajo 2.300 mg de sodio (réplica ARQ-03/14).
  (double, bool) _puntuarIntento(
    List<Alimento> elegidos,
    List<double> gramos,
    int kcalComida,
    ParametrosDieta par,
    (double, double, double) repartoComida,
  ) {
    var kcal = 0.0, p = 0.0, g = 0.0, h = 0.0, sodio = 0.0;
    var sodioConocido = true;
    for (var j = 0; j < elegidos.length; j++) {
      final n = elegidos[j].paraGramos(gramos[j]);
      kcal += n.kcal;
      p += n.proteinaG;
      g += n.grasaG;
      h += n.carbohidratosG;
      final s = elegidos[j].micros['sodio_mg'];
      if (s == null) {
        if (gramos[j] > 0) sodioConocido = false;
      } else {
        sodio += s * gramos[j] / 100;
      }
    }
    final desvKcal = (kcal - kcalComida).abs() / kcalComida * 100;
    // Error frente al reparto DE LA COMIDA (ver _repartoComida); el día
    // completo se comprueba frente al reparto diario en generar().
    final errMacros = kcal <= 0
        ? 300.0
        : (p * 4 / kcal * 100 - repartoComida.$1).abs() +
            (g * 9 / kcal * 100 - repartoComida.$2).abs() +
            (h * 4 / kcal * 100 - repartoComida.$3).abs();
    final presupuestoSodio = par.limiteSodioMg * kcalComida / par.kcalDia;
    final excesoSodioPct = presupuestoSodio <= 0
        ? 0.0
        : math.max(0.0, sodio - presupuestoSodio) / presupuestoSodio * 100;
    var puntuacion = desvKcal +
        // Desviación energética alta penaliza cuadráticamente: ninguna
        // comida debe quedar fuera de ±10 % si otra combinación lo evita.
        (desvKcal > 8 ? (desvKcal - 8) * (desvKcal - 8) : 0.0) +
        0.5 * errMacros +
        0.08 * excesoSodioPct +
        (presupuestoSodio > 0 ? 0.08 * sodio / presupuestoSodio : 0.0) +
        // Sodio desconocido no pasa gratis (ARQ-14).
        (sodioConocido ? 0.0 : 0.5);
    var proteinaDentro = true;
    final limiteP = par.limiteProteinaG;
    if (limiteP != null) {
      final presupuestoP = limiteP * kcalComida / par.kcalDia;
      final excesoP = math.max(0.0, p - presupuestoP);
      proteinaDentro = excesoP == 0;
      // Tope clínico: cada gramo de exceso en la comida penaliza fuerte.
      puntuacion += 3 * excesoP;
    }
    // Bonus acotado por el aporte real de nutrientes prioritarios
    // (ARQ-07): nunca compensa un mal ajuste de kcal/macros.
    puntuacion -= math.min(3.0, 2 * _aportePrioritario(elegidos, gramos, par));
    final excelente = desvKcal <= 3 &&
        errMacros <= 6 &&
        sodio <= presupuestoSodio &&
        sodioConocido &&
        proteinaDentro;
    return (puntuacion, excelente);
  }

  /// Mínimos cuadrados con límites (gradiente proyectado), errores medidos
  /// en kcal para equilibrar los tres macronutrientes, más un término que
  /// fija la energía total. Redondeo final a 5 g (aceite a 1 g).
  List<double> _optimizar(
    List<Alimento> alimentos,
    List<(double, double)> limites,
    List<double> objetivo,
    List<double> minimosReales,
  ) {
    final n = alimentos.length;
    // Filas: proteína, carbohidratos, grasa (en kcal por gramo).
    final a = [
      [for (final x in alimentos) x.por100g.proteinaG / 100 * 4],
      [for (final x in alimentos) x.por100g.carbohidratosG / 100 * 4],
      [for (final x in alimentos) x.por100g.grasaG / 100 * 9],
      [for (final x in alimentos) x.por100g.kcal / 100],
    ];
    final b = [
      objetivo[0] * 4,
      objetivo[1] * 4,
      objetivo[2] * 9,
      objetivo[0] * 4 + objetivo[1] * 4 + objetivo[2] * 9,
    ];
    const pesoFila = [1.0, 1.0, 1.0, 2.0];
    var x = [for (final l in limites) (l.$1 + l.$2) / 2];
    // Paso seguro: 1 / (2·traza(AᵀWA)).
    var traza = 0.0;
    for (var f = 0; f < 4; f++) {
      for (var j = 0; j < n; j++) {
        traza += pesoFila[f] * a[f][j] * a[f][j];
      }
    }
    final paso = traza == 0 ? 0.0 : 1 / (2 * traza);
    // Mismo gradiente proyectado y mismo orden de operaciones que la
    // versión con closures, sin asignar listas en cada iteración: con
    // la puntuación conjunta se prueban más intentos (ARQ-03) y el
    // coste por intento importa.
    var nuevo = List<double>.filled(n, 0);
    final residuo = List<double>.filled(4, 0);
    for (var it = 0; it < 4000; it++) {
      for (var f = 0; f < 4; f++) {
        var s = -b[f];
        for (var j = 0; j < n; j++) {
          s += a[f][j] * x[j];
        }
        residuo[f] = s;
      }
      for (var j = 0; j < n; j++) {
        var g = 0.0;
        for (var f = 0; f < 4; f++) {
          g += 2 * pesoFila[f] * a[f][j] * residuo[f];
        }
        final v = x[j] - paso * g;
        nuevo[j] = v.clamp(limites[j].$1, limites[j].$2).toDouble();
      }
      // RA3-ARQ-19: parada por convergencia; antes eran siempre
      // 4.000 iteraciones por intento aunque la solución ya no se
      // moviera (coste sostenido al generar/sustituir).
      var cambioMax = 0.0;
      for (var j = 0; j < n; j++) {
        final c = (nuevo[j] - x[j]).abs();
        if (c > cambioMax) cambioMax = c;
      }
      final tmp = x;
      x = nuevo;
      nuevo = tmp;
      if (cambioMax < 1e-9) break;
    }
    return [
      for (var j = 0; j < n; j++)
        _cerrarRacion(
          alimentos[j].id.startsWith('aceite_') ? 1 : 5,
          x[j],
          limites[j],
          minimosReales[j],
        ),
    ];
  }

  /// Cierre de una ración (ARQ-13): redondeo dentro de límites y
  /// mínimo real si la cantidad es > 0. Antes un hueco opcional con
  /// mínimo 0 servía almendras 5 g (mínimo 10) y el redondeo a
  /// múltiplos de 5 podía salir del intervalo. Si el mínimo real no
  /// cabe bajo el techo, un hueco opcional se omite (0) y uno
  /// obligatorio se queda en el techo (el máximo manda, ARQ-04).
  double _cerrarRacion(
    double unidad,
    double v,
    (double, double) l,
    double minimoReal,
  ) {
    var r = _redondear(unidad, v, l);
    if (r > 0 && r < minimoReal) {
      final ceil = (minimoReal / unidad).ceil() * unidad;
      if (ceil <= l.$2) {
        r = ceil;
      } else if (l.$2 >= minimoReal) {
        r = l.$2;
      } else {
        r = l.$1 == 0 ? 0 : l.$2;
      }
    }
    // Clamp final: nunca fuera de [0, techo] ni bajo el suelo del
    // hueco obligatorio.
    if (r > l.$2) r = l.$2;
    if (r > 0 && r < l.$1) r = math.min(l.$1, l.$2);
    return r;
  }

  /// Redondea a la unidad dentro de los límites. El techo manda
  /// (ARQ-04): si el mínimo redondeado saliera del intervalo, se queda
  /// bajo el techo aunque quede algo bajo el mínimo.
  double _redondear(double unidad, double v, (double, double) l) {
    var r = (v / unidad).round() * unidad;
    if (r > l.$2) r = (l.$2 / unidad).floor() * unidad;
    if (r < l.$1) {
      final ceil = (l.$1 / unidad).ceil() * unidad;
      if (ceil <= l.$2) r = ceil;
    }
    return r;
  }
}

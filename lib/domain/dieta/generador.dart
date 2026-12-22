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
  /// desviación energética (se acepta en cuanto queda dentro de ±5 %).
  static const intentosPorAlternativa = 8;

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
    final gasto = calc.gastoEnergeticoTotal(valorTmb.kcal, p.actividad);
    final objetivo = calc.objetivoCalorico(
      gasto,
      PoliticaObjetivos.ajustePct(p.objetivo),
    );
    // Seguridad: nunca por debajo del metabolismo basal.
    final kcal = math.max(objetivo.valor!, valorTmb.kcal);
    return Resultado.ok(
      ParametrosDieta(
        kcalDia: (kcal / 10).round() * 10,
        reparto: PoliticaObjetivos.reparto(p.objetivo),
        numeroComidas: p.numeroComidas,
        alergenosExcluidos: p.alergenosExcluidos,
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
    if (par.reparto.suma != 100) {
      return const Resultado.error([
        ErrorValidacion('reparto', 'Los porcentajes deben sumar 100.'),
      ]);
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
      for (var k = 0; k < par.alternativas; k++) {
        final alt = _alternativa(
          tipo,
          kcalComida,
          par,
          k,
          semilla,
          usadosDia[k],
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
        modo: par.personalizacion.isEmpty ? 'autonomo' : 'inteligente',
        alergenosExcluidos: par.alergenosExcluidos,
        personalizacion: par.personalizacion,
      ),
    );
  }

  bool _permitido(Alimento a, ParametrosDieta par) =>
      !par.alimentosExcluidos.contains(a.id) &&
      a.alergenos.intersection(par.alergenosExcluidos).isEmpty;

  /// Candidatos de un rol, ordenados por id y ponderados por frecuencia:
  /// los habituales aparecen 3 veces en el ciclo de rotación; los
  /// ocasionales, 1.
  List<Alimento> _candidatos(RolCulinario rol, ParametrosDieta par) {
    final base = [
      for (final a in this.base.alimentos)
        if (a.roles.contains(rol) && _permitido(a, par)) a,
    ]..sort((x, y) {
        final xp = par.alimentosPreferidos.contains(x.id);
        final yp = par.alimentosPreferidos.contains(y.id);
        if (xp != yp) return xp ? -1 : 1;
        return x.id.compareTo(y.id);
      });
    return [
      for (var ronda = 1; ronda <= 3; ronda++)
        for (final a in base)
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
  ) {
    final huecos = _plantillas[tipo]!;
    final escala = math.max(1.0, kcalComida / _kcalReferencia[tipo]!);
    final objetivo = _objetivoMacros(kcalComida, par.reparto);
    final ciclos = [for (final h in huecos) _candidatos(h.rol, par)];
    (double, List<Alimento>, List<double>)? mejor;
    for (var intento = 0; intento < intentosPorAlternativa; intento++) {
      final elegidos = <Alimento>[];
      final limites = <(double, double)>[];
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
          limites.add((hueco.fijoG!, hueco.fijoG!));
          continue;
        }
        final min = hueco.minG == 0 ? 0.0 : (a.racionMinG ?? hueco.minG);
        final max = math.min(hueco.maxG, a.racionMaxG ?? hueco.maxG) * escala;
        limites.add((min, math.max(min, max)));
      }
      if (!viable) break;
      if (elegidos.isEmpty) continue;
      final gramos = _optimizar(elegidos, limites, objetivo);
      var kcal = 0.0;
      for (var j = 0; j < elegidos.length; j++) {
        kcal += elegidos[j].por100g.kcal * gramos[j] / 100;
      }
      final desv = (kcal - kcalComida).abs() / kcalComida * 100;
      if (mejor == null || desv < mejor.$1) mejor = (desv, elegidos, gramos);
      if (desv <= 5) break;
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

  /// Gramos objetivo de proteína, carbohidratos y grasa de la comida.
  List<double> _objetivoMacros(int kcal, RepartoMacros r) => [
        kcal * r.pctProteina / 100 / 4,
        kcal * r.pctCarbohidratos / 100 / 4,
        kcal * r.pctGrasa / 100 / 9,
      ];

  /// Mínimos cuadrados con límites (gradiente proyectado), errores medidos
  /// en kcal para equilibrar los tres macronutrientes, más un término que
  /// fija la energía total. Redondeo final a 5 g (aceite a 1 g).
  List<double> _optimizar(
    List<Alimento> alimentos,
    List<(double, double)> limites,
    List<double> objetivo,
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
    for (var it = 0; it < 4000; it++) {
      final residuo = [
        for (var f = 0; f < 4; f++)
          (() {
            var s = -b[f];
            for (var j = 0; j < n; j++) {
              s += a[f][j] * x[j];
            }
            return s;
          })(),
      ];
      x = [
        for (var j = 0; j < n; j++)
          (() {
            var g = 0.0;
            for (var f = 0; f < 4; f++) {
              g += 2 * pesoFila[f] * a[f][j] * residuo[f];
            }
            final v = x[j] - paso * g;
            return v.clamp(limites[j].$1, limites[j].$2).toDouble();
          })(),
      ];
    }
    return [
      for (var j = 0; j < n; j++)
        _redondear(
          alimentos[j].id.startsWith('aceite_') ? 1 : 5,
          x[j],
          limites[j],
        ),
    ];
  }

  /// Redondea a la unidad dentro de los límites (sin salirse de ellos).
  double _redondear(double unidad, double v, (double, double) l) {
    var r = (v / unidad).round() * unidad;
    if (r > l.$2) r = (l.$2 / unidad).floor() * unidad;
    if (r < l.$1) r = (l.$1 / unidad).ceil() * unidad;
    return r;
  }
}

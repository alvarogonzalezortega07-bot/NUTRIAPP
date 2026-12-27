/// Guardas de regresión Fase 3 bloque A: ARQ-02/03/04/06/07/14.
/// Valores esperados calculados a mano; la base es la real del asset,
/// como en generador_test.dart.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/dieta/validacion_plan.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/presentation/widgets/vista_plan.dart';

void main() {
  late BaseAlimentos base;
  late GeneradorDietas gen;

  setUpAll(() {
    final j = jsonDecode(
      File('assets/alimentos/alimentos_usda.json').readAsStringSync(),
    ) as Map<String, Object?>;
    base = BaseAlimentos.deJson(j);
    gen = GeneradorDietas(base);
  });

  PlanMensual generar(ParametrosDieta p) => gen
      .generar(
        p,
        anio: 2026,
        mes: 11,
        version: 1,
        ahora: DateTime(2026, 11, 26),
      )
      .valor!;

  /// Totales reales del día k (misma opción en todas las comidas),
  /// recalculados desde la base: (kcal, P g, G g, HC g, sodio mg, fibra g).
  (double, double, double, double, double, double) dia(
    PlanMensual plan,
    int k,
  ) {
    var kcal = 0.0, p = 0.0, g = 0.0, h = 0.0, sodio = 0.0, fibra = 0.0;
    for (final c in plan.comidas) {
      for (final r in c.alternativas[k].raciones) {
        final a = base.porId(r.alimentoId)!;
        final n = a.paraGramos(r.gramos);
        kcal += n.kcal;
        p += n.proteinaG;
        g += n.grasaG;
        h += n.carbohidratosG;
        sodio += (a.micros['sodio_mg'] ?? 0) * r.gramos / 100;
        fibra += (a.micros['fibra_g'] ?? 0) * r.gramos / 100;
      }
    }
    return (kcal, p, g, h, sodio, fibra);
  }

  PerfilClinico clinico(Set<AjusteDietetico> ajustes) => PerfilClinico(
        documentos: const [],
        resultados: const [],
        diagnosticos: const [],
        medicaciones: const [],
        alergenos: const {},
        ajustes: {
          for (final a in ajustes) a: const ['prueba']
        },
        recomendaciones: const [],
        sinIdentificar: const [],
      );

  const par1900 = ParametrosDieta(
    kcalDia: 1900,
    numeroComidas: 5,
    reparto: RepartoMacros(
      pctProteina: 35,
      pctGrasa: 30,
      pctCarbohidratos: 35,
    ),
  );

  group('ARQ-02 guardarraíl IMC/objetivo y suelo absoluto', () {
    test('IMC 16 con bajarPeso: sin déficit y con aviso', () {
      // 46,24 kg / 1,70² = IMC 16,0. TMB mujer 35 años:
      // 462,4 + 1.062,5 − 175 − 161 = 1.188,9; GET moderado ×1,55 =
      // 1.842,8 → 1.840 kcal sin el −15 % (con déficit serían 1.570).
      final p = gen
          .parametrosDesdePerfil(
            const PerfilNutricional(
              edad: 35,
              sexo: Sexo.mujer,
              alturaCm: 170,
              pesoKg: 46.24,
              actividad: NivelActividad.moderado,
              objetivo: Objetivo.bajarPeso,
              numeroComidas: 5,
            ),
          )
          .valor!;
      expect(p.kcalDia, 1840);
      expect(p.personalizacion.join(' '), contains('Guardarraíl IMC'));
      expect(p.personalizacion.join(' '), contains('déficit'));
    });

    test('IMC ≥ 30 con ganarMusculo: sin superávit y con aviso', () {
      // 100 kg / 1,70² = IMC 34,6. TMB hombre 35 años:
      // 1.000 + 1.062,5 − 175 + 5 = 1.892,5; GET ×1,55 = 2.933,4 →
      // 2.930 kcal sin el +10 % (con superávit serían 3.230).
      final p = gen
          .parametrosDesdePerfil(
            const PerfilNutricional(
              edad: 35,
              sexo: Sexo.hombre,
              alturaCm: 170,
              pesoKg: 100,
              actividad: NivelActividad.moderado,
              objetivo: Objetivo.ganarMusculo,
              numeroComidas: 5,
            ),
          )
          .valor!;
      expect(p.kcalDia, 2930);
      expect(p.personalizacion.join(' '), contains('superávit'));
    });

    test('suelo absoluto 1.200 kcal en mujer aunque la TMB sea menor', () {
      // TMB: 500 + 1.000 − 300 − 161 = 1.039; GET sedentario 1.246,8;
      // −15 % = 1.059,8 → suelo máx(1.039, 1.200) = 1.200 kcal.
      final p = gen
          .parametrosDesdePerfil(
            const PerfilNutricional(
              edad: 60,
              sexo: Sexo.mujer,
              alturaCm: 160,
              pesoKg: 50,
              actividad: NivelActividad.sedentario,
              sesionesSemana: 0,
              objetivo: Objetivo.bajarPeso,
              numeroComidas: 3,
            ),
          )
          .valor!;
      expect(p.kcalDia, 1200);
      expect(p.personalizacion.join(' '), contains('Suelo de seguridad'));
    });

    test('suelo absoluto 1.500 kcal en hombre aunque la TMB sea menor', () {
      // TMB: 600 + 1.062,5 − 300 + 5 = 1.367,5; GET sedentario 1.641;
      // −15 % = 1.394,9 → suelo máx(1.367,5, 1.500) = 1.500 kcal.
      final p = gen
          .parametrosDesdePerfil(
            const PerfilNutricional(
              edad: 60,
              sexo: Sexo.hombre,
              alturaCm: 170,
              pesoKg: 60,
              actividad: NivelActividad.sedentario,
              sesionesSemana: 0,
              objetivo: Objetivo.bajarPeso,
              numeroComidas: 3,
            ),
          )
          .valor!;
      expect(p.kcalDia, 1500);
    });

    test('perfil sin contraindicación: ajuste normal y sin avisos', () {
      // Caso de generador_test: TMB 1.755, GET 2.106, −15 % = 1.790.
      final p = gen
          .parametrosDesdePerfil(
            const PerfilNutricional(
              edad: 35,
              sexo: Sexo.hombre,
              alturaCm: 180,
              pesoKg: 80,
              actividad: NivelActividad.sedentario,
              sesionesSemana: 0,
              objetivo: Objetivo.bajarPeso,
              numeroComidas: 5,
            ),
          )
          .valor!;
      expect(p.kcalDia, 1790);
      expect(p.personalizacion, isEmpty);
    });
  });

  group('ARQ-03/14 macros y sodio reales a 1.900 kcal 35/30/35', () {
    test('cada día dentro de ±5 puntos por macro y sodio ≤ 2.300 mg', () {
      // Réplica de la auditoría: antes P30/G29/HC42 % y sodio 2.930 mg.
      final plan = generar(par1900);
      for (var k = 0; k < 4; k++) {
        final (kcal, p, g, h, sodio, _) = dia(plan, k);
        expect(
          (p * 4 / kcal * 100 - 35).abs(),
          lessThanOrEqualTo(5),
          reason: 'día ${k + 1} proteína ${p * 4 / kcal * 100} %',
        );
        expect(
          (g * 9 / kcal * 100 - 30).abs(),
          lessThanOrEqualTo(5),
          reason: 'día ${k + 1} grasa ${g * 9 / kcal * 100} %',
        );
        expect(
          (h * 4 / kcal * 100 - 35).abs(),
          lessThanOrEqualTo(5),
          reason: 'día ${k + 1} HC ${h * 4 / kcal * 100} %',
        );
        expect(sodio, lessThanOrEqualTo(2300), reason: 'día ${k + 1}');
      }
      // La validación independiente tampoco detecta macros ni sodio.
      final v = validarPlanAntesDeGuardar(plan, base);
      expect(v.esValido, isTrue, reason: v.errores.join('; '));
      expect(
        v.avisos.where(
          (a) => a.contains('macros reales') || a.contains('sodio estimado'),
        ),
        isEmpty,
        reason: v.avisos.join('; '),
      );
    });
  });

  group('ARQ-04 techo de ración', () {
    test('a 5.000 kcal ninguna ración supera el máximo del alimento', () {
      // Réplica: antes yogur 1.310 g, pan 380 g (máx. 120), aceite 56 g
      // (máx. 20). Ahora puede desviar kcal, pero con aviso.
      final plan = generar(
        const ParametrosDieta(
          kcalDia: 5000,
          numeroComidas: 5,
          reparto: RepartoMacros(
            pctProteina: 25,
            pctGrasa: 30,
            pctCarbohidratos: 45,
          ),
        ),
      );
      for (final c in plan.comidas) {
        for (final alt in c.alternativas) {
          for (final r in alt.raciones) {
            final a = base.porId(r.alimentoId)!;
            if (a.racionMaxG != null) {
              expect(
                r.gramos,
                lessThanOrEqualTo(a.racionMaxG!),
                reason: '${a.id} ${r.gramos} g > ${a.racionMaxG} g',
              );
            }
            // Sanidad absoluta: nada de raciones de más de 600 g.
            expect(r.gramos, lessThanOrEqualTo(600), reason: a.id);
          }
        }
      }
      for (var k = 0; k < 4; k++) {
        expect(dia(plan, k).$1, greaterThan(4400), reason: 'día ${k + 1}');
      }
      // La desviación que quede se declara, no se oculta.
      expect(plan.avisos, isNotEmpty);
    });
  });

  group('ARQ-06 proteína renal', () {
    const par2000 = ParametrosDieta(
      kcalDia: 2000,
      numeroComidas: 5,
      reparto: RepartoMacros(
        pctProteina: 35,
        pctGrasa: 30,
        pctCarbohidratos: 35,
      ),
    );

    test('40 kg y 2.000 kcal: objetivo ≤ 32 g, sin suelo del 10 %', () {
      // 0,8 × 40 = 32 g; 32×4/2.000 = 6,4 % → 6 % = 30 g de objetivo.
      // Antes el suelo del 10 % daba 50 g (1,25 g/kg).
      final r = aplicarClinica(
        par2000,
        clinico({AjusteDietetico.proteinaRenal}),
        base,
        pesoKg: 40,
        alturaCm: 160,
      );
      expect(r.limiteProteinaG, 32);
      expect(r.reparto.pctProteina, 6);
      expect(r.reparto.suma, 100);
      expect(
        r.kcalDia * r.reparto.pctProteina / 100 / 4,
        lessThanOrEqualTo(32),
      );
      expect(r.personalizacion.join(' '), contains('tope 32 g/día'));
      expect(r.personalizacion.join(' '), contains('muy bajo'));
      // Sodio renal: límite diario 2.000 mg.
      expect(r.limiteSodioMg, 2000);
    });

    test('peso ajustado con IMC > 25: ideal IMC 25 + 25 % del exceso', () {
      // 100 kg, 1,70 m: ideal 25×2,89 = 72,25 kg; ajustado
      // 72,25 + 0,25×27,75 = 79,19 kg; tope 0,8×79,19 = 63,35 g.
      expect(pesoAjustadoRenal(100, 170), closeTo(79.19, 0.01));
      expect(pesoAjustadoRenal(70, 170), 70); // IMC 24,2: peso real.
      final r = aplicarClinica(
        const ParametrosDieta(
          kcalDia: 2500,
          numeroComidas: 5,
          reparto: RepartoMacros(
            pctProteina: 35,
            pctGrasa: 30,
            pctCarbohidratos: 35,
          ),
        ),
        clinico({AjusteDietetico.proteinaRenal}),
        base,
        pesoKg: 100,
        alturaCm: 170,
      );
      expect(r.limiteProteinaG, closeTo(63.35, 0.01));
      // 63,35×4/2.500 = 10,1 % → 10 % = 62,5 g ≤ tope.
      expect(r.reparto.pctProteina, 10);
    });

    test('sin peso: límite no aplicado y declarado, no fingido', () {
      final r = aplicarClinica(
        par2000,
        clinico({AjusteDietetico.proteinaRenal}),
        base,
      );
      expect(r.limiteProteinaG, isNull);
      expect(r.personalizacion.join(' '), contains('no aplicado'));
    });

    test('plan renal real: gramos verificados o inviable declarado', () {
      final par = aplicarClinica(
        par2000,
        clinico({AjusteDietetico.proteinaRenal}),
        base,
        pesoKg: 40,
        alturaCm: 160,
      );
      final plan = generar(par);
      final proteinas = [for (var k = 0; k < 4; k++) dia(plan, k).$2];
      if (proteinas.any((p) => p > 32)) {
        // No se anuncia como cumplido: aviso explícito con la cifra.
        expect(
          plan.personalizacion.join(' '),
          contains('no alcanzable'),
          reason: 'proteínas reales: $proteinas',
        );
        expect(plan.avisos.join(' '), contains('Proteína real'));
      }
      // La validación en gramos lo detecta sin bloquear el guardado.
      final v = validarPlanAntesDeGuardar(
        plan,
        base,
        limiteProteinaG: 32,
        limiteSodioMg: 2000,
      );
      expect(v.esValido, isTrue, reason: v.errores.join('; '));
      if (proteinas.any((p) => p > 32)) {
        expect(
          v.avisos.where((a) => a.contains('proteína real')),
          isNotEmpty,
          reason: v.avisos.join('; '),
        );
      }
    });
  });

  group('ARQ-07 refuerzos clínicos reales', () {
    test('cada refuerzo rellena nutrientesPrioritarios', () {
      final r = aplicarClinica(
        par1900,
        clinico({
          AjusteDietetico.reforzarFibra,
          AjusteDietetico.reforzarHierro,
          AjusteDietetico.reforzarVitaminaD,
          AjusteDietetico.reforzarB12,
          AjusteDietetico.omega3,
        }),
        base,
        pesoKg: 70,
        alturaCm: 170,
      );
      expect(
        r.nutrientesPrioritarios,
        containsAll([
          'fibra_g',
          'hierro_mg',
          'vitamina_d_ug',
          'vitamina_b12_ug',
          'omega3',
        ]),
      );
    });

    test('priorizar fibra aumenta la fibra real del plan', () {
      double fibraTotal(PlanMensual plan) =>
          [for (var k = 0; k < 4; k++) dia(plan, k).$6].reduce((a, b) => a + b);
      final sin = generar(par1900);
      final con = generar(
        const ParametrosDieta(
          kcalDia: 1900,
          numeroComidas: 5,
          reparto: RepartoMacros(
            pctProteina: 35,
            pctGrasa: 30,
            pctCarbohidratos: 35,
          ),
          nutrientesPrioritarios: {'fibra_g'},
        ),
      );
      expect(fibraTotal(con), greaterThan(fibraTotal(sin)));
    });

    test('aplicarClinica conserva avisos previos (guardarraíl IMC)', () {
      const par = ParametrosDieta(
        kcalDia: 1900,
        numeroComidas: 5,
        reparto: RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
        personalizacion: ['Guardarraíl IMC de prueba.'],
      );
      final r = aplicarClinica(
        par,
        clinico({AjusteDietetico.limitarSodio}),
        base,
        pesoKg: 70,
        alturaCm: 170,
      );
      expect(r.personalizacion, contains('Guardarraíl IMC de prueba.'));
      expect(r.limiteSodioMg, 2000);
    });
  });

  group('ARQ-14 validación de sodio y raciones en plan manual', () {
    test('sodio > 2.300 mg y ración sobre el máximo avisan sin bloquear', () {
      // Jamón cocido: 945 mg sodio/100 g, ración máx. 90 g.
      // 300 g → 2.835 mg de sodio y ración absurda: dos avisos.
      final jamon = base.porId('jamon_cocido')!;
      final plan = PlanMensual(
        anio: 2026,
        mes: 11,
        version: 1,
        creado: DateTime(2026, 11, 26),
        kcalObjetivo: 1000,
        pctProteina: 25,
        pctGrasa: 30,
        pctCarbohidratos: 45,
        comidas: [
          ComidaPlan(
            tipo: TipoComida.desayuno,
            kcalObjetivo: 321,
            alternativas: [
              Alternativa(
                raciones: [
                  Racion(
                    alimentoId: jamon.id,
                    nombre: jamon.nombre,
                    gramos: 300,
                    nutrientes: jamon.paraGramos(300),
                  ),
                ],
              ),
            ],
          ),
        ],
        avisos: const [],
        fuenteDatos: base.fuente,
        modo: 'autonomo',
      );
      final v = validarPlanAntesDeGuardar(plan, base);
      expect(v.esValido, isTrue, reason: v.errores.join('; '));
      expect(
        v.avisos.where((a) => a.contains('sodio estimado')),
        isNotEmpty,
        reason: v.avisos.join('; '),
      );
      expect(
        v.avisos.where((a) => a.contains('ración máxima')),
        isNotEmpty,
        reason: v.avisos.join('; '),
      );
      expect(
        v.avisos.where((a) => a.contains('macros reales')),
        isNotEmpty,
        reason: v.avisos.join('; '),
      );
    });
  });

  testWidgets('ARQ-03 VistaPlan muestra macros reales, no solo objetivo',
      (tester) async {
    // Jamón cocido 300 g: 321 kcal, P 50,6 g (63 %), G 12,1 g, HC 2,1 g.
    final jamon = base.porId('jamon_cocido')!;
    final plan = PlanMensual(
      anio: 2026,
      mes: 11,
      version: 1,
      creado: DateTime(2026, 11, 26),
      kcalObjetivo: 1900,
      pctProteina: 35,
      pctGrasa: 30,
      pctCarbohidratos: 35,
      comidas: [
        ComidaPlan(
          tipo: TipoComida.desayuno,
          kcalObjetivo: 400,
          alternativas: [
            Alternativa(
              raciones: [
                Racion(
                  alimentoId: jamon.id,
                  nombre: jamon.nombre,
                  gramos: 300,
                  nutrientes: jamon.paraGramos(300),
                ),
              ],
            ),
          ],
        ),
      ],
      avisos: const [],
      fuenteDatos: base.fuente,
      modo: 'autonomo',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: VistaPlan(plan: plan)),
        ),
      ),
    );
    final texto =
        tester.widget<Text>(find.byKey(const Key('macros_reales_dia'))).data!;
    expect(texto, contains('321 kcal reales'));
    expect(texto, contains('P 51 g (63 %)'));
    expect(find.textContaining('objetivo 35 % · real 63 %'), findsOneWidget);
  });
}

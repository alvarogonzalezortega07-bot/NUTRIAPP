import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

void main() {
  late BaseAlimentos base;
  late GeneradorDietas gen;

  setUpAll(() {
    final j = jsonDecode(
            File('assets/alimentos/alimentos_usda.json').readAsStringSync())
        as Map<String, Object?>;
    base = BaseAlimentos.deJson(j);
    gen = GeneradorDietas(base);
  });

  PlanMensual generar(ParametrosDieta p) => gen
      .generar(p, anio: 2026, mes: 11, version: 1, ahora: DateTime(2026, 11, 26))
      .valor!;

  test('la base contiene los 39 alimentos con fuente y licencia', () {
    expect(base.alimentos.length, 39);
    expect(base.fuente, contains('CC0'));
    expect(base.porId('pollo_pechuga')!.por100g.kcal, 120);
  });

  for (final caso in [
    (1900, 5, 35, 30, 35),
    (2500, 4, 30, 25, 45),
    (1600, 3, 35, 30, 35),
    (3200, 5, 25, 30, 45),
    (1200, 3, 35, 30, 35),
  ]) {
    test('${caso.$1} kcal, ${caso.$2} comidas: cada alternativa ±10 %', () {
      final plan = generar(ParametrosDieta(
        kcalDia: caso.$1,
        numeroComidas: caso.$2,
        reparto: RepartoMacros(
            pctProteina: caso.$3, pctGrasa: caso.$4, pctCarbohidratos: caso.$5),
      ));
      expect(plan.comidas.length, caso.$2);
      expect(plan.comidas.fold<int>(0, (a, c) => a + c.kcalObjetivo), caso.$1);
      for (final c in plan.comidas) {
        expect(c.alternativas.length, 4, reason: c.tipo.name);
        for (final alt in c.alternativas) {
          final desv =
              (alt.totales.kcal - c.kcalObjetivo).abs() / c.kcalObjetivo * 100;
          expect(desv, lessThanOrEqualTo(10), reason: '${c.tipo.name} $desv');
          for (final r in alt.raciones) {
            expect(r.gramos, greaterThan(0));
          }
        }
      }
      expect(plan.avisos, isEmpty);
    });
  }

  test('reparto de 5 comidas = ejemplo del documento (1.900 kcal)', () {
    final plan = generar(const ParametrosDieta(
        kcalDia: 1900,
        numeroComidas: 5,
        reparto:
            RepartoMacros(pctProteina: 35, pctGrasa: 30, pctCarbohidratos: 35)));
    expect([for (final c in plan.comidas) c.kcalObjetivo],
        [400, 250, 550, 250, 450]);
  });

  test('respeta alérgenos excluidos en todas las alternativas', () {
    final excluidos = {Alergeno.pescado, Alergeno.leche, Alergeno.gluten};
    final plan = generar(ParametrosDieta(
        kcalDia: 2000,
        numeroComidas: 5,
        alergenosExcluidos: excluidos,
        reparto: const RepartoMacros(
            pctProteina: 30, pctGrasa: 30, pctCarbohidratos: 40)));
    for (final c in plan.comidas) {
      for (final alt in c.alternativas) {
        for (final r in alt.raciones) {
          final a = base.porId(r.alimentoId)!;
          expect(a.alergenos.intersection(excluidos), isEmpty,
              reason: '${c.tipo.name}: ${a.id}');
        }
      }
    }
  });

  test('es determinista', () {
    const p = ParametrosDieta(
        kcalDia: 2100,
        numeroComidas: 4,
        reparto:
            RepartoMacros(pctProteina: 30, pctGrasa: 30, pctCarbohidratos: 40));
    expect(jsonEncode(generar(p).aJson()), jsonEncode(generar(p).aJson()));
  });

  test('rechaza objetivos fuera del rango seguro', () {
    final r = gen.generar(
        const ParametrosDieta(
            kcalDia: 800,
            numeroComidas: 3,
            reparto: RepartoMacros(
                pctProteina: 35, pctGrasa: 30, pctCarbohidratos: 35)),
        anio: 2026,
        mes: 11,
        version: 1,
        ahora: DateTime(2026));
    expect(r.esValido, isFalse);
  });

  test('parámetros desde el perfil: nunca por debajo de la TMB', () {
    const perfil = PerfilNutricional(
        edad: 35,
        sexo: Sexo.hombre,
        alturaCm: 180,
        pesoKg: 80,
        actividad: NivelActividad.sedentario,
        objetivo: Objetivo.bajarPeso,
        numeroComidas: 5);
    // TMB 1755; GET 1755 × 1,2 = 2106; −15 % = 1790,1 → 1790 kcal.
    final p = gen.parametrosDesdePerfil(perfil).valor!;
    expect(p.kcalDia, 1790);
    expect(p.reparto.pctProteina, 35);
    expect(p.numeroComidas, 5);
  });

  test('parámetros desde el perfil incompleto dan error', () {
    expect(gen.parametrosDesdePerfil(const PerfilNutricional()).esValido,
        isFalse);
  });

  test('el plan se serializa y recupera sin pérdidas', () {
    final plan = generar(const ParametrosDieta(
        kcalDia: 1900,
        numeroComidas: 5,
        reparto:
            RepartoMacros(pctProteina: 35, pctGrasa: 30, pctCarbohidratos: 35)));
    final copia = PlanMensual.deJson(
        jsonDecode(jsonEncode(plan.aJson())) as Map<String, Object?>);
    expect(jsonEncode(copia.aJson()), jsonEncode(plan.aJson()));
    expect(copia.id, '2026_11_v1');
  });

  test('las alergias e intolerancias del perfil se excluyen y se registran',
      () {
    const perfil = PerfilNutricional(
        edad: 40,
        sexo: Sexo.mujer,
        alturaCm: 165,
        pesoKg: 62,
        numeroComidas: 5,
        alergias: {Alergeno.pescado},
        intolerancias: {Alergeno.leche});
    final par = gen.parametrosDesdePerfil(perfil).valor!;
    expect(par.alergenosExcluidos, {Alergeno.pescado, Alergeno.leche});
    final plan = generar(par);
    expect(plan.alergenosExcluidos, {Alergeno.pescado, Alergeno.leche});
    for (final c in plan.comidas) {
      expect(c.alternativas, isNotEmpty);
      for (final alt in c.alternativas) {
        for (final r in alt.raciones) {
          final a = base.porId(r.alimentoId)!;
          expect(a.alergenos.contains(Alergeno.pescado), isFalse, reason: a.id);
          expect(a.alergenos.contains(Alergeno.leche), isFalse, reason: a.id);
        }
      }
    }
    final copia = PlanMensual.deJson(
        jsonDecode(jsonEncode(plan.aJson())) as Map<String, Object?>);
    expect(copia.alergenosExcluidos, {Alergeno.pescado, Alergeno.leche});
  });

  test('planes antiguos sin alérgenos registrados se leen con conjunto vacío',
      () {
    final plan = generar(const ParametrosDieta(
        kcalDia: 1900,
        numeroComidas: 5,
        reparto:
            RepartoMacros(pctProteina: 35, pctGrasa: 30, pctCarbohidratos: 35)));
    final j = plan.aJson()..remove('alergenos_excluidos');
    expect(PlanMensual.deJson(j).alergenosExcluidos, isEmpty);
  });
}

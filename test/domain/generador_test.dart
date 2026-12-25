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

  test('la base contiene más de 300 alimentos mediterráneos verificados', () {
    expect(base.alimentos.length, greaterThanOrEqualTo(300));
    final conRol = base.alimentos.where((a) => a.roles.isNotEmpty).length;
    expect(conRol, greaterThanOrEqualTo(300));
    expect(base.fuente, contains('CC0'));
    expect(base.porId('pollo_pechuga')!.por100g.kcal, 120);
    expect(
      base.alimentos.map((a) => a.id).toSet().length,
      base.alimentos.length,
    );
    expect(
      base.alimentos.map((a) => a.fdcId).toSet().length,
      base.alimentos.length,
    );
    for (final a in base.alimentos) {
      expect(a.frecuencia, inInclusiveRange(1, 3), reason: a.id);
      if (a.racionMinG != null) {
        expect(a.racionMinG!, lessThanOrEqualTo(a.racionMaxG!), reason: a.id);
      }
    }
    for (final rol in RolCulinario.values) {
      expect(
        base.alimentos.where((a) => a.roles.contains(rol)).length,
        greaterThanOrEqualTo(5),
        reason: rol.clave,
      );
    }
  });

  test('alérgenos de alimentos clave (Reglamento UE 1169/2011)', () {
    Set<Alergeno> al(String id) => base.porId(id)!.alergenos;
    expect(al('gamba'), {Alergeno.crustaceos});
    expect(al('mejillon'), {Alergeno.moluscos});
    expect(al('sardina_aceite'), {Alergeno.pescado});
    expect(al('apio'), {Alergeno.apio});
    expect(al('altramuz'), {Alergeno.altramuces});
    expect(al('tahini'), {Alergeno.sesamo});
    expect(al('orejones'), {Alergeno.sulfitos});
    expect(al('pasta_fresca'), {Alergeno.gluten, Alergeno.huevo});
    expect(al('pistachos'), {Alergeno.frutosDeCascara});
    expect(al('cacahuetes'), {Alergeno.cacahuete});
    expect(al('pinones'), isEmpty); // no figuran en el anexo II
    expect(al('castanas'), isEmpty);
    expect(al('quinoa_cocida'), isEmpty);
  });

  test('calidad en 7 meses × 6 perfiles × 6 exclusiones: todas ±10 %', () {
    const exclusiones = [
      <Alergeno>{},
      {Alergeno.pescado, Alergeno.leche, Alergeno.gluten},
      {Alergeno.leche},
      {Alergeno.gluten},
      {Alergeno.huevo, Alergeno.leche, Alergeno.soja},
      {Alergeno.frutosDeCascara, Alergeno.cacahuete},
    ];
    var alternativas = 0;
    for (final (anio, mes) in [
      (2026, 11), (2026, 12), (2027, 1), (2027, 3), (2027, 6), //
      (2027, 8), (2027, 10),
    ]) {
      for (final c in [
        (1900, 5, 35, 30, 35),
        (2500, 4, 30, 25, 45),
        (1600, 3, 35, 30, 35),
        (3200, 5, 25, 30, 45),
        (1200, 3, 35, 30, 35),
        (2100, 4, 30, 30, 40),
      ]) {
        for (final ex in exclusiones) {
          final plan = gen
              .generar(
                ParametrosDieta(
                  kcalDia: c.$1,
                  numeroComidas: c.$2,
                  alergenosExcluidos: ex,
                  reparto: RepartoMacros(
                    pctProteina: c.$3,
                    pctGrasa: c.$4,
                    pctCarbohidratos: c.$5,
                  ),
                ),
                anio: anio,
                mes: mes,
                version: 1,
                ahora: DateTime(anio, mes),
              )
              .valor!;
          // ARQ-03/04/14: las desviaciones se declaran en avisos, no se
          // ocultan; cada aviso debe ser explicativo.
          for (final aviso in plan.avisos) {
            expect(aviso.length, greaterThan(10),
                reason: '$anio/$mes $c $ex: $aviso');
          }
          for (final comida in plan.comidas) {
            expect(comida.alternativas.length, 4);
            for (final alt in comida.alternativas) {
              alternativas++;
              final desv = (alt.totales.kcal - comida.kcalObjetivo).abs() /
                  comida.kcalObjetivo *
                  100;
              expect(
                desv,
                lessThanOrEqualTo(10),
                reason: '$anio/$mes $c $ex ${comida.tipo.name}',
              );
              for (final r in alt.raciones) {
                expect(
                  base.porId(r.alimentoId)!.alergenos.intersection(ex),
                  isEmpty,
                );
              }
            }
          }
        }
      }
    }
    expect(alternativas, greaterThan(3000));
  });

  PlanMensual planDe(int anio, int mes, {int version = 1}) => gen
      .generar(
        const ParametrosDieta(
          kcalDia: 1900,
          numeroComidas: 5,
          reparto: RepartoMacros(
            pctProteina: 35,
            pctGrasa: 30,
            pctCarbohidratos: 35,
          ),
        ),
        anio: anio,
        mes: mes,
        version: version,
        ahora: DateTime(anio, mes),
      )
      .valor!;

  Set<RolCulinario> rolesDe(TipoComida t) => switch (t) {
        TipoComida.desayuno => {
            RolCulinario.desayunoProteina,
            RolCulinario.desayunoCereal,
            RolCulinario.fruta,
          },
        TipoComida.mediaManana || TipoComida.merienda => {
            RolCulinario.fruta,
            RolCulinario.frutoSeco,
            RolCulinario.lacteoTentempie,
          },
        TipoComida.almuerzo => {
            RolCulinario.principalComida,
            RolCulinario.guarnicionComida,
            RolCulinario.verdura,
            RolCulinario.grasa,
          },
        TipoComida.cena => {
            RolCulinario.principalCena,
            RolCulinario.guarnicionCena,
            RolCulinario.verdura,
            RolCulinario.grasa,
          },
      };

  test('reglas culinarias: cada alimento en su momento del día', () {
    for (final mes in [11, 12]) {
      for (final c in planDe(2026, mes).comidas) {
        for (final alt in c.alternativas) {
          for (final r in alt.raciones) {
            final a = base.porId(r.alimentoId)!;
            expect(
              a.roles.intersection(rolesDe(c.tipo)),
              isNotEmpty,
              reason: '${c.tipo.name}: ${a.id}',
            );
            if (a.racionMaxG != null) {
              expect(r.gramos, lessThanOrEqualTo(a.racionMaxG!), reason: a.id);
            }
          }
        }
      }
    }
  });

  test(
      'regla culinaria: la misma opción del día no repite alimentos (salvo la grasa)',
      () {
    final plan = planDe(2026, 11);
    for (var k = 0; k < 4; k++) {
      final ids = [
        for (final c in plan.comidas)
          for (final r in c.alternativas[k].raciones)
            if (!base.porId(r.alimentoId)!.roles.contains(RolCulinario.grasa))
              r.alimentoId,
      ];
      expect(ids.toSet().length, ids.length, reason: 'opción ${k + 1}: $ids');
    }
  });

  test('variedad: muchos alimentos por plan y cambian cada mes y versión', () {
    Set<String> ids(PlanMensual p) => {
          for (final c in p.comidas)
            for (final a in c.alternativas)
              for (final r in a.raciones) r.alimentoId,
        };
    final nov = ids(planDe(2026, 11));
    expect(nov.length, greaterThanOrEqualTo(45));
    expect(ids(planDe(2026, 12)), isNot(equals(nov)));
    expect(ids(planDe(2026, 11, version: 2)), isNot(equals(nov)));
    final anual = <String>{
      for (var m = 1; m <= 12; m++) ...ids(planDe(2027, m)),
    };
    expect(anual.length, greaterThanOrEqualTo(150));
  });

  test('frecuencia: los habituales aparecen más que los ocasionales', () {
    final cuenta = <String, int>{};
    for (var m = 1; m <= 12; m++) {
      for (final c in planDe(2027, m).comidas) {
        for (final a in c.alternativas) {
          for (final r in a.raciones) {
            cuenta[r.alimentoId] = (cuenta[r.alimentoId] ?? 0) + 1;
          }
        }
      }
    }
    double media(int f) {
      final xs = [
        for (final a in base.alimentos)
          if (a.frecuencia == f && a.roles.isNotEmpty) cuenta[a.id] ?? 0,
      ];
      return xs.reduce((x, y) => x + y) / xs.length;
    }

    expect(media(3), greaterThan(media(1) * 1.5));
    // El aceite de oliva es la grasa más usada.
    final grasas = {
      for (final a in base.alimentos)
        if (a.roles.contains(RolCulinario.grasa)) a.id: cuenta[a.id] ?? 0,
    };
    final maxima = grasas.values.reduce((x, y) => x > y ? x : y);
    expect(grasas['aceite_oliva'], maxima);
  });

  for (final caso in [
    (1900, 5, 35, 30, 35),
    (2500, 4, 30, 25, 45),
    (1600, 3, 35, 30, 35),
    (3200, 5, 25, 30, 45),
    (1200, 3, 35, 30, 35),
  ]) {
    test('${caso.$1} kcal, ${caso.$2} comidas: cada alternativa ±10 %', () {
      final plan = generar(
        ParametrosDieta(
          kcalDia: caso.$1,
          numeroComidas: caso.$2,
          reparto: RepartoMacros(
            pctProteina: caso.$3,
            pctGrasa: caso.$4,
            pctCarbohidratos: caso.$5,
          ),
        ),
      );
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
    final plan = generar(
      const ParametrosDieta(
        kcalDia: 1900,
        numeroComidas: 5,
        reparto: RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
      ),
    );
    expect(
      [for (final c in plan.comidas) c.kcalObjetivo],
      [400, 250, 550, 250, 450],
    );
  });

  test('respeta alérgenos excluidos en todas las alternativas', () {
    final excluidos = {Alergeno.pescado, Alergeno.leche, Alergeno.gluten};
    final plan = generar(
      ParametrosDieta(
        kcalDia: 2000,
        numeroComidas: 5,
        alergenosExcluidos: excluidos,
        reparto: const RepartoMacros(
          pctProteina: 30,
          pctGrasa: 30,
          pctCarbohidratos: 40,
        ),
      ),
    );
    for (final c in plan.comidas) {
      for (final alt in c.alternativas) {
        for (final r in alt.raciones) {
          final a = base.porId(r.alimentoId)!;
          expect(
            a.alergenos.intersection(excluidos),
            isEmpty,
            reason: '${c.tipo.name}: ${a.id}',
          );
        }
      }
    }
  });

  test('es determinista', () {
    const p = ParametrosDieta(
      kcalDia: 2100,
      numeroComidas: 4,
      reparto: RepartoMacros(
        pctProteina: 30,
        pctGrasa: 30,
        pctCarbohidratos: 40,
      ),
    );
    expect(jsonEncode(generar(p).aJson()), jsonEncode(generar(p).aJson()));
  });

  test('rechaza objetivos fuera del rango seguro', () {
    final r = gen.generar(
      const ParametrosDieta(
        kcalDia: 800,
        numeroComidas: 3,
        reparto: RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
      ),
      anio: 2026,
      mes: 11,
      version: 1,
      ahora: DateTime(2026),
    );
    expect(r.esValido, isFalse);
  });

  test('parámetros desde el perfil: nunca por debajo de la TMB', () {
    const perfil = PerfilNutricional(
      edad: 35,
      sexo: Sexo.hombre,
      alturaCm: 180,
      pesoKg: 80,
      actividad: NivelActividad.sedentario,
      sesionesSemana: 0,
      objetivo: Objetivo.bajarPeso,
      numeroComidas: 5,
    );
    // TMB 1755; GET 1755 × 1,2 = 2106; −15 % = 1790,1 → 1790 kcal.
    final p = gen.parametrosDesdePerfil(perfil).valor!;
    expect(p.kcalDia, 1790);
    expect(p.reparto.pctProteina, 35);
    expect(p.numeroComidas, 5);
  });

  test('parámetros desde el perfil incompleto dan error', () {
    expect(
      gen.parametrosDesdePerfil(const PerfilNutricional()).esValido,
      isFalse,
    );
  });

  test('el plan se serializa y recupera sin pérdidas', () {
    final plan = generar(
      const ParametrosDieta(
        kcalDia: 1900,
        numeroComidas: 5,
        reparto: RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
      ),
    );
    final copia = PlanMensual.deJson(
      jsonDecode(jsonEncode(plan.aJson())) as Map<String, Object?>,
    );
    expect(jsonEncode(copia.aJson()), jsonEncode(plan.aJson()));
    expect(copia.id, '2026_11_v1');
  });

  test(
    'las alergias e intolerancias del perfil se excluyen y se registran',
    () {
      const perfil = PerfilNutricional(
        edad: 40,
        sexo: Sexo.mujer,
        alturaCm: 165,
        pesoKg: 62,
        numeroComidas: 5,
        alergias: {Alergeno.pescado},
        intolerancias: {Alergeno.leche},
      );
      final par = gen.parametrosDesdePerfil(perfil).valor!;
      expect(par.alergenosExcluidos, {Alergeno.pescado, Alergeno.leche});
      final plan = generar(par);
      expect(plan.alergenosExcluidos, {Alergeno.pescado, Alergeno.leche});
      for (final c in plan.comidas) {
        expect(c.alternativas, isNotEmpty);
        for (final alt in c.alternativas) {
          for (final r in alt.raciones) {
            final a = base.porId(r.alimentoId)!;
            expect(
              a.alergenos.contains(Alergeno.pescado),
              isFalse,
              reason: a.id,
            );
            expect(a.alergenos.contains(Alergeno.leche), isFalse, reason: a.id);
          }
        }
      }
      final copia = PlanMensual.deJson(
        jsonDecode(jsonEncode(plan.aJson())) as Map<String, Object?>,
      );
      expect(copia.alergenosExcluidos, {Alergeno.pescado, Alergeno.leche});
    },
  );

  test(
    'planes antiguos sin alérgenos registrados se leen con conjunto vacío',
    () {
      final plan = generar(
        const ParametrosDieta(
          kcalDia: 1900,
          numeroComidas: 5,
          reparto: RepartoMacros(
            pctProteina: 35,
            pctGrasa: 30,
            pctCarbohidratos: 35,
          ),
        ),
      );
      final j = plan.aJson()..remove('alergenos_excluidos');
      expect(PlanMensual.deJson(j).alergenosExcluidos, isEmpty);
    },
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/dieta/sustitucion.dart';

void main() {
  late BaseAlimentos base;

  setUpAll(() {
    base = BaseAlimentos.deJson(
      jsonDecode(
        File('assets/alimentos/alimentos_usda.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );
  });

  Racion racion(String id, double g) {
    final a = base.porId(id)!;
    return Racion(
      alimentoId: id,
      nombre: a.nombre,
      gramos: g,
      nutrientes: a.paraGramos(g),
    );
  }

  test('gramos recalculados para igualar la energía (comprobado a mano)', () {
    // Pollo 150 g × 120 kcal/100 g = 180 kcal.
    final lista = SustitucionInteligente(
      base,
    ).proponer(racion('pollo_pechuga', 150), TipoComida.almuerzo, maximo: 400);
    final pavo = lista.firstWhere((x) => x.alimento.id == 'pavo_pechuga');
    // 180 / 114 × 100 = 157,9 g → múltiplo de 5 → 160 g (182,4 kcal).
    expect(pavo.gramos, 160);
    expect(pavo.nutrientes.kcal, closeTo(182.4, 1e-9));
    expect(pavo.diferenciaKcal, closeTo(2.4, 1e-9));
    final salmon = lista.firstWhere((x) => x.alimento.id == 'salmon');
    // 180 / 208 × 100 = 86,5 g → 85 g.
    expect(salmon.gramos, 85);
  });

  test('las mejores equivalencias de una proteína son proteicas', () {
    final lista = SustitucionInteligente(base)
        .proponer(racion('pollo_pechuga', 150), TipoComida.almuerzo);
    expect(lista.length, 8);
    for (final x in lista.take(5)) {
      final n = x.nutrientes;
      final pctP = n.proteinaG * 4 / (n.kcal == 0 ? 1 : n.kcal);
      expect(pctP, greaterThan(0.6), reason: x.alimento.id);
      expect(
        (x.diferenciaKcal).abs() / 180,
        lessThan(0.1),
        reason: x.alimento.id,
      );
    }
    expect(lista.any((x) => x.alimento.id == 'pollo_pechuga'), isFalse);
  });

  test('una sustitución nunca ignora una alergia confirmada', () {
    const ex = {Alergeno.pescado, Alergeno.crustaceos, Alergeno.moluscos};
    final lista = SustitucionInteligente(
      base,
      alergenosExcluidos: ex,
    ).proponer(racion('salmon', 120), TipoComida.cena, maximo: 400);
    expect(lista, isNotEmpty);
    for (final x in lista) {
      expect(
        x.alimento.alergenos.intersection(ex),
        isEmpty,
        reason: x.alimento.id,
      );
    }
  });

  test('solo alimentos del mismo rol culinario y momento del día', () {
    final lista = SustitucionInteligente(base)
        .proponer(racion('avena', 50), TipoComida.desayuno, maximo: 400);
    for (final x in lista) {
      expect(
        x.alimento.roles,
        contains(RolCulinario.desayunoCereal),
        reason: x.alimento.id,
      );
      expect(x.gramos, lessThanOrEqualTo(x.alimento.racionMaxG ?? 400));
    }
  });

  test('las verduras se sustituyen con el mismo peso', () {
    final lista = SustitucionInteligente(base)
        .proponer(racion('brocoli', 150), TipoComida.cena, maximo: 400);
    expect(lista, isNotEmpty);
    expect(lista.every((x) => x.gramos == 150), isTrue);
  });

  test('estado del peso: crudo, cocinado, escurrido y congelado', () {
    expect(EstadoPeso.deNombre('Salmón (crudo)'), EstadoPeso.crudo);
    expect(EstadoPeso.deNombre('Lentejas cocidas'), EstadoPeso.cocinado);
    expect(EstadoPeso.deNombre('Boniato asado'), EstadoPeso.cocinado);
    expect(
      EstadoPeso.deNombre('Atún al natural (escurrido)'),
      EstadoPeso.escurrido,
    );
    expect(
      EstadoPeso.deNombre('Espinacas congeladas cocidas'),
      EstadoPeso.congelado,
    );
    expect(EstadoPeso.deNombre('Plátano'), EstadoPeso.tal);
  });

  test('la sustitución crea una versión nueva sin alterar la original', () {
    final original = PlanMensual(
      anio: 2026,
      mes: 11,
      version: 1,
      creado: DateTime(2026, 11, 1),
      kcalObjetivo: 1900,
      pctProteina: 35,
      pctGrasa: 30,
      pctCarbohidratos: 35,
      comidas: [
        ComidaPlan(
          tipo: TipoComida.almuerzo,
          kcalObjetivo: 550,
          alternativas: [
            Alternativa(
              raciones: [racion('pollo_pechuga', 150), racion('brocoli', 150)],
            ),
          ],
        ),
      ],
      avisos: const [],
      fuenteDatos: 'USDA',
      modo: 'autonomo',
    );
    final nuevo = original.conRacion(
      comida: 0,
      alternativa: 0,
      indice: 0,
      racion: racion('pavo_pechuga', 160),
      version: 2,
      ahora: DateTime(2026, 11, 26),
      cambio: 'Almuerzo, opción 1: pollo por pavo',
    );
    expect(
      original.comidas[0].alternativas[0].raciones[0].alimentoId,
      'pollo_pechuga',
    );
    expect(original.cambios, isEmpty);
    expect(nuevo.id, '2026_11_v2');
    expect(
      nuevo.comidas[0].alternativas[0].raciones[0].alimentoId,
      'pavo_pechuga',
    );
    expect(nuevo.comidas[0].alternativas[0].raciones[1].alimentoId, 'brocoli');
    expect(nuevo.cambios, ['Almuerzo, opción 1: pollo por pavo']);
    final copia = PlanMensual.deJson(
      jsonDecode(jsonEncode(nuevo.aJson())) as Map<String, Object?>,
    );
    expect(jsonEncode(copia.aJson()), jsonEncode(nuevo.aJson()));
  });
}

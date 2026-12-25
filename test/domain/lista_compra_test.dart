import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/compra/lista_compra.dart';
import 'package:nutriapp/domain/dieta/plan.dart';

Racion _r(String id, double g) =>
    Racion(alimentoId: id, nombre: id, gramos: g, nutrientes: Nutrientes.cero);

PlanMensual _plan(List<ComidaPlan> comidas) => PlanMensual(
      anio: 2026,
      mes: 11,
      version: 1,
      creado: DateTime(2026, 11, 1),
      kcalObjetivo: 2000,
      pctProteina: 30,
      pctGrasa: 30,
      pctCarbohidratos: 40,
      comidas: comidas,
      avisos: const [],
      fuenteDatos: 'prueba',
      modo: 'autonomo',
    );

void main() {
  late CalculadoraCompra calc;

  setUpAll(() {
    final base = BaseAlimentos.deJson(
      jsonDecode(
        File('assets/alimentos/alimentos_usda.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );
    calc = CalculadoraCompra(base);
  });

  test('rotación diaria de opciones por fecha absoluta (ARQ-24)', () {
    // Noviembre 2026 por fecha absoluta: el día 1 cae en la opción
    // 3 (índice 2) y rota igual que la vista del plan.
    expect(
      [
        for (var d = 1; d <= 6; d++) opcionDelDia(d, 4, anio: 2026, mes: 11),
      ],
      [2, 3, 0, 1, 2, 3],
    );
    // Continuidad entre meses: 30 nov -> 1 dic avanza una opción.
    final finNov = opcionDelDia(30, 4, anio: 2026, mes: 11);
    final iniDic = opcionDelDia(1, 4, anio: 2026, mes: 12);
    expect(iniDic, (finNov + 1) % 4);
  });

  test('semana: suma solo la opción de cada día, nunca todas', () {
    final plan = _plan([
      ComidaPlan(
        tipo: TipoComida.almuerzo,
        kcalObjetivo: 600,
        alternativas: [
          Alternativa(raciones: [_r('pollo_pechuga', 100)]),
          Alternativa(raciones: [_r('salmon', 200)]),
        ],
      ),
      ComidaPlan(
        tipo: TipoComida.cena,
        kcalObjetivo: 500,
        alternativas: [
          Alternativa(raciones: [_r('brocoli', 50)]),
        ],
      ),
    ]);
    final lista = {
      for (final a in calc.calcular(plan, 1, 7)) a.alimentoId: a.gramos,
    };
    // Días impares (1,3,5,7) pollo; pares (2,4,6) salmón.
    expect(lista['pollo_pechuga'], 400);
    expect(lista['salmon'], 600);
    expect(lista['brocoli'], 350);
  });

  test('el mes completo es la suma de todos sus días', () {
    final plan = _plan([
      ComidaPlan(
        tipo: TipoComida.desayuno,
        kcalObjetivo: 400,
        alternativas: [
          Alternativa(raciones: [_r('avena', 50)]),
          Alternativa(raciones: [_r('pan_integral', 60)]),
          Alternativa(raciones: [_r('avena', 40)]),
        ],
      ),
    ]);
    final mes = {
      for (final a in calc.calcular(plan, 1, 30)) a.alimentoId: a.gramos,
    };
    // 30 días, 3 opciones → 10 veces cada una.
    expect(mes['avena'], 10 * 50 + 10 * 40);
    expect(mes['pan_integral'], 10 * 60);
  });

  test('cantidades de compra: huevos en unidades y redondeo a 50 g', () {
    const huevos = ArticuloCompra(
      alimentoId: 'huevo',
      nombre: 'Huevo',
      grupo: GrupoAlimento.proteina,
      gramos: 120,
      perecedero: true,
    );
    expect(huevos.cantidadCompra, '3 huevos');
    const arroz = ArticuloCompra(
      alimentoId: 'arroz_blanco_cocido',
      nombre: 'Arroz',
      grupo: GrupoAlimento.cereal,
      gramos: 1010,
      perecedero: false,
    );
    expect(arroz.cantidadCompra, '1.05 kg');
    expect(arroz.pesoCocinado, isTrue);
    const nueces = ArticuloCompra(
      alimentoId: 'nueces',
      nombre: 'Nueces',
      grupo: GrupoAlimento.frutosSecos,
      gramos: 20,
      perecedero: false,
    );
    expect(nueces.cantidadCompra, '50 g');
  });

  test('perecederos y agrupación por grupo de alimento', () {
    final plan = _plan([
      ComidaPlan(
        tipo: TipoComida.cena,
        kcalObjetivo: 500,
        alternativas: [
          Alternativa(
            raciones: [
              _r('aceite_oliva', 10),
              _r('pollo_pechuga', 150),
              _r('tomate', 150),
            ],
          ),
        ],
      ),
    ]);
    final l = calc.calcular(plan, 1, 1);
    expect(l.first.alimentoId, 'pollo_pechuga'); // proteínas primero
    expect(l.firstWhere((a) => a.alimentoId == 'tomate').perecedero, isTrue);
    expect(
      l.firstWhere((a) => a.alimentoId == 'aceite_oliva').perecedero,
      isFalse,
    );
  });

  test('periodos del mes: noviembre 2026 (30 días) y febrero 2026 (28)', () {
    final nov = PeriodoCompra.delMes(2026, 11);
    expect(
      [for (final p in nov) p.clave],
      ['S1', 'S2', 'S3', 'S4', 'S5', 'MES'],
    );
    expect(nov[4].desde, 29);
    expect(nov[4].hasta, 30);
    final feb = PeriodoCompra.delMes(2026, 2);
    expect([for (final p in feb) p.clave], ['S1', 'S2', 'S3', 'S4', 'MES']);
    expect(feb.last.hasta, 28);
  });
}

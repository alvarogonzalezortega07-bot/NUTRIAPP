import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/informes/contenido_plan.dart';
import 'package:nutriapp/data/informes/pdf_plan.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

void main() {
  late PlanMensual plan;

  setUpAll(() {
    final base = BaseAlimentos.deJson(
      jsonDecode(
        File('assets/alimentos/alimentos_usda.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );
    plan = GeneradorDietas(base)
        .generar(
          const ParametrosDieta(
            kcalDia: 1900,
            numeroComidas: 5,
            alergenosExcluidos: {Alergeno.pescado},
            reparto: RepartoMacros(
              pctProteina: 35,
              pctGrasa: 30,
              pctCarbohidratos: 35,
            ),
          ),
          anio: 2026,
          mes: 11,
          version: 2,
          ahora: DateTime(2026, 11, 26),
        )
        .valor!;
  });

  test('el contenido del PDF coincide con los datos del plan', () {
    final c = ContenidoPlan(plan);
    expect(c.titulo, 'DIETA - NOVIEMBRE 2026');
    expect(c.nombreArchivo, 'NUTRIAPP_DIETA_NOVIEMBRE_2026_v2.pdf');
    expect(c.objetivos.first.$2, '1900 kcal');
    expect(c.objetivos[1].$2, '35 % · 166 g'); // 1900·0,35/4 = 166,25
    expect(c.objetivos[2].$2, '30 % · 63 g'); // 1900·0,30/9 = 63,3
    expect(c.objetivos.last.$2, 'Pescado');
    expect(c.avisos, contains(ContenidoPlan.avisoEtiquetas));
    expect(c.comidas.length, plan.comidas.length);
    for (var i = 0; i < plan.comidas.length; i++) {
      final comida = plan.comidas[i];
      expect(c.comidas[i].objetivo, 'Objetivo: ${comida.kcalObjetivo} kcal');
      expect(c.comidas[i].opciones.length, comida.alternativas.length);
      for (var k = 0; k < comida.alternativas.length; k++) {
        final alt = comida.alternativas[k];
        final op = c.comidas[i].opciones[k];
        expect(op.filas.length, alt.raciones.length);
        expect(
          op.filas.first.gramos,
          '${alt.raciones.first.gramos.toStringAsFixed(0)} g',
        );
        expect(
          op.totales,
          startsWith('${alt.totales.kcal.toStringAsFixed(0)} kcal'),
        );
      }
    }
  });

  test('genera un PDF válido', () async {
    final bytes = await generarPdfPlan(ContenidoPlan(plan));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(5000));
  });

  test('estado crudo/cocinado según el nombre del alimento', () {
    final filas = [
      for (final c in ContenidoPlan(plan).comidas)
        for (final o in c.opciones) ...o.filas,
    ];
    expect(filas.any((f) => f.estado == 'crudo'), isTrue);
    expect(filas.any((f) => f.estado == 'cocinado'), isTrue);
  });
}

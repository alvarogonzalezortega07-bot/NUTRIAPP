import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/alimentos/buscador.dart';

void main() {
  late BaseCompleta base;
  late BuscadorAlimentos buscador;

  setUpAll(() {
    base = BaseCompleta.deJson(
      jsonDecode(File('assets/alimentos/base_completa.json').readAsStringSync())
          as Map<String, Object?>,
    );
    buscador = BuscadorAlimentos(base);
  });

  test('la base completa contiene todos los alimentos de SR Legacy', () {
    expect(base.alimentos.length, 7793);
    expect(base.nutrientes.length, 29);
    expect(base.fuente, contains('CC0'));
    for (final a in base.alimentos) {
      expect(base.valor(a, 'kcal'), isNotNull, reason: '${a.fdcId}');
    }
  });

  test('pollo crudo: primero el nombre verificado en español', () {
    final r = buscador.buscar('pollo crudo');
    expect(r.first.nombreEs, 'Pechuga de pollo (cruda)');
    expect(r.any((a) => a.descripcion.contains('pollock')), isFalse);
  });

  test('plurales y acentos: «manzanas», «salmón», «lentejas»', () {
    expect(buscador.buscar('manzanas').first.nombreEs, 'Manzana con piel');
    expect(buscador.buscar('salmón').first.nombreEs, 'Salmón (crudo)');
    expect(buscador.buscar('lentejas').first.nombreEs, 'Lentejas cocidas');
  });

  test('expresiones de dos palabras: «judía verde»', () {
    expect(
      buscador.buscar('judía verde').first.descripcion,
      'Beans, snap, green, raw',
    );
  });

  test('sin falsos positivos por trozos de palabra', () {
    expect(buscador.buscar('merluza'), isEmpty); // no existe en SR Legacy
    expect(
      buscador.buscar('huevo').every(
            (a) =>
                a.nombreEs != null ||
                a.descripcion.toLowerCase().contains('egg'),
          ),
      isTrue,
    );
  });

  test('admite búsquedas en inglés', () {
    expect(buscador.buscar('apple').first.nombreEs, 'Manzana con piel');
  });

  test('análisis para cualquier cantidad y «sin dato» como null', () {
    final pollo = buscador.buscar('pollo crudo').first;
    expect(base.valor(pollo, 'kcal'), 120);
    expect(base.valorPara(pollo, 'kcal', 180), closeTo(216, 1e-9));
    expect(base.valorPara(pollo, 'proteina_g', 50), closeTo(11.25, 1e-9));
    expect(base.valor(pollo, 'inexistente'), isNull);
  });

  test('consultas demasiado cortas no devuelven nada', () {
    expect(buscador.buscar('a'), isEmpty);
    expect(buscador.buscar('   '), isEmpty);
  });
}

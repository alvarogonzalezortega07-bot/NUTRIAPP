import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/alimentos/valoracion.dart';

void main() {
  late BaseCompleta base;
  setUpAll(() {
    base = BaseCompleta.deJson(
      jsonDecode(File('assets/alimentos/base_completa.json').readAsStringSync())
          as Map<String, Object?>,
    );
  });

  ValoracionSalud de(int fdc) => valorar(
        datosDeBaseCompleta(
            base, base.alimentos.firstWhere((a) => a.fdcId == fdc)),
      );

  test('umbrales FSA 2016 por 100 g (límites incluidos)', () {
    expect(nivelDe('grasa', 3.0), Nivel.bajo);
    expect(nivelDe('grasa', 3.01), Nivel.medio);
    expect(nivelDe('grasa', 17.5), Nivel.medio);
    expect(nivelDe('grasa', 17.51), Nivel.alto);
    expect(nivelDe('saturada', 1.5), Nivel.bajo);
    expect(nivelDe('saturada', 5.01), Nivel.alto);
    expect(nivelDe('azucares', 5.0), Nivel.bajo);
    expect(nivelDe('azucares', 22.51), Nivel.alto);
    expect(nivelDe('sal', 0.3), Nivel.bajo);
    expect(nivelDe('sal', 1.51), Nivel.alto);
    expect(nivelDe('sal', null), Nivel.sinDato);
    // Bebidas, por 100 ml.
    expect(nivelDe('azucares', 11.25, bebida: true), Nivel.medio);
    expect(nivelDe('azucares', 11.26, bebida: true), Nivel.alto);
  });

  test('sal = sodio × 2,5', () {
    expect(
      const DatosValoracion(kcal: 0, sodioMg: 600).salG,
      closeTo(1.5, 1e-12),
    );
  });

  test('lentejas cocidas: recomendables por fibra y proteínas', () {
    // Fibra 7,9 g ≥ 6 → alto; proteína 9,02·4/116 = 31 % ≥ 20 % → alto.
    final v = de(172421);
    expect(v.veredicto, Veredicto.recomendable);
    expect(v.resumen, 'Recomendable: alto contenido de fibra (7,9 g/100 g).');
    final t = v.motivos.map((m) => m.texto).toList();
    expect(t, contains('Alto contenido de proteínas (31 % de la energía)'));
    expect(t, contains('Bajo en sal'));
    expect(t, contains('Alimento habitual de la dieta mediterránea'));
    expect(v.notas.first, contains('Sin datos de aditivos en esta fuente.'));
  });

  test('aceite de oliva: insaturada positiva, saturada visible (ARQ-36)', () {
    // Mono + poli = 83,5 % de la grasa; saturada 13,8 g/100 g > 5:
    // el rojo de saturada ya no se suprime por la grasa saludable.
    final v = de(171413);
    expect(v.veredicto, Veredicto.moderacion);
    expect(
      v.motivos.where((m) => !m.positivo).map((m) => m.texto),
      contains('Alto en grasa saturada (14 g/100 g)'),
    );
    expect(
      v.motivos.map((m) => m.texto).join(' '),
      contains('mayoritariamente insaturada'),
    );
    expect(
      v.notas,
      contains('Muy energético (884 kcal/100 g): cuida la ración.'),
    );
  });

  test('mantequilla: alta en grasa y en saturada → ocasional', () {
    // Saturada 50,5 g > 5; insaturada 32,6 % < 60 %.
    final v = de(173430);
    expect(v.veredicto, Veredicto.ocasional);
    expect(
      v.motivos.where((m) => !m.positivo).map((m) => m.texto),
      containsAll([
        'Alto en grasa (81 g/100 g)',
        'Alto en grasa saturada (50 g/100 g)',
      ]),
    );
  });

  test('refresco de cola: bebida azucarada → ocasional', () {
    // 9,94 g azúcares·4 / 42 kcal = 95 % de la energía.
    final v = de(174852);
    expect(v.veredicto, Veredicto.ocasional);
    expect(
      v.resumen,
      'Consumo ocasional: bebida azucarada (9,9 g de azúcares/100 ml).',
    );
  });

  test('patatas fritas: grasa + muy energéticas y saladas → ocasional', () {
    // Sal 527·2,5/1000 = 1,32 g (medio) → sin exención de grasa.
    final v = de(169677);
    expect(v.veredicto, Veredicto.ocasional);
  });

  test('almendras naturales y plátano: recomendables', () {
    expect(de(170567).veredicto, Veredicto.recomendable);
    final p = de(173944);
    // 2,6 g fibra / 89 kcal × 100 = 2,9 g/100 kcal ≥ 1,5 → fuente de fibra.
    expect(p.resumen, 'Recomendable: fuente de fibra (2,6 g/100 g).');
  });

  test('producto envasado: aditivos, NOVA 4 y Nutri-Score', () {
    final v = valorar(
      const DatosValoracion(
        kcal: 480,
        grasaG: 24,
        saturadaG: 12,
        azucaresG: 30,
        sodioMg: 200,
        aditivos: ['E322', 'E476'],
        grupoNova: 4,
        nutriScore: 'e',
      ),
    );
    expect(v.veredicto, Veredicto.ocasional);
    final t = v.motivos.map((m) => m.texto).toList();
    expect(t, contains('Ultraprocesado (grupo NOVA 4)'));
    expect(t, contains('Contiene 2 aditivos: E322, E476'));
    expect(v.notas, contains('Nutri-Score del fabricante/base: E.'));
  });

  test('sin aditivos declarados es un motivo positivo', () {
    final v = valorar(
      const DatosValoracion(
        kcal: 60,
        grasaG: 0.2,
        saturadaG: 0.1,
        azucaresG: 3,
        sodioMg: 5,
        aditivos: [],
        grupoNova: 1,
      ),
    );
    expect(v.veredicto, Veredicto.recomendable);
    expect(v.motivos.map((m) => m.texto), contains('Sin aditivos declarados'));
  });

  test('los 326 alimentos mediterráneos reciben valoración', () {
    final mediterraneos =
        base.alimentos.where((a) => a.frecuencia != null).toList();
    expect(mediterraneos.length, 326);
    var recomendables = 0;
    for (final a in mediterraneos) {
      final v = valorar(datosDeBaseCompleta(base, a));
      expect(v.resumen, isNotEmpty);
      if (v.veredicto == Veredicto.recomendable) recomendables++;
    }
    // La gran mayoría de la base mediterránea debe salir recomendable.
    expect(recomendables / mediterraneos.length, greaterThan(0.75));
  });
}

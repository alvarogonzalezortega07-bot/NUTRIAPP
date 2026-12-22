import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/informes/contenido_informe.dart';
import 'package:nutriapp/data/informes/pdf_informe.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

void main() {
  const perfil = PerfilNutricional(
    edad: 35,
    sexo: Sexo.hombre,
    alturaCm: 180,
    pesoKg: 80,
    actividad: NivelActividad.moderado,
    objetivo: Objetivo.recomposicion,
    numeroComidas: 5,
    alergias: {Alergeno.pescado},
  );

  test('cálculos del informe comprobados a mano', () {
    final c = ContenidoInforme(perfil, fecha: DateTime(2026, 11, 26));
    expect(c.nombreArchivo, 'NUTRIAPP_INFORME_COMPLETO_2026-11-26.pdf');
    expect(c.fechaTexto, '26 de noviembre de 2026');
    final calc = c.secciones.firstWhere(
      (s) => s.titulo == 'Cálculos energéticos',
    );
    expect(calc.origen, OrigenDato.calculo);
    final f = {for (final (k, v) in calc.filas) k: v};
    // IMC = 80 / 1,80² = 24,69 → 24,7.
    expect(f['IMC'], '24,7 (Normopeso)');
    // Mifflin: 10·80 + 6,25·180 − 5·35 + 5 = 1755.
    expect(f['Metabolismo basal'], startsWith('1755 kcal/día'));
    // GET = 1755 × 1,55 = 2720,25.
    expect(f['Gasto energético total'], startsWith('2720 kcal/día'));
    expect(f['Objetivo calórico'], '2720 kcal/día');
    // P 2720·0,35/4 = 238; G 2720·0,30/9 = 90,7; HC 238.
    expect(
      f['Gramos diarios'],
      'Proteínas 238 g · Grasas 91 g · Carbohidratos 238 g',
    );
    expect(c.resumen.first, 'IMC 24,7: normopeso.');
    expect(c.resumen, contains('Exclusiones activas: Pescado.'));
  });

  test('las carpetas sin datos se declaran pendientes, sin inventar', () {
    final c = ContenidoInforme(
      const PerfilNutricional(),
      fecha: DateTime(2026, 11, 26),
    );
    final pendientes = c.secciones
        .where((s) => s.origen == OrigenDato.pendiente)
        .map((s) => s.titulo)
        .toList();
    expect(
      pendientes,
      containsAll([
        'Cálculos energéticos',
        'Plan nutricional vigente',
        'Síntesis de informes clínicos',
        'Suplementación',
        'Evolución y progreso',
      ]),
    );
    expect(c.resumen.first, contains('Perfil incompleto'));
  });

  test('genera un PDF válido', () async {
    final bytes = await generarPdfInforme(
      ContenidoInforme(perfil, fecha: DateTime(2026, 11, 26)),
    );
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });
}

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/clinico/extraccion.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';

import 'apoyo.dart';

const _folio1 = '''Aquí tienes:
```json
{"tipo":"analitica","fecha":"2026-10-14","resumen":"Bioquímica general.",
 "resultados":[{"nombre":"Glucosa","valor":"112","unidad":"mg/dL","ref_min":70,"ref_max":110},
               {"nombre":"Ferritina","valor":11,"unidad":"ng/mL","ref_min":30,"ref_max":400}],
 "diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":["Intolerancia a la lactosa"],
 "recomendaciones":["Reducir azúcares"]}
```''';

const _folio2 = '''{"tipo":"analitica","fecha":null,"resumen":"Perfil lipídico y vitaminas.",
 "resultados":[{"nombre":"Vitamina D","valor":38,"unidad":"nmol/L","ref_min":null,"ref_max":null},
               {"nombre":"Triglicéridos","valor":1.9,"unidad":"mmol/L"}],
 "diagnosticos":["Hipertensión arterial"],"medicacion":["Enalapril 10 mg/24 h"],
 "alergias":[],"intolerancias":[],"recomendaciones":[]}''';

void main() {
  test('lectura tolerante de la respuesta de la IA', () {
    final r = interpretarPagina(_folio1, 1)!;
    expect(r.tipo, TipoDocumento.analitica);
    expect(r.fecha, DateTime(2026, 10, 14));
    final glucosa = r.hallazgos.firstWhere((h) => h.analito == 'glucosa');
    expect(glucosa.valor, 112); // «"112"» como texto también se acepta
    expect(r.hallazgos.where((h) => h.alergeno == Alergeno.leche), isNotEmpty);
    expect(interpretarPagina('sin json', 1), isNull);
    expect(alergenosEnTexto('Manifestaciones cutáneas leves'), isEmpty);
    expect(alergenosEnTexto('Alergia a frutos secos y sulfitos'),
        {Alergeno.frutosDeCascara, Alergeno.sulfitos});
  });

  test('analiza TODOS los folios, clasifica solo y valida con el motor', () async {
    final ia = MotorIaFalso(respuestas: [_folio1, _folio2, _folio2]);
    final s = clinicoPrueba(ia: ia);
    final progreso = await s
        .adjuntar(ArchivoAdjunto('analitica_3.pdf', Uint8List.fromList([1, 2, 3])))
        .toList();
    expect(ia.lecturas, 3);
    expect(progreso.where((p) => !p.fin).map((p) => p.pagina), [1, 2, 3]);
    final docs = await s.documentos();
    expect(docs.single.completo, isTrue);
    expect(docs.single.tipo, TipoDocumento.analitica);
    expect(docs.single.resumen, contains('Folio 2'));
    final p = await s.perfil();
    final glucosa = p.resultados.firstWhere((r) => r.analito.clave == 'glucosa');
    expect(glucosa.nivel, Nivel.atencion); // 112 mg/dL: 100–125 (ADA)
    expect(p.resultados.firstWhere((r) => r.analito.clave == 'ferritina').nivel, Nivel.alerta);
    expect(p.alergenos, contains(Alergeno.leche));
    expect(p.ajustes.keys, contains(AjusteDietetico.limitarSodio)); // hipertensión
    expect(p.medicaciones, contains('Enalapril 10 mg/24 h'));
    await Future<void>.delayed(Duration.zero);
    expect((await s.narrativa())?.$1, 'Resumen de prueba 🌟');
  });

  test('sin IA: se guarda cifrado y se analiza al activarla', () async {
    final ia = MotorIaFalso(lista: false, respuestas: [_folio2]);
    final s = clinicoPrueba(ia: ia);
    await s.adjuntar(ArchivoAdjunto('informe_1.pdf', Uint8List(4))).toList();
    expect((await s.documentos()).single.estado, EstadoAnalisis.sinIa);
    await s.instalarIa().toList();
    await s.analizarPendientes().toList();
    expect((await s.documentos()).single.estado, EstadoAnalisis.analizado);
  });

  test('formato no compatible: no se guarda nada', () async {
    final s = clinicoPrueba();
    final p = await s.adjuntar(ArchivoAdjunto('virus.exe', Uint8List(1))).toList();
    expect(p.single.error, isNotNull);
    expect(await s.documentos(), isEmpty);
  });

  test('GENERAR DIETA usa los informes: sin lactosa y con menos sal', () async {
    final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
    final dietas = servicioDietasPrueba(perfiles, RepositorioPlanesMemoria());
    final s = clinicoPrueba(ia: MotorIaFalso(respuestas: [_folio1, _folio2]));
    dietas.clinico = s.perfil;
    await s.adjuntar(ArchivoAdjunto('analitica_2.pdf', Uint8List(2))).toList();
    final plan = (await dietas.generar(noviembre2026())).valor!;
    expect(plan.modo, 'inteligente');
    expect(plan.alergenosExcluidos, contains(Alergeno.leche));
    expect(plan.personalizacion.join(' '), contains('Menos sal'));
    final base = await dietas.baseAlimentos();
    for (final c in plan.comidas) {
      for (final a in c.alternativas) {
        for (final r in a.raciones) {
          final al = base.porId(r.alimentoId)!;
          expect(al.alergenos.contains(Alergeno.leche), isFalse, reason: al.nombre);
          expect((al.micros['sodio_mg'] ?? 0) <= 600, isTrue, reason: al.nombre);
        }
      }
    }
  });

  testWidgets('INFORMES: adjuntar, análisis por folios y resumen visual en Informes y Perfil',
      (tester) async {
    await tamanoPrueba(tester, const Size(390, 2600));
    final selector = SelectorFalso();
    final clinico = clinicoPrueba(
        ia: MotorIaFalso(respuestas: [_folio1, _folio2]), selector: selector);
    await tester.pumpWidget(appPrueba(
        perfil: RepositorioPerfilMemoria(perfilCompletoPrueba), clinico: clinico));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('portada_informes')));
    await tester.pumpAndSettle();
    // Un único título: el de la cabecera fija con Inicio y Atrás.
    expect(find.text('INFORMES CLÍNICOS PERSONALES'), findsOneWidget);
    expect(find.byKey(const Key('boton_inicio')), findsOneWidget);
    expect(find.byKey(const Key('boton_atras')), findsOneWidget);
    expect(find.byKey(const Key('resumen_clinico_vacio')), findsOneWidget);
    selector.siguientes = [ArchivoAdjunto('analitica_2.pdf', Uint8List(2))];
    await tester.tap(find.byKey(const Key('boton_adjuntar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resumen_clinico')), findsOneWidget);
    expect(find.byKey(const Key('resultado_glucosa')), findsOneWidget);
    expect(find.byKey(const Key('resultado_ferritina')), findsOneWidget);
    expect(find.byKey(const Key('ajuste_limitarSodio')), findsOneWidget);
    expect(find.byKey(const Key('narrativa_clinica')), findsOneWidget);
    expect(tester.takeException(), isNull);
    // El mismo resumen aparece en PERFIL NUTRICIONAL.
    await tester.tap(find.byKey(const Key('boton_inicio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('portada_perfil')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.byKey(const Key('perfil_resumen_clinico')),
        find.byType(ListView).first, const Offset(0, -300));
    expect(find.byKey(const Key('perfil_resumen_clinico')), findsOneWidget);
    expect(find.byKey(const Key('resumen_clinico')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

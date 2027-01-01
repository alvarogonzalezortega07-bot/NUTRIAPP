import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/clinico/extraccion.dart';
import 'package:nutriapp/application/clinico/lectura_rapida.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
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

const _folio2 =
    '''{"tipo":"analitica","fecha":null,"resumen":"Perfil lipídico y vitaminas.",
 "resultados":[{"nombre":"Vitamina D","valor":38,"unidad":"nmol/L","ref_min":null,"ref_max":null},
               {"nombre":"Triglicéridos","valor":1.9,"unidad":"mmol/L"}],
 "diagnosticos":["Hipertensión arterial"],"medicacion":["Enalapril 10 mg/24 h"],
 "alergias":[],"intolerancias":[],"recomendaciones":[]}''';

const _paginaSinTexto =
    '''{"tipo":"otro","fecha":null,"resumen":"Página sin datos legibles.",
 "resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],"recomendaciones":[]}''';

void main() {
  test('lectura tolerante de la respuesta de la IA', () {
    final r = interpretarPagina(_folio1, 1)!;
    expect(r.tipo, TipoDocumento.analitica);
    expect(r.fecha, DateTime(2026, 10, 14));
    final glucosa = r.hallazgos.firstWhere((h) => h.analito == 'glucosa');
    expect(glucosa.valor, 112); // «"112"» como texto también se acepta
    expect(glucosa.certeza, CertezaHallazgo.inferencia);
    expect(r.hallazgos.where((h) => h.alergeno == Alergeno.leche), isNotEmpty);
    expect(interpretarPagina('sin json', 1), isNull);
    expect(
      interpretarPagina('{"tipo":"analitica","resultados":[]}', 1),
      isNull,
    );
    expect(
      interpretarPagina(
        '{"tipo":"analitica","fecha":null,"resumen":"","resultados":[{"nombre":"TSH","valor":"<5","unidad":"mUI/L"}],"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],"recomendaciones":[]}',
        1,
      ),
      isNull,
      reason: 'Un límite como <5 nunca se convierte en el resultado exacto 5',
    );
    expect(alergenosEnTexto('Manifestaciones cutáneas leves'), isEmpty);
    expect(alergenosEnTexto('Alergia a frutos secos y sulfitos'), {
      Alergeno.frutosDeCascara,
      Alergeno.sulfitos,
    });
  });

  test(
    'analiza TODOS los folios, clasifica solo y valida con el motor',
    () async {
      final ia = MotorIaFalso(respuestas: [_folio1, _folio2, _folio2]);
      final s = clinicoPrueba(ia: ia);
      final errores = await s.adjuntar([
        ArchivoAdjunto('analitica_3.pdf', Uint8List.fromList([1, 2, 3])),
      ]);
      expect(errores, isEmpty);
      await s.esperar();
      expect(ia.lecturas, 3);
      final docs = await s.documentos();
      expect(docs.single.completo, isTrue);
      expect(docs.single.tipo, TipoDocumento.analitica);
      expect(docs.single.resumen, contains('Folio 2'));
      final p = await s.perfil();
      final glucosa = p.resultados.firstWhere(
        (r) => r.analito.clave == 'glucosa',
      );
      expect(glucosa.nivel, Nivel.atencion); // 112 mg/dL: 100–125 (ADA)
      expect(
        p.resultados.firstWhere((r) => r.analito.clave == 'ferritina').nivel,
        Nivel.alerta,
      );
      expect(p.alergenos, contains(Alergeno.leche));
      expect(
        p.ajustes.keys,
        contains(AjusteDietetico.limitarSodio),
      ); // hipertensión
      expect(p.medicaciones, contains('Enalapril 10 mg/24 h'));
      expect((await s.narrativa())?.$1, 'Resumen de prueba 🌟');
    },
  );

  test(
    'varios documentos a la vez: cola en orden y respuesta no JSON reintentada',
    () async {
      final ia = MotorIaFalso(respuestas: ['no es json', _folio2, _folio1]);
      final s = clinicoPrueba(ia: ia);
      await s.adjuntar([
        ArchivoAdjunto('a_1.pdf', Uint8List.fromList([1])),
        ArchivoAdjunto('b_1.jpg', Uint8List.fromList([2])),
      ]);
      await s.esperar();
      final docs = await s.documentos();
      expect(docs.every((d) => d.estado == EstadoAnalisis.analizado), isTrue);
      expect(ia.lecturas, 3); // 1 reintento + 2 folios
    },
  );

  test(
    'lectura rápida del motor: analítica sin IA; solo lo clínico va a Gemma',
    () async {
      final ia = MotorIaFalso(respuestas: [_paginaSinTexto, _folio2]);
      final s = ServicioClinico(
        repositorio: RepositorioClinicoMemoria(),
        conversor: ConversorFalso(),
        ia: ia,
        ocr: _OcrFalso({
          0: 'BIOQUÍMICA\nGlucosa  112  mg/dL  70 - 110\nFerritina 11 ng/mL (30-400)\n'
              'Glucosa en orina 0 mg/dL',
          1: '',
          2: 'Juicio clínico: hipertensión arterial. Tratamiento: enalapril 10 mg cada 24 h.',
        }),
        reloj: noviembre2026,
      );
      await s.adjuntar([ArchivoAdjunto('analitica_3.pdf', Uint8List(3))]);
      await s.esperar();
      final d = (await s.documentos()).single;
      expect(d.completo, isTrue);
      expect(
        ia.lecturas,
        2,
      ); // OCR vacío pasa por visión; clínica por IA de texto
      expect(ia.textos.single, contains('=== FOLIO 3 ==='));
      expect(ia.textos.single, isNot(contains('=== FOLIO 1 ===')));
      final glucosa = d.hallazgos.firstWhere((h) => h.analito == 'glucosa');
      expect(
        (
          glucosa.valor,
          glucosa.unidad,
          glucosa.refMin,
          glucosa.refMax,
          glucosa.pagina,
        ),
        (112.0, 'mg/dl', 70.0, 110.0, 1),
      );
      expect(
        d.hallazgos.where((h) => h.analito == 'glucosa'),
        hasLength(1),
      ); // sin orina
      final p = await s.perfil();
      expect(
        p.resultados.firstWhere((r) => r.analito.clave == 'ferritina').nivel,
        Nivel.alerta,
      );
      expect(p.medicaciones, contains('Enalapril 10 mg/24 h'));
    },
  );

  test('lectura rápida: formatos habituales y casos dudosos', () {
    LecturaRapida l(String t) => lecturaRapida(t, 4);
    final a = l(
      'Hemoglobina glicada (HbA1c)  6,1 %  4,0-6,0\n'
      'Colesterol total 215 mg/dl < 200\nColesterol HDL 52 mg/dL > 40\n'
      'Colesterol no HDL 163 mg/dL\nTSH 2.35 µUI/mL 0.35 - 4.94\n'
      'Sodio 139 mEq/L 135-145\nFGe 88 ml/min/1.73m2 >60',
    );
    expect(a.necesitaIa, isFalse);
    final r = {for (final h in a.resultados) h.analito: h};
    expect(r['hba1c']!.valor, 6.1);
    expect(r['hba1c']!.certeza, CertezaHallazgo.literal);
    expect(
      (r['colesterol_total']!.valor, r['colesterol_total']!.refMax),
      (215.0, 200.0),
    );
    expect(r['hdl']!.refMin, 40.0);
    expect(r['tsh']!.valor, 2.35);
    expect(r['sodio']!.unidad, 'meq/l');
    expect(r['filtrado_glomerular']!.refMin, 60.0);
    expect(r.length, 6); // «no HDL» no se confunde con el total
    // Tabla en columnas (nombre sin valor), sin unidad o valor imposible → IA.
    expect(l('Glucosa\nFerritina\n95\n40').necesitaIa, isTrue);
    expect(l('Glucosa 95').necesitaIa, isTrue);
    expect(l('Glucosa 9500 mg/dL').necesitaIa, isTrue);
    // Hoja administrativa sin nada útil para la dieta → sin IA.
    final adm = l(
      'Consentimiento informado. Firma del paciente. Fecha 12/03/2026',
    );
    expect(adm.necesitaIa, isFalse);
    expect(adm.resultados, isEmpty);
    // Alergias o diagnósticos → IA.
    expect(l('Alergia a frutos secos').necesitaIa, isTrue);
  });

  test(
      'el arranque clínico no infiere; reanudar documentos prepara, comprueba y analiza',
      () async {
    final ia = MotorIaFalso(lista: false, respuestas: [_folio2]);
    final repo = RepositorioClinicoMemoria();
    final doc = DocumentoClinico(
      id: 'informe-pendiente',
      nombre: 'informe_1.pdf',
      subido: noviembre2026(),
      paginas: 1,
      estado: EstadoAnalisis.pendiente,
    );
    await repo.guardarOriginal(doc.id, doc.nombre, Uint8List(4));
    await repo.guardar(doc);
    final s = clinicoPrueba(ia: ia, repo: repo);

    await s.iniciar(); // recuperación ligera; no infiere al abrir
    await s.esperar();
    expect(ia.precalentamientos, 0);
    expect(ia.lecturas, 0);
    expect(ia.lista, isFalse);
    expect((await s.documentos()).single.estado, EstadoAnalisis.pendiente);

    await s.reanudarPendientes();
    await s.esperar();
    expect((await s.documentos()).single.estado, EstadoAnalisis.analizado);
    expect(
      ia.precalentamientos,
      1,
      reason: '«Lista» exige la inferencia de humo tras verificar el archivo',
    );
  });

  test(
      'una respuesta inválida no da el documento por analizado y se reanuda desde el checkpoint',
      () async {
    final ia = MotorIaFalso(
      respuestas: [_folio1, 'no es JSON', 'sigue inválido', _folio2],
    );
    final repo = RepositorioClinicoMemoria();
    final s = clinicoPrueba(ia: ia, repo: repo);
    await s.adjuntar([ArchivoAdjunto('informe_2.pdf', Uint8List(2))]);
    await s.esperar();

    var doc = (await s.documentos()).single;
    expect(doc.estado, EstadoAnalisis.error);
    expect(doc.paginasAnalizadas, 1);
    expect(doc.hallazgos, isNotEmpty);

    final nuevaSesion = clinicoPrueba(ia: ia, repo: repo);
    await nuevaSesion.reanudarPendientes();
    expect(
      ia.lecturas,
      3,
      reason:
          'Un error no debe provocar reintentos automáticos en cada apertura',
    );
    await nuevaSesion.reanudarError(doc.id);
    await nuevaSesion.esperar();
    doc = (await nuevaSesion.documentos()).single;
    expect(doc.estado, EstadoAnalisis.analizado);
    expect(doc.paginasAnalizadas, 2);
    expect(doc.hallazgos.where((h) => h.analito == 'glucosa'), hasLength(1));
  });

  test(
      'el OCR largo se envía completo a Gemma y la página solo confirma al acabar sus fragmentos',
      () async {
    final texto =
        '${List.filled(600, 'Dato clínico relevante. ').join()}ÚLTIMO_DATO_DEL_INFORME';
    final ia = MotorIaFalso(respuestas: [_folio2, _folio2, _folio2]);
    final servicio = ServicioClinico(
      repositorio: RepositorioClinicoMemoria(),
      conversor: ConversorFalso(),
      ia: ia,
      ocr: _OcrFalso({0: texto}),
      reloj: noviembre2026,
    );

    await servicio.adjuntar([ArchivoAdjunto('texto_1.pdf', Uint8List(1))]);
    await servicio.esperar();
    final documento = (await servicio.documentos()).single;
    expect(documento.completo, isTrue);
    expect(ia.lecturas, fragmentarSinTruncar(texto).length);
    expect(ia.lecturas, greaterThan(1));
    expect(ia.textos.join('\n'), contains('ÚLTIMO_DATO_DEL_INFORME'));
    expect(
      documento.hallazgos.where((h) => h.analito == 'vitamina_d'),
      hasLength(1),
    );
  });

  testWidgets('INFORMES: reanuda al abrir después de una interrupción', (
    tester,
  ) async {
    await tamanoPrueba(tester, const Size(390, 2600));
    final ia = MotorIaFalso(respuestas: [_folio2]);
    final repo = RepositorioClinicoMemoria();
    final doc = DocumentoClinico(
      id: 'reanudar-al-abrir',
      nombre: 'informe_1.pdf',
      subido: noviembre2026(),
      paginas: 1,
      estado: EstadoAnalisis.pendiente,
    );
    await repo.guardarOriginal(doc.id, doc.nombre, Uint8List(4));
    await repo.guardar(doc);
    final servicio = clinicoPrueba(ia: ia, repo: repo);

    await tester.pumpWidget(appPrueba(clinico: servicio));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('portada_informes')));
    await tester.pumpAndSettle();
    await servicio.esperar();
    await tester.pumpAndSettle();

    expect(
      (await servicio.documentos()).single.estado,
      EstadoAnalisis.analizado,
    );
    expect(ia.lecturas, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  test('formato no compatible: se informa y no se guarda nada', () async {
    final s = clinicoPrueba();
    final e = await s.adjuntar([ArchivoAdjunto('virus.exe', Uint8List(1))]);
    expect(e.single, contains('virus.exe'));
    expect(await s.documentos(), isEmpty);
  });

  test('GENERAR DIETA usa los informes: sin lactosa y con menos sal', () async {
    final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
    final dietas = servicioDietasPrueba(perfiles, RepositorioPlanesMemoria());
    final s = clinicoPrueba(ia: MotorIaFalso(respuestas: [_folio1, _folio2]));
    dietas.clinico = s.perfil;
    await s.adjuntar([ArchivoAdjunto('analitica_2.pdf', Uint8List(2))]);
    await s.esperar();
    for (final d in await s.documentos()) {
      for (final h in d.hallazgos) {
        if (h.pendienteRevision) {
          await s.confirmarDato(
            documentoId: d.id,
            pagina: h.pagina,
            texto: h.texto,
          );
        }
      }
    }
    final plan = (await dietas.generar(noviembre2026())).valor!;
    expect(plan.modo, 'inteligente');
    expect(plan.alergenosExcluidos, contains(Alergeno.leche));
    expect(plan.personalizacion.join(' '), contains('Menos sal'));
    final base = await dietas.baseAlimentos();
    for (final c in plan.comidas) {
      for (final a in c.alternativas) {
        for (final r in a.raciones) {
          final al = base.porId(r.alimentoId)!;
          expect(
            al.alergenos.contains(Alergeno.leche),
            isFalse,
            reason: al.nombre,
          );
          expect(
            (al.micros['sodio_mg'] ?? 0) <= 600,
            isTrue,
            reason: al.nombre,
          );
        }
      }
    }
  });

  testWidgets(
    'INFORMES: adjuntar, análisis por folios y resumen visual en Informes y Perfil',
    (tester) async {
      await tamanoPrueba(tester, const Size(390, 2600));
      final selector = SelectorFalso();
      final clinico = clinicoPrueba(
        ia: MotorIaFalso(respuestas: [_folio1, _folio2]),
        selector: selector,
      );
      await tester.pumpWidget(
        appPrueba(
          perfil: RepositorioPerfilMemoria(perfilCompletoPrueba),
          clinico: clinico,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portada_informes')));
      await tester.pumpAndSettle();
      // Un único título: el de la cabecera fija con Inicio y Atrás.
      // UX-23: visible en líneas, anunciado completo por semántica.
      expect(
        find.bySemanticsLabel('INFORMES CLÍNICOS PERSONALES'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('boton_inicio')), findsOneWidget);
      expect(find.byKey(const Key('boton_atras')), findsOneWidget);
      expect(find.byKey(const Key('resumen_clinico_vacio')), findsOneWidget);
      expect(
        find.byKey(const Key('boton_instalar_ia')),
        findsNothing,
      ); // sin botón de descarga
      selector.siguientes = [ArchivoAdjunto('analitica_2.pdf', Uint8List(2))];
      await tester.tap(find.byKey(const Key('boton_adjuntar')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 40 && clinico.procesando; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(find.text('Analizado ✅'), findsNothing); // interfaz limpia
      // UX-10: la revisión pendiente va antes del resumen; se desplaza.
      // RA3-UX-11: Informes es CustomScrollView con slivers; se salta
      // al final para construir el resumen virtualizado.
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const Key('informes_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      for (var i = 0;
          i < 10 && find.byKey(const Key('resumen_clinico')).evaluate().isEmpty;
          i++) {
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('resumen_clinico')), findsOneWidget);
      expect(find.byKey(const Key('progreso_analisis')), findsNothing);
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
      await tester.dragUntilVisible(
        find.byKey(const Key('perfil_resumen_clinico')),
        find.byType(ListView).first,
        const Offset(0, -300),
      );
      expect(find.byKey(const Key('perfil_resumen_clinico')), findsOneWidget);
      expect(find.byKey(const Key('resumen_clinico')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _OcrFalso implements LectorTexto {
  _OcrFalso(this.textos);
  final Map<int, String> textos;
  @override
  Future<String> leer(Uint8List imagen) async => textos[imagen.first] ?? '';
}

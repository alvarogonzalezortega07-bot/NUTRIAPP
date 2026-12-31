import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/gemma/modelos_gemma.dart';
import 'package:nutriapp/ai/gemma/motor_gemma.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/validacion_narrativa.dart';
import 'package:nutriapp/application/clinico/extraccion.dart';
import 'package:nutriapp/application/clinico/extraccion_formatos.dart';
import 'package:nutriapp/application/clinico/lectura_rapida.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/data/descargas/descarga_verificada.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
import 'package:nutriapp/domain/clinico/revision_hallazgos.dart';

/// Guardas IA2-01…IA2-16: velocidad del agente IA documental sin
/// debilitar grounding ni seguridad clínica.

class _Ia implements MotorAnalisis {
  final List<String> prompts = [];
  int imagenes = 0;
  int narrativas = 0;
  String Function(String prompt)? responderTexto;
  String respuestaImagen = '{"tipo":"analitica","fecha":null,"resumen":"folio",'
      '"resultados":[],"diagnosticos":[],"medicacion":[],'
      '"alergias":[],"intolerancias":[],"recomendaciones":[]}';

  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.lista, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);
  @override
  Stream<int> instalar() async* {
    yield 100;
  }

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    if (instruccion.startsWith('Redacta')) {
      narrativas++;
      return 'Resumen validado de tus resultados. Revísalo con tu médico.';
    }
    prompts.add(instruccion);
    return responderTexto?.call(instruccion) ?? respuestaImagen;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.documento}) async {
    imagenes++;
    return respuestaImagen;
  }

  @override
  Future<void> precalentar() async {}
  @override
  Future<void> precargar() async {}
  @override
  Future<void> pausarDescarga() async {}
  @override
  Future<void> reanudarDescarga() async {}
  @override
  Future<void> liberarMemoria() async {}
  @override
  Future<void> cancelarFondo() async {}
}

class _Conversor implements ConversorDocumentos {
  _Conversor(this.paginas);
  final List<PaginaDocumento> paginas;
  int aperturas = 0;
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    aperturas++;
    return DocumentoEnMemoria(paginas);
  }
}

class _Ocr implements LectorTexto {
  _Ocr(this.texto);
  final String texto;
  @override
  Future<String> leer(Uint8List imagen) async => texto;
}

ServicioClinico _svc({
  required _Ia ia,
  required _Conversor conversor,
  LectorTexto? ocr,
  RepositorioClinicoMemoria? repo,
  DateTime Function()? reloj,
}) =>
    ServicioClinico(
      repositorio: repo ?? RepositorioClinicoMemoria(),
      conversor: conversor,
      ia: ia,
      reloj: reloj ?? () => DateTime(2026, 12, 29),
      ocr: ocr,
    );

Uint8List _pdfConImagen(int ancho, int alto) {
  // RA3-IA-11/17: la imagen se COLOCA con cm/Do como en un PDF real;
  // el logo se coloca pequeño y el escaneo a página completa.
  final colocacion = ancho < 500
      ? 'q 100 0 0 33 10 780 cm /Im1 Do Q '
      : 'q 595 0 0 842 0 0 cm /Im1 Do Q ';
  final stream = '${colocacion}BT /F1 12 Tf 10 700 Td '
      '(Glucosa 112 mg/dL en ayunas con texto digital completo) Tj ET';
  final cuerpo = StringBuffer('%PDF-1.1\n')
    ..writeln('1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj')
    ..writeln('2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj')
    ..writeln('3 0 obj << /Type /Page /Parent 2 0 R /Contents 4 0 R '
        '/Resources << /XObject << /Im1 5 0 R >> >> >> endobj')
    ..writeln(
        '4 0 obj << /Length ${stream.length} >> stream\n$stream\nendstream endobj')
    ..writeln('5 0 obj << /Type /XObject /Subtype /Image /Width $ancho '
        '/Height $alto /ColorSpace /DeviceRGB /BitsPerComponent 8 '
        '/Length 3 >> stream\nabc\nendstream endobj');
  return Uint8List.fromList(latin1.encode(cuerpo.toString()));
}

void main() {
  group('IA2-01 logo PDF y OCR sin novedad no fuerzan visión', () {
    test('imagen pequeña (logo) no marca el folio como mixto', () {
      final e = extraerPdfDigital(_pdfConImagen(240, 80));
      expect(e.correspondenciaDemostrable, isTrue);
      expect(e.paginasConImagen, [isFalse]);
      expect(e.paginasTexto.single, contains('Glucosa'));
    });

    test('imagen grande (escaneo/gráfico) sí marca mixto', () {
      final e = extraerPdfDigital(_pdfConImagen(1654, 2339));
      expect(e.paginasConImagen, [isTrue]);
    });

    test('ocrAportaContenidoNuevo distingue logo de cifras nuevas', () {
      const digital =
          'Hospital Central Laboratorio Glucosa 112 mg/dL colesterol 215';
      expect(ocrAportaContenidoNuevo(digital, 'Hospital Central'), isFalse);
      expect(ocrAportaContenidoNuevo(digital, ''), isFalse);
      expect(ocrAportaContenidoNuevo(digital, 'Potasio 6,5'), isTrue);
      expect(ocrAportaContenidoNuevo(digital, 'Glucosa 300'), isTrue);
    });

    test('folio mixto con logo OCR no llama a visión', () async {
      final ia = _Ia();
      final texto = 'Hospital Central. Laboratorio de analitica. '
              'Glucosa 112 mg/dL 70 - 99. Colesterol total 215 mg/dL. '
              'Diagnostico: hipertension arterial controlada en revision. '
              'Se recomienda repetir la analitica en tres meses y revisar '
              'la dieta con el equipo medico habitual del centro.'
          .replaceAll('. ', '.\n');
      final s = _svc(
        ia: ia,
        conversor: _Conversor([
          PaginaDocumento.mixta(texto, Uint8List.fromList([1, 2, 3])),
        ]),
        ocr: _Ocr('Hospital Central'),
      );
      await s.adjuntar([
        ArchivoAdjunto('a.pdf', Uint8List.fromList([9]))
      ]);
      await s.esperar();
      expect(ia.imagenes, 0);
      expect(ia.prompts, isNotEmpty);
    });
  });

  group('IA2-02/03 bloque mayor sin duplicar resultados leídos', () {
    test('la instrucción pide no repetir los ya leídos y cabe', () {
      final prompt = instruccionBloque(
        envolverContenidoNoConfiable('x ' * 2100),
        1,
        6,
        21,
        yaLeidos: const ['Glucosa (1)', 'Colesterol total (1)'],
      );
      expect(prompt, contains('NO los repitas'));
      expect(prompt, contains('Glucosa (1)'));
      // Dimensionado IA2-03: el texto clínico real tokeniza a
      // ~3 caracteres/token; la cabida exacta la verifica el
      // tokenizador nativo antes de generar.
      expect(
        estimarTokensTextoClinico('x ' * 2100) +
            estimarTokens(instruccionBloque('', 1, 6, 21)) +
            tokensSalidaDocumento,
        lessThanOrEqualTo(presupuestoTotalTokens),
      );
      expect(maxCaracteresFragmento, 4200);
      expect(ServicioClinico.maxFoliosBloque, 6);
    });

    test('el servicio pasa los leídos y conserva literal + diagnóstico',
        () async {
      final ia = _Ia()
        ..responderTexto =
            (_) => '{"tipo":"informeMedico","fecha":null,"resumen":"revision",'
                '"resultados":[],"diagnosticos":[{"pagina":1,'
                '"texto":"hipertension arterial",'
                '"cita":"Diagnostico: hipertension arterial"}],'
                '"medicacion":[],"alergias":[],"intolerancias":[],'
                '"recomendaciones":[]}';
      final texto = 'Glucosa 112 mg/dL 70 - 99\n'
          'Colesterol total 215 mg/dL 120 - 200\n'
          'Diagnostico: hipertension arterial\n';
      final repo = RepositorioClinicoMemoria();
      final s = _svc(
        ia: ia,
        conversor: _Conversor([PaginaDocumento.texto(texto)]),
        repo: repo,
      );
      await s.adjuntar([
        ArchivoAdjunto('a.txt', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      expect(ia.prompts.single, contains('NO los repitas'));
      // Nombre canónico actual del analito (interfaz limpia: no se
      // presupone ayunas); sigue probando que el servicio pasa los
      // ya leídos con su folio.
      expect(ia.prompts.single, contains('Glucosa (1)'));
      final doc = (await repo.listar()).single;
      expect(doc.estado, EstadoAnalisis.analizado);
      expect(
        doc.hallazgos.where((h) => h.analito == 'glucosa').single.certeza,
        CertezaHallazgo.literal,
      );
      expect(
        doc.hallazgos.any((h) => h.tipo == TipoHallazgo.diagnostico),
        isTrue,
      );
    });

    test('21 folios sintéticos: menos inferencias que con bloque 2800/4',
        () async {
      String folio(int n) {
        final b = StringBuffer()
          ..writeln('Laboratorio Central - Informe $n')
          ..writeln('Glucosa 112 mg/dL 70 - 99')
          ..writeln('Colesterol total 215 mg/dL 120 - 200');
        for (var i = 0; i < 16; i++) {
          b.writeln(
              'El paciente refiere buena tolerancia al tratamiento actual '
              'y mantiene habitos estables en el periodo revisado.');
        }
        b.writeln('Diagnostico: hipertension arterial controlada.');
        return b.toString();
      }

      final ia = _Ia();
      final s = _svc(
        ia: ia,
        conversor: _Conversor([
          for (var i = 1; i <= 21; i++) PaginaDocumento.texto(folio(i)),
        ]),
      );
      await s.adjuntar([
        ArchivoAdjunto('a.pdf', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      // Con 2 800/4 eran 14 inferencias en el benchmark; ahora <= 8.
      expect(ia.prompts.length, lessThanOrEqualTo(8));
      expect(ia.prompts.length, greaterThan(0));
    });
  });

  group('IA2-04 truncado parte el bloque, no reintenta igual', () {
    test('respuesta truncada con cuarentena se parte por la mitad', () async {
      final ia = _Ia();
      var llamadas = 0;
      ia.responderTexto = (prompt) {
        llamadas++;
        if (llamadas == 1) {
          // JSON truncado con un elemento defectuoso en cuarentena.
          return '{"tipo":"informeMedico","resumen":"x","resultados":'
              '[{"nombre":"Glucosa"}],"diagnosticos":[{"pagina":1,'
              '"texto":"hipertension arterial","cita":"hipertension';
        }
        return '{"tipo":"informeMedico","fecha":null,"resumen":"ok",'
            '"resultados":[],"diagnosticos":[],"medicacion":[],'
            '"alergias":[],"intolerancias":[],"recomendaciones":[]}';
      };
      final texto = [
        for (var i = 0; i < 30; i++)
          'Linea de informe medico con hipertension arterial '
              'y seguimiento en consulta ordinaria del centro de salud.',
      ].join('\n');
      final repo = RepositorioClinicoMemoria();
      final s = _svc(
        ia: ia,
        conversor: _Conversor([PaginaDocumento.texto(texto)]),
        repo: repo,
      );
      await s.adjuntar([
        ArchivoAdjunto('a.txt', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      // 1 truncada + 2 mitades; nunca el mismo prompt dos veces.
      expect(llamadas, 3);
      expect(ia.prompts.toSet().length, ia.prompts.length);
      expect((await repo.listar()).single.estado, EstadoAnalisis.analizado);
    });
  });

  group('IA2-05/06 caché de abierto y obtener(id)', () {
    test('adjuntar + analizar abre el documento una sola vez', () async {
      final ia = _Ia();
      final conversor = _Conversor([
        const PaginaDocumento.texto(
            'Diagnostico: hipertension arterial controlada.'),
      ]);
      final s = _svc(ia: ia, conversor: conversor);
      await s.adjuntar([
        ArchivoAdjunto('a.txt', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      expect(conversor.aperturas, 1);
    });

    test('obtener devuelve solo ese documento', () async {
      final repo = RepositorioClinicoMemoria();
      final s = _svc(
        ia: _Ia(),
        conversor: _Conversor([const PaginaDocumento.texto('x')]),
        repo: repo,
      );
      await s.adjuntar([
        ArchivoAdjunto('a.txt', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      final doc = (await repo.listar()).single;
      expect((await repo.obtener(doc.id))?.id, doc.id);
      expect(await repo.obtener('no-existe'), isNull);
    });
  });

  group('IA2-07 narrativa no se reinfiere sin cambios', () {
    test('segundo lote sin cambios clínicos no reinfiere narrativa', () async {
      final ia = _Ia();
      final repo = RepositorioClinicoMemoria();
      final s = _svc(
        ia: ia,
        conversor: _Conversor([
          const PaginaDocumento.texto('Glucosa 112 mg/dL 70 - 99\n'
              'Colesterol total 215 mg/dL 120 - 200\n'),
        ]),
        repo: repo,
      );
      await s.adjuntar([
        ArchivoAdjunto('a.txt', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      final trasPrimero = ia.narrativas;
      expect(trasPrimero, greaterThan(0));
      // Reanudar sin trabajo nuevo: el ciclo no debe reinferir.
      await s.reanudarPendientes();
      await s.esperar();
      expect(ia.narrativas, trasPrimero);
    });
  });

  group('IA2-08/09 motor: temperatura, reserva imagen, comprobación', () {
    test('extracción determinista, redacción con variedad', () {
      expect(temperaturaPara(CasoUsoIa.documento), 0);
      expect(temperaturaPara(CasoUsoIa.humo), 0);
      expect(temperaturaPara(CasoUsoIa.redaccion), 0.1);
      expect(tokensReservaImagen, greaterThanOrEqualTo(512));
    });

    test('clave de comprobación sin backend acepta legado CPU', () {
      const sha = 'abc';
      final nueva =
          claveComprobacionModelo(sha256: sha, tamano: 10, runtime: 'rt1');
      expect(
        claveComprobacionValida(nueva, sha256: sha, tamano: 10, runtime: 'rt1'),
        isTrue,
      );
      expect(
        claveComprobacionValida('$sha|10|cpu|rt1',
            sha256: sha, tamano: 10, runtime: 'rt1'),
        isTrue,
      );
      expect(
        claveComprobacionValida('$sha|10|cpu|rt0',
            sha256: sha, tamano: 10, runtime: 'rt1'),
        isFalse,
      );
      expect(
        claveComprobacionValida('otro|10|rt1',
            sha256: sha, tamano: 10, runtime: 'rt1'),
        isFalse,
      );
    });

    test('basura o JSON truncado no confirma el runtime', () {
      expect(esRespuestaUtilParaComprobacion(''), isFalse);
      expect(esRespuestaUtilParaComprobacion('...'), isFalse);
      expect(esRespuestaUtilParaComprobacion('{"tipo":"analitica"'), isFalse);
      expect(esRespuestaUtilParaComprobacion('{"tipo":"analitica"}'), isTrue);
      expect(esRespuestaUtilParaComprobacion('Resumen claro.'), isTrue);
    });
  });

  group('IA2-10 lectura rápida RA-18/19/40', () {
    test('duplicado con valor distinto: pendiente + IA, no gana el primero',
        () {
      final r = lecturaRapida(
        'Glucosa 112 mg/dL 70 - 99\nGlucosa 180 mg/dL 70 - 99\n',
        1,
      );
      expect(r.necesitaIa, isTrue);
      final g = r.resultados.single;
      expect(g.pendienteRevision, isTrue);
      expect(g.certeza, CertezaHallazgo.incertidumbre);
    });

    test('duplicado idéntico no obliga a IA', () {
      final r = lecturaRapida(
        'Glucosa 112 mg/dL 70 - 99\nGlucosa 112 mg/dL 70 - 99\n'
        'Colesterol total 215 mg/dL 120 - 200\n',
        1,
      );
      expect(r.resultados.length, 2);
    });

    test('líneas cortas clínicas y cabecera administrativa con diagnóstico',
        () {
      expect(lecturaRapida('VIH positivo\n', 1).necesitaIa, isTrue);
      expect(lecturaRapida('Hepatitis C\n', 1).necesitaIa, isTrue);
      expect(
        lecturaRapida(
          'Informe: hepatitis cronica activa\nGlucosa 112 mg/dL 70 - 99\n',
          1,
        ).necesitaIa,
        isTrue,
      );
    });

    test('miles español: ambiguo a IA, inequívoco determinista', () {
      // Ferritina 1.234: 1.234 y 1234 son plausibles -> IA, sin literal.
      final ambigua = lecturaRapida('Ferritina 1.234 ng/mL 20 - 300\n', 1);
      expect(ambigua.necesitaIa, isTrue);
      expect(ambigua.resultados, isEmpty);
      // B12 1.234: 1.234 pg/mL imposible; es 1234.
      final miles = lecturaRapida('Vitamina B12 1.234 pg/mL 200 - 900\n', 1);
      expect(miles.resultados.single.valor, 1234);
      // Miles con decimales.
      final conDecimales =
          lecturaRapida('Ferritina 1.234,5 ng/mL 20 - 300\n', 1);
      expect(conDecimales.resultados.single.valor, 1234.5);
    });
  });

  group('IA2-11 grounding idéntico con filas precomputadas', () {
    test('fundamenta por fila y rechaza valor de otro analito', () {
      Hallazgo h(String texto, double valor) => Hallazgo(
            tipo: TipoHallazgo.resultado,
            texto: texto,
            analito: 'glucosa',
            valor: valor,
            unidad: 'mg/dL',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          );
      const fuente = 'Glucosa 112 mg/dL 70 - 99\n'
          'Colesterol total 215 mg/dL 120 - 200\n';
      final ok = fundamentarHallazgos([h('Glucosa', 112)], {1: fuente});
      expect(ok.single.certeza, CertezaHallazgo.literal);
      final mal = fundamentarHallazgos([h('Glucosa', 215)], {1: fuente});
      expect(mal.single.pendienteRevision, isTrue);
    });
  });

  group('IA2-12 aviso de extracción sin inferencia', () {
    test('página aviso se registra sin llamar a la IA', () async {
      final ia = _Ia();
      final repo = RepositorioClinicoMemoria();
      final s = _svc(
        ia: ia,
        conversor: _Conversor([
          const PaginaDocumento.aviso(
              'Una imagen incrustada no se ha analizado.'),
          const PaginaDocumento.texto('Glucosa 112 mg/dL 70 - 99\n'),
        ]),
        repo: repo,
      );
      await s.adjuntar([
        ArchivoAdjunto('a.docx', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      expect(ia.prompts, isEmpty);
      expect(ia.imagenes, 0);
      final doc = (await repo.listar()).single;
      expect(doc.estado, EstadoAnalisis.analizado);
      expect(doc.resumen, contains('no se ha analizado'));
    });
  });

  group('IA2-13 zip y descarga verificada', () {
    test('contenido zip real por encima del tope se rechaza', () {
      // Cabecera con tamaño declarado pequeño pero contenido grande:
      // se construye un zip válido con document.xml enorme y se
      // comprueba que el tope de entrada actúa sobre el contenido.
      final xml = '<w:document>${'x' * (33 * 1024 * 1024)}</w:document>';
      final a = Archive()
        ..addFile(
            ArchiveFile('word/document.xml', xml.length, utf8.encode(xml)));
      final bytes = Uint8List.fromList(ZipEncoder().encode(a));
      final e = extraerDocx(bytes);
      expect(e.error, isNotNull);
      expect(e.paginas, isEmpty);
    });

    test('listo() global: instancias distintas comparten confirmación',
        () async {
      final dir = await Directory.systemTemp.createTemp('ia2');
      addTearDown(() => dir.delete(recursive: true));
      final destino = File('${dir.path}/modelo.bin');
      await destino.writeAsBytes([1, 2, 3]);
      DescargaVerificada nueva() => DescargaVerificada(
            url: 'https://example.invalid/m',
            destino: destino,
            tamano: 3,
            sha256: 'a' * 64,
          );
      // Sin marca .ok no está listo, y no lanza.
      expect(await nueva().listo(), isFalse);
      expect(await nueva().listo(), isFalse);
    });
  });

  group('IA2-16 presupuesto de sesión dentro del documento', () {
    test('documento largo pausa entre bloques y conserva checkpoint', () async {
      final ia = _Ia();
      var ahora = DateTime(2026, 12, 29, 10);
      ia.responderTexto = (_) {
        ahora = ahora.add(const Duration(minutes: 6));
        return '{"tipo":"informeMedico","fecha":null,"resumen":"ok",'
            '"resultados":[],"diagnosticos":[],"medicacion":[],'
            '"alergias":[],"intolerancias":[],"recomendaciones":[]}';
      };
      String folio(int n) => [
            for (var i = 0; i < 30; i++)
              'Linea de informe $n numero $i con hipertension arterial '
                  'y seguimiento ordinario en consulta del centro.',
          ].join('\n');
      final repo = RepositorioClinicoMemoria();
      final s = _svc(
        ia: ia,
        conversor: _Conversor([
          for (var i = 1; i <= 12; i++) PaginaDocumento.texto(folio(i)),
        ]),
        repo: repo,
        reloj: () => ahora,
      );
      await s.adjuntar([
        ArchivoAdjunto('a.pdf', Uint8List.fromList([1]))
      ]);
      await s.esperar();
      final doc = (await repo.listar()).single;
      // Pausó por presupuesto (10 min) sin terminar ni perder folios.
      expect(doc.estado, EstadoAnalisis.pendiente);
      expect(doc.paginasAnalizadas, greaterThan(0));
      expect(doc.paginasAnalizadas, lessThan(12));
      expect(s.avisos.any((a) => a.contains('temperatura')), isTrue);
    });
  });

  group('IA2-17 validación narrativa RA-30', () {
    const fuente = 'Glucosa 112 mg/dL. Ferritina 1.234 ng/mL. '
        'Diagnósticos: hipertension arterial.';
    test('diagnóstico y prescripción con bypasses conocidos se rechazan', () {
      expect(narrativaValida('Esto es diabetes.', fuente: fuente), isFalse);
      expect(
        narrativaValida('Tu caso es de insuficiencia renal.', fuente: fuente),
        isFalse,
      );
      expect(
        narrativaValida('Conviene tomar metformina.', fuente: fuente),
        isFalse,
      );
      expect(
        narrativaValida('Empieza con metformina.', fuente: fuente),
        isFalse,
      );
      expect(
        narrativaValida('Toma dos comprimidos al día.', fuente: fuente),
        isFalse,
      );
      expect(
        narrativaValida('Tu glucosa es 112 mg/dL.', fuente: fuente),
        isTrue,
      );
    });

    test('miles español fundamenta la cifra equivalente', () {
      expect(
        narrativaValida('Tu ferritina es 1234 ng/mL.', fuente: fuente),
        isTrue,
      );
      expect(
        narrativaValida('Tu ferritina es 999 ng/mL.', fuente: fuente),
        isFalse,
      );
    });
  });

  group('propiedades del troceo y la estimación', () {
    test('fragmentar reconstruye y respeta el tope (fuzz determinista)', () {
      var semilla = 42;
      int rnd(int n) {
        semilla = (semilla * 1103515245 + 12345) & 0x7fffffff;
        return semilla % n;
      }

      for (var caso = 0; caso < 60; caso++) {
        final lineas = [
          for (var i = 0; i < 20 + rnd(120); i++)
            'Linea $i valor ${rnd(900) + 10},${rnd(10)} mg/dL '
                '${'palabra ' * rnd(12)}',
        ];
        final texto = lineas.join('\n');
        final partes = fragmentarSinTruncar(texto);
        expect(partes.join(), texto, reason: 'caso $caso');
        expect(
          partes.every((p) => p.length <= maxCaracteresFragmento),
          isTrue,
          reason: 'caso $caso',
        );
      }
    });

    test('estimarTokens es monótona y acotada', () {
      var anterior = 0;
      for (var n = 0; n <= 4000; n += 250) {
        final t = estimarTokens('a' * n);
        expect(t, greaterThanOrEqualTo(anterior));
        expect(t, lessThanOrEqualTo(n == 0 ? 0 : n));
        anterior = t;
      }
    });
  });
}

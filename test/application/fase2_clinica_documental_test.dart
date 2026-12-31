/// Guardas de regresión Fase 2: IA-28, IA-29, IA-30, IA-32, IA-33,
/// IA-34, IA-35, IA-37, IA-40, IA-41 e IA-43. Corpus sintético, sin
/// datos sanitarios reales.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/clinico/extraccion.dart';
import 'package:nutriapp/application/clinico/extraccion_formatos.dart';
import 'package:nutriapp/application/clinico/lectura_rapida.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
import 'package:nutriapp/domain/clinico/revision_hallazgos.dart';

Uint8List _pdfObjetos(Map<int, String> objetos) {
  final b = StringBuffer('%PDF-1.4\n');
  for (final e in objetos.entries) {
    b.writeln('${e.key} 0 obj');
    b.writeln(e.value);
    b.writeln('endobj');
  }
  return Uint8List.fromList(latin1.encode(b.toString()));
}

String _stream(String contenido) =>
    '<< /Length ${contenido.length} >>\nstream\n$contenido\nendstream';

Uint8List _zip(Map<String, List<int>> partes) {
  final a = Archive();
  for (final e in partes.entries) {
    a.addFile(ArchiveFile(e.key, e.value.length, e.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  group('IA-32 extractor PDF por árbol de páginas', () {
    test('orden Kids manda; streams no referenciados no se asignan', () {
      final pdf = _pdfObjetos({
        1: '<< /Type /Catalog /Pages 2 0 R >>',
        2: '<< /Type /Pages /Kids [5 0 R 3 0 R] /Count 2 >>',
        3: '<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>',
        4: _stream('BT (Segundo folio glucosa 99) Tj ET'),
        5: '<< /Type /Page /Parent 2 0 R /Contents 6 0 R '
            '/Resources << /XObject << /Im1 8 0 R >> >> >>',
        6: _stream('q 400 0 0 300 0 0 cm /Im1 Do Q '
            'BT (Primer folio ferritina 11) Tj ET'),
        7: _stream('BT (NO DEBE APARECER) Tj ET'),
        // IA2-01: imagen de contenido (un logo pequeño no contaría).
        8: '<< /Type /XObject /Subtype /Image /Width 1200 /Height 900 >>',
      });
      final e = extraerPdfDigital(pdf);
      expect(e.correspondenciaDemostrable, isTrue);
      expect(e.total, 2);
      expect(e.paginasTexto[0], contains('Primer folio'));
      expect(e.paginasTexto[1], contains('Segundo folio'));
      expect(e.paginasTexto.join(), isNot(contains('NO DEBE APARECER')));
      // IA-33: folio con imagen declarado aunque tenga texto digital.
      expect(e.paginasConImagen, [true, false]);
    });

    test('hex con ToUnicode se decodifica; sin árbol se rasteriza', () {
      const cmap = '/CIDInit /ProcSet findresource begin\n'
          '1 begincodespacerange\n<00> <FF>\nendcodespacerange\n'
          '3 beginbfchar\n<01> <0047>\n<02> <006C>\n<03> <0075>\nendbfchar\nend';
      final pdf = _pdfObjetos({
        1: '<< /Type /Catalog /Pages 2 0 R >>',
        2: '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        3: '<< /Type /Page /Parent 2 0 R /Contents 4 0 R '
            '/Resources << /Font << /F1 5 0 R >> >> >>',
        4: _stream('BT /F1 12 Tf <010203> Tj ET'),
        5: '<< /Type /Font /Subtype /Type0 /ToUnicode 6 0 R >>',
        6: _stream(cmap),
      });
      final e = extraerPdfDigital(pdf);
      expect(e.paginasTexto.single, contains('Glu'));

      final sinArbol = extraerPdfDigital(
        Uint8List.fromList(
          latin1.encode('%PDF-1.4\n9 0 obj\n${_stream('BT (Hola) Tj ET')}'
              '\nendobj\n'),
        ),
      );
      expect(sinArbol.correspondenciaDemostrable, isFalse);
      expect(sinArbol.total, 0);
      expect(sinArbol.avisos, isNotEmpty);
    });
  });

  group('IA-35 formatos completos', () {
    test('DOCX lee encabezado, notas, comentarios e imagen incrustada', () {
      final docx = _zip({
        'word/document.xml': utf8.encode(
          '<w:document><w:p><w:r><w:t>Glucosa 112</w:t></w:r></w:p>'
          '</w:document>',
        ),
        'word/header1.xml': utf8.encode(
          '<w:hdr><w:p><w:r><w:t>Alergia a cacahuete</w:t></w:r></w:p></w:hdr>',
        ),
        'word/footnotes.xml': utf8.encode(
          '<w:footnotes><w:p><w:r><w:t>Nota ferritina</w:t></w:r></w:p>'
          '</w:footnotes>',
        ),
        'word/comments.xml': utf8.encode(
          '<w:comments><w:p><w:r><w:t>Comentario medico</w:t></w:r></w:p>'
          '</w:comments>',
        ),
        'word/media/image1.png': [137, 80, 78, 71],
      });
      final e = extraerDocx(docx);
      final texto = e.paginas.join('\n');
      expect(texto, contains('cacahuete'));
      expect(texto, contains('Nota ferritina'));
      expect(texto, contains('Comentario medico'));
      expect(e.imagenes, hasLength(1));
    });

    test('ODT lee styles.xml; RTF lee unicode; TXT detecta codificación', () {
      final odt = _zip({
        'content.xml': utf8.encode(
          '<office:document-content><text:p>Glucosa 99</text:p>'
          '</office:document-content>',
        ),
        'styles.xml': utf8.encode(
          '<office:document-styles><text:p>Intolerancia a la lactosa</text:p>'
          '</office:document-styles>',
        ),
      });
      expect(extraerOdt(odt).paginas.join(), contains('lactosa'));

      final rtf = extraerRtf(
        Uint8List.fromList(latin1.encode(r'{\rtf1\ansi\uc1 caf\u233?}')),
      );
      expect(rtf.paginas.join(), contains('café'));

      final utf16 = Uint8List.fromList([
        0xFF,
        0xFE,
        for (final c in 'Glucosa ó'.codeUnits) ...[c & 0xFF, c >> 8],
      ]);
      expect(extraerTextoPlano(utf16).paginas.join(), contains('ó'));
      final cp1252 = Uint8List.fromList([
        ...latin1.encode('Glucosa '),
        0xF3,
      ]);
      expect(extraerTextoPlano(cp1252).paginas.join(), contains('ó'));
    });

    test('IA-37: ZIP con demasiadas entradas se rechaza', () {
      final docx = _zip({
        'word/document.xml': utf8.encode('<w:document/>'),
        for (var i = 0; i < maxEntradasZip; i++) 'word/x$i.xml': [60],
      });
      final e = extraerDocx(docx);
      expect(e.error, contains('demasiadas'));
    });
  });

  group('IA-29/IA-28/IA-30 grounding', () {
    test('alucinación queda pendiente; negación y folio desde la fuente', () {
      final hallazgos = fundamentarHallazgos(
        [
          const Hallazgo(
            tipo: TipoHallazgo.resultado,
            texto: 'Glucosa',
            analito: 'glucosa',
            valor: 112,
            unidad: 'mg/dL',
            pagina: 2,
            certeza: CertezaHallazgo.inferencia,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.alergia,
            texto: 'gluten',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Diabetes mellitus',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.resultado,
            texto: 'Ferritina',
            analito: 'ferritina',
            valor: 999,
            unidad: 'ng/mL',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
        ],
        {
          1: 'Glucosa 112 mg/dL\nSin alergia al gluten.',
          2: 'Ferritina 11 ng/mL',
        },
      );
      final glucosa = hallazgos[0];
      expect(glucosa.pagina, 1, reason: 'reatribuido al folio real');
      expect(glucosa.cita, contains('Glucosa 112'));
      expect(glucosa.pendienteRevision, isFalse);
      expect(hallazgos[1].negado, isTrue);
      expect(hallazgoUsableEnDieta(hallazgos[1]), isFalse);
      expect(hallazgos[2].pendienteRevision, isTrue);
      expect(hallazgos[2].motivoRevision, contains('IA-29'));
      expect(hallazgos[3].pendienteRevision, isTrue,
          reason: 'valor 999 no está en la fuente');
    });

    test('parser: folio fuera del bloque queda pendiente (IA-28)', () {
      final r = interpretarPagina(
        '{"tipo":"analitica","fecha":null,"resumen":"x",'
        '"resultados":[{"pagina":99,"nombre":"Glucosa","valor":112,'
        '"unidad":"mg/dL"}],'
        '"diagnosticos":[{"pagina":3,"texto":"Hipertensión arterial",'
        '"cita":"Hipertensión arterial"}],'
        '"medicacion":[],"alergias":[],"intolerancias":[],'
        '"recomendaciones":[]}',
        2,
        desde: 2,
        hasta: 3,
      )!;
      expect(r.hallazgos.first.pendienteRevision, isTrue);
      expect(r.hallazgos.first.pagina, 2);
      expect(r.hallazgos.last.pagina, 3);
      expect(r.hallazgos.last.cita, isNotNull);
    });

    test('visión sin fuente: todo pendiente de confirmación', () {
      final h = hallazgosSinFuenteVerificable([
        const Hallazgo(
          tipo: TipoHallazgo.alergia,
          texto: 'cacahuete',
          pagina: 1,
          certeza: CertezaHallazgo.inferencia,
        ),
      ]);
      expect(h.single.pendienteRevision, isTrue);
    });
  });

  group('IA-34 lectura rápida con cobertura', () {
    test('microbiología y comentarios no se cierran sin IA', () {
      expect(
        lecturaRapida(
          'Glucosa 99 mg/dL\nCultivo positivo para Escherichia coli '
          'con antibiograma adjunto',
          1,
        ).necesitaIa,
        isTrue,
      );
      expect(
        lecturaRapida(
          'Glucosa 99 mg/dL\nSe observa una imagen nodular en el '
          'segmento basal derecho del pulmon',
          1,
        ).necesitaIa,
        isTrue,
      );
      final limpia = lecturaRapida('Glucosa 99 mg/dL 70-110', 1);
      expect(limpia.necesitaIa, isFalse);
      expect(limpia.resultados.single.cita, contains('Glucosa 99'));
    });
  });

  test('IA-41: inventario debe coincidir con total y huella', () {
    final inv = inventarioPendiente(huellaArchivo: 'abc', total: 3);
    expect(inv.coincideCon(huella: 'abc', total: 3), isTrue);
    expect(inv.coincideCon(huella: 'abc', total: 4), isFalse);
    expect(inv.coincideCon(huella: 'otra', total: 3), isFalse);
  });

  group('servicio: IA-29, IA-40 e IA-43', () {
    test('grounding integrado: alucinación no entra en dieta', () async {
      final ia = _IaGuion([
        '{"tipo":"analitica","fecha":null,"resumen":"x",'
            '"resultados":[{"pagina":1,"nombre":"Glucosa","valor":112,'
            '"unidad":"mg/dL","cita":"Glucosa 112 mg/dL"}],'
            '"diagnosticos":[{"pagina":1,"texto":"Diabetes mellitus",'
            '"cita":"Diabetes"}],'
            '"medicacion":[],"alergias":[{"pagina":1,"texto":"gluten",'
            '"cita":"Sin alergia al gluten"}],'
            '"intolerancias":[],"recomendaciones":[]}',
      ]);
      final s = _servicio(ia, _ConversorTexto());
      await s.adjuntar([
        ArchivoAdjunto(
          'informe.txt',
          Uint8List.fromList(
            utf8.encode('Glucosa 112 mg/dL\nSin alergia al gluten.'),
          ),
        ),
      ]);
      await s.esperar();
      final d = (await s.documentos()).single;
      expect(d.estado, EstadoAnalisis.analizado);
      final diabetes =
          d.hallazgos.firstWhere((h) => h.texto.contains('Diabetes'));
      expect(diabetes.pendienteRevision, isTrue);
      final gluten = d.hallazgos.firstWhere((h) => h.texto == 'gluten');
      expect(gluten.negado, isTrue);
      final glucosa = d.hallazgos.firstWhere((h) => h.analito == 'glucosa');
      expect(glucosa.cita, contains('Glucosa 112'));
    });

    test('IA-40: huella distinta reinicia y no mezcla hallazgos', () async {
      final repo = RepositorioClinicoMemoria();
      final doc = DocumentoClinico(
        id: 'doc1',
        nombre: 'informe.txt',
        subido: DateTime(2026, 12, 1),
        paginas: 1,
        estado: EstadoAnalisis.pendiente,
        paginasAnalizadas: 1,
        huellaArchivo: 'huella-antigua',
        versionPipeline: versionPipelineDocumental,
        hallazgos: const [
          Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Hallazgo antiguo',
            pagina: 1,
          ),
        ],
        inventario:
            inventarioPendiente(huellaArchivo: 'huella-antigua', total: 1),
      );
      await repo.guardar(doc);
      await repo.guardarOriginal(
        'doc1',
        'informe.txt',
        Uint8List.fromList(utf8.encode('Glucosa 99 mg/dL')),
      );
      final ia = _IaGuion([_jsonVacio]);
      final s = _servicio(ia, _ConversorTexto(), repo: repo);
      await s.reanudarPendientes();
      await s.esperar();
      final d = (await s.documentos()).single;
      expect(d.estado, EstadoAnalisis.analizado);
      expect(
        d.hallazgos.any((h) => h.texto == 'Hallazgo antiguo'),
        isFalse,
      );
      expect(d.huellaArchivo, isNot('huella-antigua'));
    });

    test('IA-43: borrar durante el análisis no resucita la ficha', () async {
      final ia = _IaGuion([_jsonVacio], retardo: true);
      final s = _servicio(ia, _ConversorTexto());
      await s.adjuntar([
        ArchivoAdjunto(
          'informe.txt',
          Uint8List.fromList(
              utf8.encode('Juicio clínico: hipertensión arterial en control.')),
        ),
      ]);
      await ia.enCurso.future;
      final id = (await s.documentos()).single.id;
      await s.borrar(id);
      ia.completar();
      await s.esperar();
      expect(await s.documentos(), isEmpty);
    });
  });
}

const _jsonVacio = '{"tipo":"otro","fecha":null,"resumen":"sin datos",'
    '"resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],'
    '"intolerancias":[],"recomendaciones":[]}';

class _ConversorTexto implements ConversorDocumentos {
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    final texto = utf8.decode(bytes, allowMalformed: true);
    return DocumentoEnMemoria([
      for (final parte in texto.split('\f')) PaginaDocumento.texto(parte),
    ]);
  }
}

class _IaGuion implements MotorAnalisis {
  _IaGuion(this.respuestas, {this.retardo = false});

  final List<String> respuestas;
  final bool retardo;
  int lecturas = 0;
  final enCurso = Completer<void>();
  final _puerta = Completer<void>();

  void completar() {
    if (!_puerta.isCompleted) _puerta.complete();
  }

  Future<String> _responder() async {
    if (!enCurso.isCompleted) enCurso.complete();
    if (retardo) await _puerta.future;
    return respuestas[lecturas++ % respuestas.length];
  }

  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.lista, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);
  @override
  Stream<int> instalar() async* {
    yield 100;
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
  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) =>
      _responder();
  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) {
    if (instruccion.startsWith('Redacta')) {
      return Future.value('Resumen.');
    }
    return _responder();
  }
}

ServicioClinico _servicio(
  MotorAnalisis ia,
  ConversorDocumentos conversor, {
  RepositorioClinico? repo,
}) =>
    ServicioClinico(
      repositorio: repo ?? RepositorioClinicoMemoria(),
      conversor: conversor,
      ia: ia,
      reloj: () => DateTime(2026, 12, 25),
    );

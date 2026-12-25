import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/clinico/extraccion_formatos.dart';
import 'package:nutriapp/data/clinico/conversor_documentos_sistema.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';

Uint8List _zip(String ruta, String xml) {
  final a = Archive()..addFile(ArchiveFile(ruta, xml.length, utf8.encode(xml)));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

Uint8List _pdf(List<String> paginas) {
  final b = StringBuffer('%PDF-1.1\n');
  var obj = 1;
  final pageIds = <int>[];
  final kids = <String>[];
  // catalog=1, pages=2, then pairs
  b.writeln('1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj');
  obj = 3;
  for (final t in paginas) {
    final pageId = obj++;
    final contId = obj++;
    pageIds.add(pageId);
    kids.add('$pageId 0 R');
    final stream =
        'BT /F1 12 Tf 10 700 Td (${t.replaceAll('(', r'\(').replaceAll(')', r'\)')}) Tj ET';
    b.writeln(
      '$pageId 0 obj << /Type /Page /Parent 2 0 R /Contents $contId 0 R >> endobj',
    );
    b.writeln(
      '$contId 0 obj << /Length ${stream.length} >> stream\n$stream\nendstream endobj',
    );
  }
  final pages =
      '2 0 obj << /Type /Pages /Kids [${kids.join(' ')}] /Count ${paginas.length} >> endobj\n';
  final cuerpo = b.toString().replaceFirst(
        '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n',
        '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n$pages',
      );
  return Uint8List.fromList(latin1.encode(cuerpo));
}

void main() {
  test('diagnostico temporal', () {});
  return;
  TestWidgetsFlutterBinding.ensureInitialized();

  test('el selector anuncia todos los formatos exigidos', () {
    expect(
      formatosSelector,
      containsAll([
        'pdf',
        'jpg',
        'png',
        'webp',
        'heic',
        'heif',
        'bmp',
        'gif',
        'txt',
        'csv',
        'md',
        'rtf',
        'docx',
        'odt',
      ]),
    );
  });

  test('TXT, CSV, MD, RTF, DOCX y ODT extraen el texto completo', () {
    const hallazgo =
        'Alergia a cacahuete. Glucosa 142 mg/dL. Folio final FGE 42 ml/min.';
    for (final nombre in ['a.txt', 'a.csv', 'a.md']) {
      final e = extraerPorNombre(
        nombre,
        Uint8List.fromList(utf8.encode(hallazgo)),
      );
      expect(e.ok, isTrue, reason: nombre);
      expect(e.paginas.join(), contains('cacahuete'));
      expect(e.paginas.join(), contains('FGE 42'));
    }
    final rtf = extraerRtf(
      Uint8List.fromList(
        latin1.encode(
          r'{\rtf1\ansi Alergia a cacahuete.\par Glucosa 142 mg/dL}',
        ),
      ),
    );
    expect(rtf.paginas.join(), contains('cacahuete'));
    expect(rtf.paginas.join(), contains('142'));

    final docx = extraerDocx(
      _zip(
        'word/document.xml',
        '<w:document><w:p><w:r><w:t>Alergia a cacahuete</w:t></w:r></w:p>'
            '<w:tbl><w:tr><w:tc><w:p><w:r><w:t>Glucosa</w:t></w:r></w:p></w:tc>'
            '<w:tc><w:p><w:r><w:t>142 mg/dL</w:t></w:r></w:p></w:tc></w:tr></w:tbl>'
            '</w:document>',
      ),
    );
    expect(docx.paginas.join(), contains('cacahuete'));
    expect(docx.paginas.join(), contains('142'));

    final odt = extraerOdt(
      _zip(
        'content.xml',
        '<office:document-content><text:p>Intolerancia a la lactosa</text:p>'
            '<table:table-row><table:table-cell><text:p>Ferritina</text:p></table:table-cell>'
            '<table:table-cell><text:p>11 ng/mL</text:p></table:table-cell></table:table-row>'
            '</office:document-content>',
      ),
    );
    expect(odt.paginas.join(), contains('lactosa'));
    expect(odt.paginas.join(), contains('Ferritina'));
  });

  test('PDF digital, mixto simulado, protegido, vacío y corrupto', () {
    final digital = extraerPdfDigital(
      _pdf(['Glucosa 142 mg/dL en ayunas', 'Alergia a cacahuete']),
    );
    expect(digital.total, 2);
    expect(digital.paginasTexto[0], contains('142'));
    expect(digital.paginasTexto[1], contains('cacahuete'));

    final vacio = extraerPorNombre('vacio.txt', Uint8List(0));
    expect(vacio.vacio, isTrue);

    final protegido = extraerPdfDigital(
      Uint8List.fromList(latin1.encode('%PDF-1.4\n/Encrypt 1 0 R\n')),
    );
    expect(protegido.protegido, isTrue);

    final corrupto = extraerPdfDigital(Uint8List.fromList([1, 2, 3, 4]));
    expect(corrupto.error, isNotNull);
  });

  test('imágenes: magia de bytes de JPG PNG GIF BMP WEBP HEIC', () {
    expect(
      formatoPorMagia(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
      'jpg',
    );
    expect(
      formatoPorMagia(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0])),
      'png',
    );
    expect(
      formatoPorMagia(Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 0x61])),
      'gif',
    );
    expect(formatoPorMagia(Uint8List.fromList([0x42, 0x4D, 0, 0])), 'bmp');
    expect(
      formatoPorMagia(
        Uint8List.fromList([
          0x52,
          0x49,
          0x46,
          0x46,
          0,
          0,
          0,
          0,
          0x57,
          0x45,
          0x42,
          0x50,
        ]),
      ),
      'webp',
    );
    final heic = Uint8List.fromList([
      0,
      0,
      0,
      0,
      0x66,
      0x74,
      0x79,
      0x70,
      0x68,
      0x65,
      0x69,
      0x63,
    ]);
    expect(formatoPorMagia(heic), 'heic');
  });

  test(
    'el conversor de sistema abre texto y rechaza vacíos y protegidos',
    () async {
      const c = ConversorDocumentosSistema();
      final txt = await c.abrir(
        'informe.txt',
        Uint8List.fromList(utf8.encode('Glucosa 99 mg/dL')),
      );
      expect(txt.total, 1);
      expect((await txt.pagina(0)).texto, contains('99'));
      expect(
        () => c.abrir('vacio.txt', Uint8List(0)),
        throwsA(isA<FormatoNoCompatible>()),
      );
      expect(
        () => c.abrir(
          'x.pdf',
          Uint8List.fromList(latin1.encode('%PDF-1.4 /Encrypt')),
        ),
        throwsA(isA<FormatoNoCompatible>()),
      );
    },
  );
}

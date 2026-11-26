import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:printing/printing.dart';

import '../../application/clinico/servicio_clinico.dart';

/// Convierte cada documento en TODAS sus páginas: PDF rasterizado folio a
/// folio, imágenes normalizadas a PNG, Word/ODT y texto en bloques.
class ConversorDocumentosSistema implements ConversorDocumentos {
  const ConversorDocumentosSistema();

  static const _maxLado = 1600;
  static const _bloque = 6000;

  @override
  Future<List<PaginaDocumento>> paginas(String nombre, Uint8List bytes) async {
    final ext = nombre.contains('.') ? nombre.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'pdf':
        final paginas = <PaginaDocumento>[];
        await for (final p in Printing.raster(bytes, dpi: 144)) {
          paginas.add(PaginaDocumento.imagen(await p.toPng()));
        }
        return paginas;
      case 'jpg' || 'jpeg' || 'png' || 'webp' || 'bmp' || 'gif' || 'heic' || 'heif':
        return [PaginaDocumento.imagen(await _png(bytes))];
      case 'txt' || 'csv' || 'md' || 'rtf':
        return _texto(utf8.decode(bytes, allowMalformed: true));
      case 'docx':
        return _texto(_xmlATexto(_entrada(bytes, 'word/document.xml'), 'w:p'));
      case 'odt':
        return _texto(_xmlATexto(_entrada(bytes, 'content.xml'), 'text:p'));
      default:
        throw FormatoNoCompatible('El formato .$ext no es compatible. Adjunta PDF, '
            'fotos o imágenes, Word (.docx), ODT o texto.');
    }
  }

  Future<Uint8List> _png(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      var frame = (await codec.getNextFrame()).image;
      final lado = frame.width > frame.height ? frame.width : frame.height;
      if (lado > _maxLado) {
        final f = _maxLado / lado;
        final c2 = await ui.instantiateImageCodec(bytes,
            targetWidth: (frame.width * f).round(), targetHeight: (frame.height * f).round());
        frame = (await c2.getNextFrame()).image;
      }
      final data = await frame.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatoNoCompatible('No se pudo leer la imagen.');
      return data.buffer.asUint8List();
    } on FormatoNoCompatible {
      rethrow;
    } on Object {
      throw const FormatoNoCompatible('No se pudo abrir la imagen (formato no admitido '
          'por el dispositivo). Prueba con JPG o PNG.');
    }
  }

  String _entrada(Uint8List zip, String ruta) {
    try {
      final a = ZipDecoder().decodeBytes(zip);
      final f = a.findFile(ruta);
      if (f == null) throw const FormatoNoCompatible('El documento está vacío o dañado.');
      return utf8.decode(List<int>.from(f.content as List), allowMalformed: true);
    } on FormatoNoCompatible {
      rethrow;
    } on Object {
      throw const FormatoNoCompatible('No se pudo abrir el documento (¿está dañado?).');
    }
  }

  static String _xmlATexto(String xml, String parrafo) => xml
      .replaceAll(RegExp('</$parrafo>'), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');

  static List<PaginaDocumento> _texto(String t) {
    final limpio = t.trim();
    if (limpio.isEmpty) return const [];
    return [
      for (var i = 0; i < limpio.length; i += _bloque)
        PaginaDocumento.texto(
            limpio.substring(i, i + _bloque > limpio.length ? limpio.length : i + _bloque)),
    ];
  }
}

import 'dart:convert';
import 'dart:isolate';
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
  // ~1.400 tokens por bloque: cabe con holgura en el contexto de Gemma.
  static const _bloque = 4000;

  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    final ext = nombre.contains('.') ? nombre.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'pdf':
        return _Pdf.abrir(bytes);
      case 'jpg' || 'jpeg' || 'png' || 'webp' || 'bmp' || 'gif' || 'heic' || 'heif':
        return DocumentoEnMemoria([PaginaDocumento.imagen(await _png(bytes))]);
      // Descompresión y extracción de texto en otro isolate: un Word grande
      // no congela la interfaz mientras se adjunta.
      case 'txt' || 'csv' || 'md' || 'rtf':
        return DocumentoEnMemoria(await _aislado(() => _texto(utf8.decode(bytes, allowMalformed: true))));
      case 'docx':
        return DocumentoEnMemoria(
            await _aislado(() => _texto(_xmlATexto(_entrada(bytes, 'word/document.xml'), 'w:p'))));
      case 'odt':
        return DocumentoEnMemoria(await _aislado(() => _texto(_xmlATexto(_entrada(bytes, 'content.xml'), 'text:p'))));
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

  /// Ejecuta [trabajo] en otro isolate; los errores de formato se propagan
  /// igual y, si el isolate no estuviera disponible, se hace en línea.
  static Future<List<PaginaDocumento>> _aislado(List<PaginaDocumento> Function() trabajo) async {
    try {
      return await Isolate.run(trabajo);
    } on FormatoNoCompatible {
      rethrow;
    } on Object {
      return trabajo();
    }
  }

  static String _entrada(Uint8List zip, String ruta) {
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

/// PDF: cuenta sus folios y rasteriza cada uno solo cuando la IA lo lee.
class _Pdf implements DocumentoAbierto {
  _Pdf(this._bytes, this.total);

  final Uint8List _bytes;
  @override
  final int total;

  static Future<_Pdf> abrir(Uint8List bytes) async {
    var n = 0;
    try {
      await for (final _ in Printing.raster(bytes, dpi: 2)) {
        n++;
      }
    } on Object {
      throw const FormatoNoCompatible('No se pudo abrir el PDF (¿está protegido con '
          'contraseña o dañado?).');
    }
    return _Pdf(bytes, n);
  }

  @override
  Future<PaginaDocumento> pagina(int indice) async {
    final r = await Printing.raster(_bytes, pages: [indice], dpi: 144).first;
    return PaginaDocumento.imagen(await r.toPng());
  }
}

import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:printing/printing.dart';

import '../../application/clinico/extraccion_formatos.dart';
import '../../application/clinico/servicio_clinico.dart';

/// Convierte cada documento en TODAS sus páginas: PDF digital (texto) o
/// rasterizado folio a folio, imágenes normalizadas a PNG, Word/ODT y texto.
class ConversorDocumentosSistema implements ConversorDocumentos {
  const ConversorDocumentosSistema();

  static const _maxLado = 1600;

  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const FormatoNoCompatible('El archivo está vacío.');
    }
    final ext = extensionDe(nombre);
    final magia = formatoPorMagia(bytes);
    final fmt = magia == 'zip'
        ? (ext == 'odt' ? 'odt' : (ext == 'docx' ? 'docx' : ext))
        : (magia ?? ext);

    switch (fmt) {
      case 'pdf':
        return _Pdf.abrir(bytes);
      case 'jpg' ||
            'jpeg' ||
            'png' ||
            'webp' ||
            'bmp' ||
            'gif' ||
            'heic' ||
            'heif':
        final rot = (fmt == 'jpg' || fmt == 'jpeg')
            ? gradosDeOrientacion(orientacionJpeg(bytes))
            : 0;
        return DocumentoEnMemoria([
          PaginaDocumento.imagen(await _png(bytes, rotacion: rot)),
        ]);
      case 'txt' || 'csv' || 'md' || 'rtf' || 'docx' || 'odt':
        return DocumentoEnMemoria(
          await _aislado(() => _paginasTexto(nombre, bytes)),
        );
      default:
        throw FormatoNoCompatible(
          'El formato .$ext no es compatible. Adjunta PDF, '
          'fotos o imágenes, Word (.docx), ODT o texto.',
        );
    }
  }

  static List<PaginaDocumento> _paginasTexto(String nombre, Uint8List bytes) {
    final e = extraerPorNombre(nombre, bytes);
    if (e.protegido) {
      throw FormatoNoCompatible(
        e.error ?? 'El documento está protegido con contraseña.',
      );
    }
    if (e.error != null && e.paginas.isEmpty) {
      throw FormatoNoCompatible(e.error!);
    }
    if (e.paginas.isEmpty) {
      throw const FormatoNoCompatible(
        'El documento no contiene texto legible.',
      );
    }
    return [for (final p in e.paginas) PaginaDocumento.texto(p)];
  }

  Future<Uint8List> _png(Uint8List bytes, {int rotacion = 0}) async {
    ui.Codec? codec;
    ui.Image? image;
    ui.Image? rotada;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _maxLado,
        targetHeight: _maxLado,
        allowUpscaling: false,
      );
      image = (await codec.getNextFrame()).image;
      if (rotacion != 0) {
        rotada = await _rotar(image, rotacion);
      }
      final fuente = rotada ?? image;
      final data = await fuente.toByteData(format: ui.ImageByteFormat.png);
      if (data == null)
        throw const FormatoNoCompatible('No se pudo leer la imagen.');
      return data.buffer.asUint8List();
    } on FormatoNoCompatible {
      rethrow;
    } on Object {
      throw const FormatoNoCompatible(
        'No se pudo abrir la imagen (formato no admitido '
        'por el dispositivo). Prueba con JPG o PNG.',
      );
    } finally {
      rotada?.dispose();
      image?.dispose();
      codec?.dispose();
    }
  }

  Future<ui.Image> _rotar(ui.Image src, int grados) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final w = src.width.toDouble();
    final h = src.height.toDouble();
    if (grados == 90) {
      canvas.translate(h, 0);
      canvas.rotate(1.5707963267948966);
    } else if (grados == 180) {
      canvas.translate(w, h);
      canvas.rotate(3.141592653589793);
    } else if (grados == 270) {
      canvas.translate(0, w);
      canvas.rotate(-1.5707963267948966);
    }
    canvas.drawImage(src, ui.Offset.zero, ui.Paint());
    final pic = recorder.endRecording();
    final outW = (grados == 90 || grados == 270) ? src.height : src.width;
    final outH = (grados == 90 || grados == 270) ? src.width : src.height;
    return pic.toImage(outW, outH);
  }

  static Future<List<PaginaDocumento>> _aislado(
    List<PaginaDocumento> Function() trabajo,
  ) async {
    if (kIsWeb) return trabajo();
    try {
      return await Isolate.run(trabajo);
    } on FormatoNoCompatible {
      rethrow;
    } on Object catch (e) {
      throw FormatoNoCompatible(
        'No se pudo procesar el documento en segundo plano: $e',
      );
    }
  }
}

/// PDF: texto digital por folio si existe; si no, rasterizado para OCR/IA.
class _Pdf implements DocumentoAbierto {
  _Pdf(this._bytes, this._textos, this.total);

  final Uint8List _bytes;
  final List<String> _textos;
  @override
  final int total;

  static Future<_Pdf> abrir(Uint8List bytes) async {
    final digital = kIsWeb
        ? extraerPdfDigital(bytes)
        : await Isolate.run(() => extraerPdfDigital(bytes));
    if (digital.protegido) {
      throw FormatoNoCompatible(
        digital.error ?? 'El PDF está protegido con contraseña.',
      );
    }
    if (digital.error != null && digital.total == 0) {
      throw FormatoNoCompatible(digital.error!);
    }
    var n = digital.total;
    if (n == 0) {
      try {
        await for (final _ in Printing.raster(bytes, dpi: 2)) {
          n++;
        }
      } on Object {
        throw const FormatoNoCompatible(
          'No se pudo abrir el PDF (¿está protegido con '
          'contraseña o dañado?).',
        );
      }
    }
    if (n == 0) {
      throw const FormatoNoCompatible('El PDF no tiene páginas legibles.');
    }
    final textos = digital.paginasTexto.length == n
        ? digital.paginasTexto
        : [
            ...digital.paginasTexto,
            ...List.filled(n - digital.paginasTexto.length, ''),
          ];
    return _Pdf(bytes, textos, n);
  }

  @override
  Future<PaginaDocumento> pagina(int indice) async {
    final directo = indice < _textos.length ? _textos[indice].trim() : '';
    if (directo.length >= 40) {
      return PaginaDocumento.texto(directo);
    }
    try {
      final r = await Printing.raster(_bytes, pages: [indice], dpi: 144).first;
      return PaginaDocumento.imagen(await r.toPng());
    } on Object {
      if (directo.isNotEmpty) return PaginaDocumento.texto(directo);
      throw FormatoNoCompatible(
        'No se pudo rasterizar el folio ${indice + 1} del PDF.',
      );
    }
  }
}

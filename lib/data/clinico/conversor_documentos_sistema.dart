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
        final extraccion = await _aisladoExtraccion(nombre, bytes);
        final paginas = <PaginaDocumento>[
          for (final texto in extraccion.paginas)
            PaginaDocumento.texto(texto),
        ];
        // IA-35: imágenes incrustadas como folios imagen procesables.
        for (final imagen in extraccion.imagenes) {
          try {
            paginas.add(PaginaDocumento.imagen(await _png(imagen)));
          } on Object {
            paginas.add(
              const PaginaDocumento.texto(
                '[Aviso de extracción] Una imagen incrustada no se pudo '
                'abrir en este dispositivo y no se ha analizado.',
              ),
            );
          }
        }
        for (final aviso in extraccion.avisos) {
          paginas.add(
            PaginaDocumento.texto('[Aviso de extracción] $aviso'),
          );
        }
        if (paginas.isEmpty) {
          throw const FormatoNoCompatible(
            'El documento no contiene texto legible.',
          );
        }
        if (paginas.length > maxPaginasDocumento) {
          throw const FormatoNoCompatible(
            'El documento supera el máximo de folios. '
            'Divide el documento para analizarlo.',
          );
        }
        return DocumentoEnMemoria(paginas);
      default:
        throw FormatoNoCompatible(
          'El formato .$ext no es compatible. Adjunta PDF, '
          'fotos o imágenes, Word (.docx), ODT o texto.',
        );
    }
  }

  static Future<ExtraccionFormato> _aisladoExtraccion(
    String nombre,
    Uint8List bytes,
  ) async {
    ExtraccionFormato trabajo() {
      final e = extraerPorNombre(nombre, bytes);
      if (e.protegido) {
        throw FormatoNoCompatible(
          e.error ?? 'El documento está protegido con contraseña.',
        );
      }
      if (e.error != null && e.paginas.isEmpty && e.imagenes.isEmpty) {
        throw FormatoNoCompatible(e.error!);
      }
      return e;
    }

    if (kIsWeb) return trabajo();
    try {
      return await Isolate.run(trabajo);
    } on FormatoNoCompatible {
      rethrow;
    } on Object {
      throw const FormatoNoCompatible(
        'No se pudo procesar el documento en segundo plano.',
      );
    }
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

}

/// PDF: texto digital por folio solo si la correspondencia es demostrable
/// (IA-32); folio con imagen también se rasteriza (IA-33); sin
/// correspondencia, rasterizado folio a folio para OCR/visión.
class _Pdf implements DocumentoAbierto {
  _Pdf(this._bytes, this._textos, this._conImagen, this.total);

  final Uint8List _bytes;
  final List<String> _textos;
  final List<bool> _conImagen;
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
    var n = digital.correspondenciaDemostrable ? digital.total : 0;
    if (n == 0) {
      try {
        await for (final _ in Printing.raster(bytes, dpi: 2)) {
          n++;
          if (n > maxPaginasDocumento) {
            throw const FormatoNoCompatible(
              'El PDF supera el máximo de folios. '
              'Divide el documento para analizarlo.',
            );
          }
        }
      } on FormatoNoCompatible {
        rethrow;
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
    if (n > maxPaginasDocumento) {
      throw const FormatoNoCompatible(
        'El PDF supera el máximo de folios. Divide el documento.',
      );
    }
    final textos = digital.correspondenciaDemostrable
        ? digital.paginasTexto
        : List<String>.filled(n, '');
    final conImagen = digital.correspondenciaDemostrable &&
            digital.paginasConImagen.length == n
        ? digital.paginasConImagen
        : List<bool>.filled(n, true);
    return _Pdf(bytes, textos, conImagen, n);
  }

  @override
  Future<PaginaDocumento> pagina(int indice) async {
    final directo = indice < _textos.length ? _textos[indice].trim() : '';
    final necesitaImagen =
        directo.length < 40 ||
        (indice < _conImagen.length && _conImagen[indice]);
    if (!necesitaImagen) {
      return PaginaDocumento.texto(directo);
    }
    try {
      final r = await Printing.raster(_bytes, pages: [indice], dpi: 144).first;
      final png = await r.toPng();
      // IA-33: texto digital e imagen del mismo folio, ambos.
      return directo.isEmpty
          ? PaginaDocumento.imagen(png)
          : PaginaDocumento.mixta(directo, png);
    } on Object {
      // Nunca dar por analizado el contenido gráfico en silencio.
      throw FormatoNoCompatible(
        'No se pudo rasterizar el folio ${indice + 1} del PDF.',
      );
    }
  }
}

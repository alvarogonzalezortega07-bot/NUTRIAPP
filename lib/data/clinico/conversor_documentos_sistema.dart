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

  /// IA-39: lado mayor adaptativo (antes 1600) y teselas con solape
  /// para letra pequeña/tablas densas. Pendiente medición física.
  static const _maxLado = 2400;
  static const _ladoTesela = 1600;
  static const _solapeTesela = 200;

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
        try {
          // IA-36: GIF con todos sus fotogramas (tope 10), no solo el 1º.
          // IA-39: imagen grande troceada en teselas con solape.
          if (fmt == 'gif') {
            final (imagenes, fotogramas) = await _pngsGif(bytes);
            return DocumentoEnMemoria([
              for (final png in imagenes) PaginaDocumento.imagen(png),
              // IA2-12/RA-44: truncado declarado, sin inferencia.
              if (fotogramas > imagenes.length)
                PaginaDocumento.aviso(
                  'El GIF trae $fotogramas fotogramas; se procesaron '
                  'los ${imagenes.length} primeros y el resto no se '
                  'analizó.',
                ),
            ]);
          }
          final imagenes = await _pngsConTeselas(bytes, rotacion: rot);
          return DocumentoEnMemoria([
            for (final png in imagenes) PaginaDocumento.imagen(png),
          ]);
        } on FormatoNoCompatible {
          if (fmt == 'heic' || fmt == 'heif') {
            // IA-36: sin códec HEIC en este dispositivo no se finge
            // lectura: error explícito con alternativa. La matriz por
            // fabricante queda pendiente física documentada.
            throw const FormatoNoCompatible(
              'Este dispositivo no puede abrir fotos HEIC/HEIF. '
              'Conviértela a JPG o PNG y vuelve a adjuntarla.',
            );
          }
          rethrow;
        }
      case 'txt' || 'csv' || 'md' || 'rtf' || 'docx' || 'odt':
        final extraccion = await _aisladoExtraccion(nombre, bytes);
        final paginas = <PaginaDocumento>[
          for (final texto in extraccion.paginas) PaginaDocumento.texto(texto),
        ];
        // IA-35: imágenes incrustadas como folios imagen procesables.
        for (final imagen in extraccion.imagenes) {
          try {
            paginas.add(PaginaDocumento.imagen(await _png(imagen)));
          } on Object {
            paginas.add(
              const PaginaDocumento.aviso(
                'Una imagen incrustada no se pudo abrir en este '
                'dispositivo y no se ha analizado.',
              ),
            );
          }
        }
        for (final aviso in extraccion.avisos) {
          // IA2-12: aviso del conversor; se registra sin inferencia.
          paginas.add(PaginaDocumento.aviso(aviso));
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
      if (data == null) {
        throw const FormatoNoCompatible('No se pudo leer la imagen.');
      }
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

  Future<(List<Uint8List>, int)> _pngsGif(Uint8List bytes) async {
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _maxLado,
        targetHeight: _maxLado,
        allowUpscaling: false,
      );
      final salida = <Uint8List>[];
      final total = codec.frameCount.clamp(1, 10);
      for (var i = 0; i < total; i++) {
        final frame = await codec.getNextFrame();
        final data =
            await frame.image.toByteData(format: ui.ImageByteFormat.png);
        frame.image.dispose();
        if (data != null) salida.add(data.buffer.asUint8List());
      }
      if (salida.isEmpty) {
        throw const FormatoNoCompatible('No se pudo leer la imagen.');
      }
      return (salida, codec.frameCount);
    } on FormatoNoCompatible {
      rethrow;
    } on Object {
      throw const FormatoNoCompatible('No se pudo leer la imagen.');
    } finally {
      codec?.dispose();
    }
  }

  /// IA-39: si la imagen supera el lado de tesela, se trocea con solape
  /// para que OCR/visión lean letra pequeña; si no, una sola imagen.
  Future<List<Uint8List>> _pngsConTeselas(
    Uint8List bytes, {
    int rotacion = 0,
  }) async {
    ui.Codec? codec;
    ui.Image? image;
    ui.Image? rotada;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 3200,
        targetHeight: 3200,
        allowUpscaling: false,
      );
      image = (await codec.getNextFrame()).image;
      if (rotacion != 0) rotada = await _rotar(image, rotacion);
      final fuente = rotada ?? image;
      final teselas = teselasDe(fuente.width, fuente.height);
      if (teselas.length <= 1) {
        final data = await fuente.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) {
          throw const FormatoNoCompatible('No se pudo leer la imagen.');
        }
        return [data.buffer.asUint8List()];
      }
      final salida = <Uint8List>[];
      for (final (x, y, w, h) in teselas) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.drawImageRect(
          fuente,
          ui.Rect.fromLTWH(
              x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
          ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
          ui.Paint(),
        );
        final pic = recorder.endRecording();
        final recorte = await pic.toImage(w, h);
        final data = await recorte.toByteData(format: ui.ImageByteFormat.png);
        recorte.dispose();
        if (data != null) salida.add(data.buffer.asUint8List());
      }
      return salida;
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

  /// Geometría de teselas IA-39 (pura y comprobable con fixtures).
  static List<(int, int, int, int)> teselasDe(int ancho, int alto) {
    if (ancho <= _ladoTesela && alto <= _ladoTesela) {
      return [(0, 0, ancho, alto)];
    }
    final paso = _ladoTesela - _solapeTesela;
    final salida = <(int, int, int, int)>[];
    for (var y = 0; y < alto; y += paso) {
      for (var x = 0; x < ancho; x += paso) {
        final w = (ancho - x).clamp(0, _ladoTesela);
        final h = (alto - y).clamp(0, _ladoTesela);
        salida.add((x, y, w, h));
        if (x + w >= ancho) break;
      }
      if (y + _ladoTesela >= alto) break;
    }
    return salida;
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
    final necesitaImagen = directo.length < 40 ||
        (indice < _conImagen.length && _conImagen[indice]);
    if (!necesitaImagen) {
      return PaginaDocumento.texto(directo);
    }
    try {
      final r = await Printing.raster(_bytes, pages: [indice], dpi: 200)
          .first; // IA-39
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

import 'dart:typed_data';

import 'package:printing/printing.dart';

import '../../application/informes/exportador_pdf.dart';

/// Usa el visor/impresión del sistema y la hoja de compartir de Android
/// (guardar en Archivos, Drive, enviar...).
class ExportadorPdfSistema implements ExportadorPdf {
  const ExportadorPdfSistema();

  @override
  Future<void> ver(Uint8List bytes, String nombre) =>
      Printing.layoutPdf(onLayout: (_) async => bytes, name: nombre);

  @override
  Future<void> compartir(Uint8List bytes, String nombre) =>
      Printing.sharePdf(bytes: bytes, filename: nombre);
}

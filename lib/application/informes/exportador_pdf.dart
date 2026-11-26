import 'dart:typed_data';

/// Salida de un PDF hacia el sistema (ver, imprimir, guardar o compartir).
abstract interface class ExportadorPdf {
  Future<void> ver(Uint8List bytes, String nombre);
  Future<void> compartir(Uint8List bytes, String nombre);
}

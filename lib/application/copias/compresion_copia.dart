import 'dart:typed_data';

import 'package:archive/archive.dart';

/// PERF2-02/03/04: compresión de paquetes de copia.
///
/// Los paquetes son JSON con documentos repetitivos y adjuntos en
/// base64: sin comprimir, cada instantánea diaria, copia manual y
/// subida a Drive movía y guardaba varias veces el tamaño útil, y la
/// retención conservaba hasta 42 copias completas. Se comprime con
/// gzip (puro Dart, también en web) solo si compensa; el prefijo
/// `NGZ1` distingue el paquete comprimido del JSON en claro de las
/// versiones anteriores, que se sigue leyendo igual.
const _magia = [0x4E, 0x47, 0x5A, 0x31]; // «NGZ1»

/// Cota al descomprimir (anti bomba gzip en copias de terceros).
const maxBytesPaqueteDescomprimido = 512 * 1024 * 1024;

bool esPaqueteComprimido(List<int> bytes) =>
    bytes.length > _magia.length &&
    bytes[0] == _magia[0] &&
    bytes[1] == _magia[1] &&
    bytes[2] == _magia[2] &&
    bytes[3] == _magia[3];

/// Devuelve el paquete comprimido con prefijo, o el original si gzip
/// no reduce (adjuntos ya comprimidos: PDF/fotos).
Uint8List comprimirPaquete(List<int> claro) {
  if (claro.length < 1024) return Uint8List.fromList(claro);
  final gz = const GZipEncoder().encodeBytes(claro, level: 6);
  if (gz.length + _magia.length >= claro.length) {
    return Uint8List.fromList(claro);
  }
  return Uint8List.fromList([..._magia, ...gz]);
}

/// Inverso de [comprimirPaquete]; sin prefijo devuelve los bytes tal
/// cual (paquetes de versiones anteriores).
Uint8List descomprimirPaquete(List<int> bytes) {
  if (!esPaqueteComprimido(bytes)) return Uint8List.fromList(bytes);
  return const GZipDecoder().decodeBytes(
    bytes.sublist(_magia.length),
    verify: true,
    maxOutputSize: maxBytesPaqueteDescomprimido,
  );
}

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
///
/// RA3-SEG-20: la compresión se SEÑALIZA en el sobre exterior
/// (`compresion: gzip-ngz1`) y en el `formato` del paquete (3 si va
/// comprimido). Antes el formato seguía siendo 2 y una versión
/// anterior intentaba parsear `NGZ1…` como JSON, fallando con un
/// error genérico en vez de «actualiza la aplicación». Los sobres
/// sin señal (legado) se siguen leyendo por el prefijo.
const _magia = [0x4E, 0x47, 0x5A, 0x31]; // «NGZ1»

/// Señal exterior de compresión en sobres de copia/Drive.
const senalCompresionGzip = 'gzip-ngz1';

/// RA3-SEG-18: cotas coherentes y previas a cualquier asignación
/// grande. El paquete descomprimido no puede superar el archivo
/// máximo admitido; descomprimir 512 MiB y además parsear JSON y
/// decodificar base64 multiplicaba la memoria hasta OOM en un móvil
/// de 8 GB compartido con Gemma.
const maxBytesPaqueteDescomprimido = 256 * 1024 * 1024;
const maxBytesPaqueteComprimido = 256 * 1024 * 1024;

bool esPaqueteComprimido(List<int> bytes) =>
    bytes.length > _magia.length &&
    bytes[0] == _magia[0] &&
    bytes[1] == _magia[1] &&
    bytes[2] == _magia[2] &&
    bytes[3] == _magia[3];

/// Señal que corresponde a [bytes] para el sobre exterior, o null si
/// va en claro.
String? senalCompresionDe(List<int> bytes) =>
    esPaqueteComprimido(bytes) ? senalCompresionGzip : null;

/// Valida la señal exterior contra el contenido real. Sin señal se
/// acepta el legado (prefijo o JSON); con señal, debe coincidir.
/// Devuelve false si hay contradicción o señal desconocida.
bool senalCompresionValida(Object? senal, List<int> bytes) {
  if (senal == null) return true;
  if (senal == senalCompresionGzip) return esPaqueteComprimido(bytes);
  if (senal == 'ninguna') return !esPaqueteComprimido(bytes);
  return false;
}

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
  if (bytes.length > maxBytesPaqueteComprimido) {
    throw const FormatException('Paquete demasiado grande.');
  }
  if (!esPaqueteComprimido(bytes)) {
    if (bytes.length > maxBytesPaqueteDescomprimido) {
      throw const FormatException('Paquete demasiado grande.');
    }
    return Uint8List.fromList(bytes);
  }
  return const GZipDecoder().decodeBytes(
    bytes.sublist(_magia.length),
    verify: true,
    maxOutputSize: maxBytesPaqueteDescomprimido,
  );
}

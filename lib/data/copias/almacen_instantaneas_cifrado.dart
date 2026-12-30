import 'dart:convert';
import 'dart:typed_data';

import '../../application/copias/instantaneas.dart';
import '../cifrado/almacen_cifrado.dart';

/// Instantáneas cifradas con la clave del dispositivo en
/// `instantaneas/` del espacio activo. Permanecen en el terminal: no
/// entran en Auto Backup ni en la transferencia directa (DAT-01).
///
/// RA3-SEG-01: todas las operaciones resuelven directorio y clave
/// dentro de la cola del almacén y de la identidad de la operación;
/// antes la ruta se resolvía fuera y un cambio de cuenta entre
/// resolver y escribir cifrara la instantánea de una cuenta con la
/// clave de la otra.
class AlmacenInstantaneasCifrado implements AlmacenInstantaneas {
  AlmacenInstantaneasCifrado(this.almacen);

  final AlmacenCifrado almacen;
  static const _carpeta = 'instantaneas';

  @override
  Future<List<Instantanea>> indice() async {
    final b = await almacen.leerBinarioEnCarpeta(_carpeta, 'indice.bin');
    if (b == null) return [];
    // RA3-SEG-26: índice manipulado = error tipado, nunca TypeError.
    final Object? crudo;
    try {
      crudo = jsonDecode(utf8.decode(b));
    } on Object {
      throw const ErrorDescifrado('El índice de instantáneas está dañado.');
    }
    if (crudo is! List) {
      throw const ErrorDescifrado('El índice de instantáneas está dañado.');
    }
    return [
      for (final j in crudo)
        if (j is Map)
          Instantanea.deJson(j.cast<String, Object?>())
        else
          throw const ErrorDescifrado('El índice de instantáneas está dañado.'),
    ];
  }

  @override
  Future<void> guardarIndice(List<Instantanea> lista) =>
      almacen.escribirBinarioEnCarpeta(
        _carpeta,
        'indice.bin',
        Uint8List.fromList(
          utf8.encode(jsonEncode([for (final i in lista) i.aJson()])),
        ),
      );

  @override
  Future<void> crear(String id, Uint8List contenido) =>
      almacen.escribirBinarioEnCarpeta(
        _carpeta,
        '$id.bin',
        contenido,
        soloSiNoExiste: true,
      );

  @override
  Future<Uint8List?> leer(String id) =>
      almacen.leerBinarioEnCarpeta(_carpeta, '$id.bin');

  @override
  Future<void> retirar(String id) =>
      almacen.retirarBinarioEnCarpeta(_carpeta, '$id.bin');
}

import 'dart:convert';
import 'dart:typed_data';

import '../../application/copias/instantaneas.dart';
import '../cifrado/almacen_cifrado.dart';

/// Instantáneas cifradas con la clave del dispositivo en
/// `cuentas/local/instantaneas/`. Permanecen en el terminal: no entran en
/// Auto Backup ni en la transferencia directa (DAT-01).
class AlmacenInstantaneasCifrado implements AlmacenInstantaneas {
  AlmacenInstantaneasCifrado(this.almacen);

  final AlmacenCifrado almacen;
  static const _carpeta = 'instantaneas';

  @override
  Future<List<Instantanea>> indice() async {
    final b = await almacen.leerBinarioDe(
      await almacen.archivoEn(_carpeta, 'indice.bin'),
    );
    if (b == null) return [];
    return [
      for (final j in (jsonDecode(utf8.decode(b)) as List<Object?>))
        Instantanea.deJson((j! as Map).cast<String, Object?>()),
    ];
  }

  @override
  Future<void> guardarIndice(List<Instantanea> lista) async =>
      almacen.escribirBinarioEn(
        await almacen.archivoEn(_carpeta, 'indice.bin'),
        Uint8List.fromList(
          utf8.encode(jsonEncode([for (final i in lista) i.aJson()])),
        ),
      );

  @override
  Future<void> crear(String id, Uint8List contenido) async {
    final f = await almacen.archivoEn(_carpeta, '$id.bin');
    if (await f.exists()) {
      throw StateError(
        'La instantánea $id ya existe y no se puede sobrescribir.',
      );
    }
    await almacen.escribirBinarioEn(f, contenido);
  }

  @override
  Future<Uint8List?> leer(String id) async =>
      almacen.leerBinarioDe(await almacen.archivoEn(_carpeta, '$id.bin'));

  @override
  Future<void> retirar(String id) async {
    final f = await almacen.archivoEn(_carpeta, '$id.bin');
    if (await f.exists()) await f.delete();
  }
}

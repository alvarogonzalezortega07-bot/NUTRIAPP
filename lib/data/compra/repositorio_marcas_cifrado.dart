import '../../application/compra/servicio_compra.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioMarcasCompraCifrado implements RepositorioMarcasCompra {
  RepositorioMarcasCompraCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'compra_marcas';

  Future<Map<String, Object?>> _todo() async =>
      await _almacen.leer(_nombre) ?? <String, Object?>{};

  @override
  Future<Set<String>> cargar(String periodo) async {
    final lista = (await _todo())[periodo] as List<Object?>?;
    return {for (final e in lista ?? const <Object?>[]) e! as String};
  }

  @override
  Future<void> guardar(String periodo, Set<String> adquiridos) async {
    final todo = await _todo();
    todo[periodo] = adquiridos.toList();
    await _almacen.guardar(_nombre, todo);
  }
}

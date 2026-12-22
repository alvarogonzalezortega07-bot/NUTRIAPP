import '../../application/ajustes/servicio_ajustes.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioAjustesCifrado implements RepositorioAjustes {
  RepositorioAjustesCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'ajustes';

  @override
  Future<Map<String, Object?>> cargar() async =>
      Map.of(await _almacen.leer(_nombre) ?? <String, Object?>{});

  @override
  Future<void> guardar(Map<String, Object?> datos) =>
      _almacen.guardar(_nombre, datos);
}

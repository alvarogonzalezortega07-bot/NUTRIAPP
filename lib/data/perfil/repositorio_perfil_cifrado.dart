import '../../application/perfil/repositorio_perfil.dart';
import '../../domain/perfil/perfil.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioPerfilCifrado implements RepositorioPerfil {
  RepositorioPerfilCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'perfil';

  @override
  Future<PerfilNutricional?> cargar() async {
    final datos = await _almacen.leer(_nombre);
    return datos == null ? null : PerfilNutricional.deJson(datos);
  }

  @override
  Future<void> guardar(PerfilNutricional perfil) =>
      _almacen.guardar(_nombre, perfil.aJson());

  @override
  Future<void> borrar() => _almacen.borrar(_nombre);
}

import '../../application/perfil/repositorio_perfil.dart';
import '../../domain/perfil/perfil.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioPerfilCifrado implements RepositorioPerfil {
  RepositorioPerfilCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'perfil';

  /// PERF2-05: perfil parseado en memoria; lo leen dieta, compra,
  /// hidratación, suplementación y la portada en cada entrada.
  PerfilNutricional? _cache;
  bool _cacheCargada = false;
  int _cacheVersion = -1;

  @override
  Future<PerfilNutricional?> cargar() async {
    if (_cacheCargada && _cacheVersion == _almacen.versionDatos) {
      return _cache;
    }
    final datos = await _almacen.leer(_nombre);
    _cache = datos == null ? null : PerfilNutricional.deJson(datos);
    _cacheCargada = true;
    _cacheVersion = _almacen.versionDatos;
    return _cache;
  }

  @override
  Future<void> guardar(PerfilNutricional perfil) async {
    await _almacen.guardar(_nombre, perfil.aJson());
    _cache = perfil;
    _cacheCargada = true;
    _cacheVersion = _almacen.versionDatos;
  }

  @override
  Future<void> borrar() async {
    await _almacen.borrar(_nombre);
    _cache = null;
    _cacheCargada = true;
    _cacheVersion = _almacen.versionDatos;
  }
}

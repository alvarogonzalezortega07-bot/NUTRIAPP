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

  /// RA3-ARQ-05: todas las operaciones serializadas. Antes una
  /// lectura en curso podía poblar la caché con el perfil anterior
  /// después de un guardado (valor obsoleto indefinido, porque
  /// versionDatos no cambia al guardar) y dos leer-modificar-guardar
  /// de agregados distintos se pisaban.
  Future<void> _fila = Future<void>.value();

  Future<T> _enFila<T>(Future<T> Function() tarea) {
    final r = _fila.then((_) => tarea());
    _fila = r.then<void>((_) {}, onError: (Object _) {});
    return r;
  }

  Future<PerfilNutricional?> _cargar() async {
    if (_cacheCargada && _cacheVersion == _almacen.versionDatos) {
      return _cache;
    }
    // Capturar la versión ANTES de leer: si el espacio cambia
    // (restaurar/cuenta) durante la lectura, la caché queda marcada
    // con la versión antigua y se invalida sola.
    final version = _almacen.versionDatos;
    final datos = await _almacen.leer(_nombre);
    _cache = datos == null ? null : PerfilNutricional.deJson(datos);
    _cacheCargada = true;
    _cacheVersion = version;
    return _cache;
  }

  @override
  Future<PerfilNutricional?> cargar() => _enFila(_cargar);

  Future<void> _guardar(PerfilNutricional perfil) async {
    await _almacen.guardar(_nombre, perfil.aJson());
    _cache = perfil;
    _cacheCargada = true;
    _cacheVersion = _almacen.versionDatos;
  }

  @override
  Future<void> guardar(PerfilNutricional perfil) =>
      _enFila(() => _guardar(perfil));

  @override
  Future<PerfilNutricional?> actualizar(
    PerfilNutricional? Function(PerfilNutricional? actual) transformar,
  ) =>
      _enFila(() async {
        final actual = await _cargar();
        final nuevo = transformar(actual);
        if (nuevo == null) return null;
        await _guardar(nuevo);
        return nuevo;
      });

  @override
  Future<void> borrar() => _enFila(() async {
        await _almacen.borrar(_nombre);
        _cache = null;
        _cacheCargada = true;
        _cacheVersion = _almacen.versionDatos;
      });
}

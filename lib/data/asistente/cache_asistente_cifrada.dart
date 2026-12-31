import '../../application/asistente/servicio_asistente.dart';
import '../cifrado/almacen_cifrado.dart';

/// Comentarios de la IA cifrados en el dispositivo (los 80 más recientes).
class CacheAsistenteCifrada implements CacheAsistente {
  CacheAsistenteCifrada(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'asistente';
  static const _maximo = 80;
  Future<void> _fila = Future.value();

  /// PERF2-11: entradas en memoria; leer ya no copia el documento
  /// entero (80 comentarios) en cada pantalla.
  Map<String, Object?>? _cache;
  int _cacheVersion = -1;

  Future<Map<String, Object?>> _entradas() async {
    if (_cache != null && _cacheVersion == _almacen.versionDatos) {
      return _cache!;
    }
    final version = _almacen.versionDatos;
    final d = await _almacen.leer(_nombre);
    _cache = Map<String, Object?>.from(
      (d?['entradas'] as Map<Object?, Object?>?)?.cast<String, Object?>() ?? {},
    );
    _cacheVersion = version;
    return _cache!;
  }

  @override
  Future<String?> leer(String clave) async =>
      (await _entradas())[clave] as String?;

  @override
  Future<void> guardar(String clave, String texto) {
    final r = _fila.then((_) async {
      final e = Map<String, Object?>.of(await _entradas());
      e.remove(clave);
      e[clave] = texto;
      while (e.length > _maximo) {
        e.remove(e.keys.first);
      }
      await _almacen.guardar(_nombre, {'entradas': e});
      _cache = e;
      _cacheVersion = _almacen.versionDatos;
    });
    _fila = r.then((_) {}, onError: (_) {});
    return r;
  }
}

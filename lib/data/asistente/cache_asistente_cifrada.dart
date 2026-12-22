import '../../application/asistente/servicio_asistente.dart';
import '../cifrado/almacen_cifrado.dart';

/// Comentarios de la IA cifrados en el dispositivo (los 80 más recientes).
class CacheAsistenteCifrada implements CacheAsistente {
  CacheAsistenteCifrada(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'asistente';
  static const _maximo = 80;
  Future<void> _fila = Future.value();

  @override
  Future<String?> leer(String clave) async {
    final d = await _almacen.leer(_nombre);
    return (d?['entradas'] as Map<Object?, Object?>?)?[clave] as String?;
  }

  @override
  Future<void> guardar(String clave, String texto) {
    final r = _fila.then((_) async {
      final d = await _almacen.leer(_nombre) ?? {};
      final e = Map<String, Object?>.from(
        (d['entradas'] as Map<Object?, Object?>?)?.cast<String, Object?>() ??
            {},
      );
      e.remove(clave);
      e[clave] = texto;
      while (e.length > _maximo) {
        e.remove(e.keys.first);
      }
      await _almacen.guardar(_nombre, {'entradas': e});
    });
    _fila = r.then((_) {}, onError: (_) {});
    return r;
  }
}

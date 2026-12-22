import '../../application/hidratacion/servicio_hidratacion.dart';
import '../../domain/hidratacion/hidratacion.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioHidratacionCifrado implements RepositorioHidratacion {
  RepositorioHidratacionCifrado(this._almacen);
  final AlmacenCifrado _almacen;
  static const _nombre = 'hidratacion';

  @override
  Future<Map<String, DiaHidratacion>> cargar() async {
    final d = await _almacen.leer(_nombre) ?? const {};
    return {
      for (final e in d.entries)
        if (e.value is Map)
          e.key: DiaHidratacion.deJson(
            (e.value! as Map<Object?, Object?>).cast<String, Object?>(),
          ),
    };
  }

  @override
  Future<void> guardar(Map<String, DiaHidratacion> dias) => _almacen.guardar(
        _nombre,
        {for (final e in dias.entries) e.key: e.value.aJson()},
      );
}

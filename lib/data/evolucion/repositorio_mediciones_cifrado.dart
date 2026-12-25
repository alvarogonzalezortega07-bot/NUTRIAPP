import '../../application/evolucion/servicio_evolucion.dart';
import '../../domain/evolucion/medicion.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioMedicionesCifrado implements RepositorioMediciones {
  RepositorioMedicionesCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'evolucion';

  @override
  Future<List<Medicion>> listar() async {
    final d = await _almacen.leer(_nombre);
    final l = (d?['mediciones'] as List<Object?>?) ?? const [];
    // ARQ-27: cuarentena por registro; uno corrupto o de una versión
    // futura no tumba el historial entero.
    return [
      for (final e in l)
        if (Medicion.deJsonTolerante(e) case final m?) m,
    ];
  }

  @override
  Future<void> guardarTodas(List<Medicion> mediciones) =>
      _almacen.guardar(_nombre, {
        'mediciones': [for (final m in mediciones) m.aJson()],
      });
}

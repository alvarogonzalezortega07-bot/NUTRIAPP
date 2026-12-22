import '../../application/dieta/repositorio_planes.dart';
import '../../domain/dieta/plan.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioPlanesCifrado implements RepositorioPlanes {
  RepositorioPlanesCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'planes';

  @override
  Future<List<PlanMensual>> listar() async {
    final datos = await _almacen.leer(_nombre);
    if (datos == null) return const [];
    return [
      for (final p in datos['planes']! as List<Object?>)
        PlanMensual.deJson(
          (p! as Map<Object?, Object?>).cast<String, Object?>(),
        ),
    ];
  }

  @override
  Future<void> guardar(PlanMensual plan) async {
    final actuales = await listar();
    if (actuales.any((p) => p.id == plan.id)) {
      throw StateError('Ya existe el plan ${plan.id}; no se sobrescribe.');
    }
    await _almacen.guardar(_nombre, {
      'planes': [
        for (final p in [...actuales, plan]) p.aJson(),
      ],
    });
  }
}

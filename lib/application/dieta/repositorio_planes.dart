import '../../domain/dieta/plan.dart';

/// Archivo de planes mensuales. Nunca se sobrescribe un plan existente.
abstract interface class RepositorioPlanes {
  Future<List<PlanMensual>> listar();
  Future<void> guardar(PlanMensual plan);
}

class RepositorioPlanesMemoria implements RepositorioPlanes {
  final List<PlanMensual> _planes = [];

  @override
  Future<List<PlanMensual>> listar() async => List.unmodifiable(_planes);

  @override
  Future<void> guardar(PlanMensual plan) async {
    if (_planes.any((p) => p.id == plan.id)) {
      throw StateError('Ya existe el plan ${plan.id}; no se sobrescribe.');
    }
    _planes.add(plan);
  }
}

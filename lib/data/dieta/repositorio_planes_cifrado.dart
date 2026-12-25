import '../../application/dieta/repositorio_planes.dart';
import '../../domain/dieta/plan.dart';
import '../cifrado/almacen_cifrado.dart';

/// Planes cifrados con índice ligero (ARQ-28).
///
/// Formato v2: el documento `planes` guarda solo el índice
/// (`{esquema: 2, indice: [resúmenes]}`) y cada plan vive en su
/// propio documento `plan_<id>`. Guardar una versión nueva ya no
/// reescribe todos los meses, y el plan del mes se lee sin parsear
/// el archivo entero. Formato v1 (monolítico `{planes: [...]}`) se
/// migra al primer acceso; una copia antigua restaurada sigue
/// leyéndose. Las copias incluyen todos los documentos por nombre,
/// así que `plan_<id>` entra en copia/restauración sin cambios.
class RepositorioPlanesCifrado implements RepositorioPlanes {
  RepositorioPlanesCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'planes';

  static String _documentoPlan(String id) => 'plan_$id';

  /// Lee el índice; si el documento es el monolítico v1, lo migra.
  Future<List<ResumenPlan>> _indice() async {
    final datos = await _almacen.leer(_nombre);
    if (datos == null) return const [];
    final indice = datos['indice'];
    if (indice is List) {
      return [
        for (final e in indice)
          if (ResumenPlan.deJson(e) case final r?) r,
      ];
    }
    final legado = datos['planes'];
    if (legado is List) {
      final planes = [
        for (final p in legado)
          if (p is Map) PlanMensual.deJson(p.cast<String, Object?>()),
      ];
      // Migración v1→v2: un documento por plan + índice ligero.
      for (final plan in planes) {
        await _almacen.guardar(_documentoPlan(plan.id), {
          'plan': plan.aJson(),
        });
      }
      final resumenes = [for (final p in planes) ResumenPlan.de(p)];
      await _guardarIndice(resumenes);
      return resumenes;
    }
    return const [];
  }

  Future<void> _guardarIndice(List<ResumenPlan> indice) =>
      _almacen.guardar(_nombre, {
        'esquema': 2,
        'indice': [for (final r in indice) r.aJson()],
      });

  Future<PlanMensual?> _leerPlan(String id) async {
    final datos = await _almacen.leer(_documentoPlan(id));
    final plan = datos?['plan'];
    if (plan is! Map) return null;
    return PlanMensual.deJson(plan.cast<String, Object?>());
  }

  @override
  Future<List<ResumenPlan>> indice() => _indice();

  @override
  Future<PlanMensual?> ultimoDelMes(int anio, int mes) async {
    ResumenPlan? mejor;
    for (final r in await _indice()) {
      if (r.anio == anio &&
          r.mes == mes &&
          (mejor == null || r.version > mejor.version)) {
        mejor = r;
      }
    }
    return mejor == null ? null : _leerPlan(mejor.id);
  }

  @override
  Future<List<PlanMensual>> listar() async {
    final planes = <PlanMensual>[];
    for (final r in await _indice()) {
      final plan = await _leerPlan(r.id);
      if (plan != null) planes.add(plan);
    }
    return planes;
  }

  @override
  Future<void> guardar(PlanMensual plan) async {
    final indice = await _indice();
    if (indice.any((r) => r.id == plan.id)) {
      throw StateError('Ya existe el plan ${plan.id}; no se sobrescribe.');
    }
    // Primero el documento del plan y después el índice: si el
    // proceso muere entre ambos, queda un documento huérfano
    // invisible, nunca un índice apuntando a un plan ausente.
    await _almacen.guardar(_documentoPlan(plan.id), {'plan': plan.aJson()});
    await _guardarIndice([...indice, ResumenPlan.de(plan)]);
  }
}

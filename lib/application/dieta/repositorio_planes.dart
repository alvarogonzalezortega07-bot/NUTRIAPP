import '../../domain/dieta/plan.dart';

/// Resumen ligero de un plan para el índice (ARQ-28): permite saber
/// qué planes hay y cuál es el vigente sin parsear todos los meses.
class ResumenPlan {
  const ResumenPlan({
    required this.id,
    required this.anio,
    required this.mes,
    required this.version,
    required this.creado,
    required this.kcalObjetivo,
  });

  factory ResumenPlan.de(PlanMensual p) => ResumenPlan(
        id: p.id,
        anio: p.anio,
        mes: p.mes,
        version: p.version,
        creado: p.creado,
        kcalObjetivo: p.kcalObjetivo,
      );

  final String id;
  final int anio;
  final int mes;
  final int version;
  final DateTime creado;
  final int kcalObjetivo;

  Map<String, Object?> aJson() => {
        'id': id,
        'anio': anio,
        'mes': mes,
        'version': version,
        'creado': creado.toIso8601String(),
        'kcal_objetivo': kcalObjetivo,
      };

  static ResumenPlan? deJson(Object? valor) {
    if (valor is! Map) return null;
    final j = valor.cast<String, Object?>();
    final id = j['id'];
    final anio = j['anio'], mes = j['mes'], version = j['version'];
    final creado = j['creado'];
    if (id is! String ||
        anio is! num ||
        mes is! num ||
        version is! num ||
        creado is! String) {
      return null;
    }
    final fecha = DateTime.tryParse(creado);
    if (fecha == null) return null;
    // RA3-ARQ-15/20: id de índice saneado y rangos plausibles; un
    // NaN en anio/mes/version explotaba en toInt() y un id con
    // barras llegaba tal cual al nombre de documento del almacén.
    if (!RegExp(r'^[A-Za-z0-9._-]{1,128}$').hasMatch(id) ||
        id == '.' ||
        id == '..' ||
        !anio.isFinite ||
        !mes.isFinite ||
        !version.isFinite ||
        anio < 2000 ||
        anio > 2100 ||
        mes < 1 ||
        mes > 12 ||
        version < 1) {
      return null;
    }
    return ResumenPlan(
      id: id,
      anio: anio.toInt(),
      mes: mes.toInt(),
      version: version.toInt(),
      creado: fecha,
      kcalObjetivo: (j['kcal_objetivo'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Archivo de planes mensuales. Nunca se sobrescribe un plan existente.
abstract interface class RepositorioPlanes {
  Future<List<PlanMensual>> listar();
  Future<void> guardar(PlanMensual plan);

  /// Índice ligero (ARQ-28) sin parsear el contenido de los planes.
  Future<List<ResumenPlan>> indice();

  /// Última versión del mes leyendo solo ese plan (ARQ-28): antes
  /// `planDelMes` parseaba todos los meses guardados.
  Future<PlanMensual?> ultimoDelMes(int anio, int mes);
}

class RepositorioPlanesMemoria implements RepositorioPlanes {
  final List<PlanMensual> _planes = [];

  @override
  Future<List<PlanMensual>> listar() async => List.unmodifiable(_planes);

  @override
  Future<List<ResumenPlan>> indice() async => [
        for (final p in _planes) ResumenPlan.de(p),
      ];

  @override
  Future<PlanMensual?> ultimoDelMes(int anio, int mes) async {
    PlanMensual? mejor;
    for (final p in _planes) {
      if (p.anio == anio &&
          p.mes == mes &&
          (mejor == null || p.version > mejor.version)) {
        mejor = p;
      }
    }
    return mejor;
  }

  @override
  Future<void> guardar(PlanMensual plan) async {
    if (_planes.any((p) => p.id == plan.id)) {
      throw StateError('Ya existe el plan ${plan.id}; no se sobrescribe.');
    }
    _planes.add(plan);
  }
}

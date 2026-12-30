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

  /// PERF2-05: índice y planes parseados en memoria; planDelMes y
  /// Mis Dietas ya no re-parsean el plan entero en cada entrada.
  /// Invalidación por versionDatos (restaurar/sesión) y en guardar.
  List<ResumenPlan>? _cacheIndice;
  final Map<String, PlanMensual> _cachePlanes = {};
  int _cacheVersion = -1;

  /// RA-51: guardar es leer-modificar-escribir el índice; se serializa.
  Future<void> _fila = Future.value();

  bool get _cacheValida =>
      _cacheIndice != null && _cacheVersion == _almacen.versionDatos;

  Future<T> _enFila<T>(Future<T> Function() tarea) {
    final r = _fila.then((_) => tarea());
    _fila = r.then((_) {}, onError: (_) {});
    return r;
  }

  static String _documentoPlan(String id) => 'plan_$id';

  /// Lee el índice; si el documento es el monolítico v1, lo migra.
  Future<List<ResumenPlan>> _indice() async {
    if (_cacheValida) return _cacheIndice!;
    final version = _almacen.versionDatos;
    final datos = await _almacen.leer(_nombre);
    // RA3-ARQ-14: índice de esquema futuro: no interpretar ni
    // reescribir como v2.
    final esquema = datos?['esquema'];
    if (esquema is num && esquema > 2) {
      throw StateError(
        'Los planes están en un formato más reciente '
        '(esquema ${esquema.toInt()}): actualiza la aplicación. '
        'No se ha modificado ningún dato.',
      );
    }
    if (datos == null) return _cachearIndice(const [], version: version);
    final indice = datos['indice'];
    if (indice is List) {
      final vistos = <String>{};
      return _cachearIndice([
        for (final e in indice)
          if (ResumenPlan.deJson(e) case final r?)
            if (vistos.add(r.id)) r,
      ], version: version);
    }
    final legado = datos['planes'];
    if (legado is List) {
      // RA-29: un plan corrupto/futuro no tumba la migración; queda
      // en cuarentena cruda dentro del índice, sin perderse.
      final planes = <PlanMensual>[];
      final cuarentena = <Object?>[];
      for (final p in legado) {
        try {
          if (p is Map) {
            planes.add(PlanMensual.deJson(p.cast<String, Object?>()));
          } else {
            cuarentena.add(p);
          }
        } on Object {
          cuarentena.add(p);
        }
      }
      // Migración v1→v2: un documento por plan + índice ligero.
      for (final plan in planes) {
        await _almacen.guardar(_documentoPlan(plan.id), {'plan': plan.aJson()});
      }
      final resumenes = [for (final p in planes) ResumenPlan.de(p)];
      // RA-29 + PERF2-05: la cuarentena de la migración se escribe
      // con el índice nuevo y el índice queda cacheado.
      await _guardarIndice(resumenes, cuarentena: cuarentena);
      return _cachearIndice(resumenes, version: version);
    }
    return _cachearIndice(const [], version: version);
  }

  List<ResumenPlan> _cachearIndice(List<ResumenPlan> indice, {int? version}) {
    // RA3-ARQ-05: versión capturada antes de leer; si el espacio
    // cambió durante la lectura, la caché nace invalidada.
    final v = version ?? _almacen.versionDatos;
    if (_cacheVersion != v) _cachePlanes.clear();
    _cacheIndice = List.unmodifiable(indice);
    _cacheVersion = v;
    return _cacheIndice!;
  }

  Future<void> _guardarIndice(
    List<ResumenPlan> indice, {
    List<Object?>? cuarentena,
  }) async {
    final actual = await _almacen.leer(_nombre);
    // RA-29: la cuarentena existente se conserva, y una entrada del
    // índice que ya no parsea (corrupta/futura) pasa a cuarentena en
    // vez de perderse al reescribir el índice.
    final conservada = <Object?>[
      ...?cuarentena,
      if (cuarentena == null && actual?['cuarentena'] is List)
        ...(actual!['cuarentena']! as List),
      if (actual?['indice'] is List)
        for (final e in actual!['indice']! as List)
          if (ResumenPlan.deJson(e) == null) e,
    ];
    await _almacen.guardar(_nombre, {
      'esquema': 2,
      'indice': [for (final r in indice) r.aJson()],
      if (conservada.isNotEmpty) 'cuarentena': conservada,
    });
  }

  Future<PlanMensual?> _leerPlan(String id) async {
    if (_cacheValida && _cachePlanes.containsKey(id)) {
      return _cachePlanes[id];
    }
    final datos = await _almacen.leer(_documentoPlan(id));
    final plan = datos?['plan'];
    if (plan is! Map) return null;
    try {
      final parsed = PlanMensual.deJson(plan.cast<String, Object?>());
      if (_cacheValida) _cachePlanes[id] = parsed;
      return parsed;
    } on Object {
      // RA-29: registro corrupto o de una versión futura: cuarentena
      // (sigue en el índice y en su documento), no tumba el listado.
      return null;
    }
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
  Future<void> guardar(PlanMensual plan) => _enFila(() => _guardar(plan));

  Future<void> _guardar(PlanMensual plan) async {
    final indice = await _indice();
    if (indice.any((r) => r.id == plan.id)) {
      throw StateError('Ya existe el plan ${plan.id}; no se sobrescribe.');
    }
    // Primero el documento del plan y después el índice: si el
    // proceso muere entre ambos, queda un documento huérfano
    // invisible, nunca un índice apuntando a un plan ausente.
    await _almacen.guardar(_documentoPlan(plan.id), {'plan': plan.aJson()});
    final nuevoIndice = [...indice, ResumenPlan.de(plan)];
    await _guardarIndice(nuevoIndice);
    _cachearIndice(nuevoIndice);
    _cachePlanes[plan.id] = plan;
  }
}

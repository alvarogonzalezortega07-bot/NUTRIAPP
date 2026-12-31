import '../../application/evolucion/servicio_evolucion.dart';
import '../../domain/evolucion/medicion.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioMedicionesCifrado implements RepositorioMediciones {
  RepositorioMedicionesCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'evolucion';

  /// PERF2-05: mediciones parseadas en memoria (el historial crece
  /// con los años y Evolución/Perfil lo relistaban en cada entrada).
  List<Medicion>? _cache;
  int _cacheVersion = -1;

  /// RA-29: registros crudos en cuarentena, cacheados con la misma
  /// versión para no releer el documento en cada guardado.
  List<Object?> _cuarentena = const [];

  @override
  Future<List<Medicion>> listar() async {
    if (_cache != null && _cacheVersion == _almacen.versionDatos) {
      return _cache!;
    }
    final version = _almacen.versionDatos;
    final d = await _almacen.leer(_nombre);
    final cruda = d?['mediciones'];
    final l = cruda is List ? cruda : const <Object?>[];
    // ARQ-27: cuarentena por registro; uno corrupto o de una versión
    // futura no tumba el historial entero.
    _cache = List.unmodifiable([
      for (final e in l)
        if (Medicion.deJsonTolerante(e) case final m?) m,
    ]);
    _cuarentena = [
      for (final e in l)
        if (Medicion.deJsonTolerante(e) == null) e,
    ];
    _cacheVersion = version;
    return _cache!;
  }

  @override
  Future<void> guardarTodas(List<Medicion> mediciones) async {
    // RA-29: los registros en cuarentena (corruptos o futuros) se
    // conservan crudos al reescribir; antes el primer guardado los
    // perdía para siempre. Con la caché vigente salen de memoria
    // (PERF2-05); si no, se leen del documento actual.
    final List<Object?> cuarentena;
    if (_cache != null && _cacheVersion == _almacen.versionDatos) {
      cuarentena = _cuarentena;
    } else {
      final d = await _almacen.leer(_nombre);
      final cruda = d?['mediciones'];
      cuarentena = [
        if (cruda is List)
          for (final e in cruda)
            if (Medicion.deJsonTolerante(e) == null) e,
      ];
    }
    await _almacen.guardar(_nombre, {
      'mediciones': [for (final m in mediciones) m.aJson(), ...cuarentena],
    });
    _cache = List.unmodifiable(mediciones);
    _cuarentena = cuarentena;
    _cacheVersion = _almacen.versionDatos;
  }
}

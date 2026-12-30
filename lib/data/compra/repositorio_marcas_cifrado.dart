import '../../application/compra/servicio_compra.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioMarcasCompraCifrado implements RepositorioMarcasCompra {
  RepositorioMarcasCompraCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'compra_marcas';

  /// PERF2-08: documento en memoria y poda de periodos antiguos.
  /// Sin poda, compra_marcas acumulaba S1…MES de cada mes para
  /// siempre y cada toque reescribía el documento entero.
  Map<String, Object?>? _cache;
  int _cacheVersion = -1;
  static const mesesConservados = 13;

  Future<Map<String, Object?>> _todo() async {
    if (_cache != null && _cacheVersion == _almacen.versionDatos) {
      return _cache!;
    }
    final version = _almacen.versionDatos;
    _cache = await _almacen.leer(_nombre) ?? <String, Object?>{};
    _cacheVersion = version;
    return _cache!;
  }

  static bool _periodoVigente(String clave, DateTime ahora) {
    final partes = clave.split('_');
    if (partes.length < 2) return true;
    final anio = int.tryParse(partes[0]);
    final mes = int.tryParse(partes[1]);
    if (anio == null || mes == null) return true;
    final mesesAtras = (ahora.year - anio) * 12 + ahora.month - mes;
    return mesesAtras < mesesConservados;
  }

  @override
  Future<Set<String>> cargar(String periodo) async =>
      Set.of((await cargarFirmas(periodo)).keys);

  @override
  Future<void> guardar(String periodo, Set<String> adquiridos) =>
      guardarFirmas(periodo, {for (final id in adquiridos) id: null});

  /// Formato nuevo: mapa id→firma de cantidad. Formato antiguo:
  /// lista de ids (firma null, se adopta al migrar: ARQ-25).
  @override
  Future<Map<String, double?>> cargarFirmas(String periodo) async {
    final valor = (await _todo())[periodo];
    if (valor is List) {
      return {
        for (final e in valor)
          if (e is String) e: null,
      };
    }
    if (valor is Map) {
      return {
        for (final e in valor.entries)
          if (e.key is String) e.key! as String: (e.value as num?)?.toDouble(),
      };
    }
    return const {};
  }

  @override
  Future<void> guardarFirmas(
    String periodo,
    Map<String, double?> firmas,
  ) async {
    final todo = Map<String, Object?>.of(await _todo());
    final ahora = DateTime.now();
    todo.removeWhere((clave, _) => !_periodoVigente(clave, ahora));
    todo[periodo] = firmas;
    await _almacen.guardar(_nombre, todo);
    _cache = todo;
    _cacheVersion = _almacen.versionDatos;
  }
}

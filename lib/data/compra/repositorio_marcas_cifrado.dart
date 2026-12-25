import '../../application/compra/servicio_compra.dart';
import '../cifrado/almacen_cifrado.dart';

class RepositorioMarcasCompraCifrado implements RepositorioMarcasCompra {
  RepositorioMarcasCompraCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'compra_marcas';

  Future<Map<String, Object?>> _todo() async =>
      await _almacen.leer(_nombre) ?? <String, Object?>{};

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
          if (e is String) e: null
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
    final todo = await _todo();
    todo[periodo] = firmas;
    await _almacen.guardar(_nombre, todo);
  }
}

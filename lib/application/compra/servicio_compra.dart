import '../../domain/compra/lista_compra.dart';
import '../../domain/dieta/plan.dart';
import '../dieta/servicio_dietas.dart';

/// Marcas de «adquirido» por periodo (p. ej. 2026_11_S1).
/// Cada marca guarda la firma de cantidad comprada (ARQ-25): si al
/// regenerar el plan la cantidad cambia, la marca no vale para la
/// nueva cantidad. Firma null = marca antigua sin cantidad (se
/// adopta la cantidad actual una vez, al migrar).
abstract interface class RepositorioMarcasCompra {
  Future<Set<String>> cargar(String periodo);
  Future<void> guardar(String periodo, Set<String> adquiridos);
  Future<Map<String, double?>> cargarFirmas(String periodo);
  Future<void> guardarFirmas(String periodo, Map<String, double?> firmas);
}

class RepositorioMarcasCompraMemoria implements RepositorioMarcasCompra {
  final Map<String, Map<String, double?>> _datos = {};

  @override
  Future<Set<String>> cargar(String periodo) async =>
      Set.of(_datos[periodo]?.keys ?? const <String>{});

  @override
  Future<void> guardar(String periodo, Set<String> adquiridos) async =>
      _datos[periodo] = {for (final id in adquiridos) id: null};

  @override
  Future<Map<String, double?>> cargarFirmas(String periodo) async =>
      Map.of(_datos[periodo] ?? const {});

  @override
  Future<void> guardarFirmas(
    String periodo,
    Map<String, double?> firmas,
  ) async =>
      _datos[periodo] = Map.of(firmas);
}

class ListaCompra {
  const ListaCompra({
    required this.plan,
    required this.periodo,
    required this.articulos,
    required this.adquiridos,
  });

  final PlanMensual plan;
  final PeriodoCompra periodo;
  final List<ArticuloCompra> articulos;
  final Set<String> adquiridos;

  /// UX-12: copia con marcas nuevas para actualización optimista.
  ListaCompra conAdquiridos(Set<String> nuevos) => ListaCompra(
        plan: plan,
        periodo: periodo,
        articulos: articulos,
        adquiridos: nuevos,
      );
}

/// Casos de uso de LISTA DE LA COMPRA. Fuente exclusiva: versión vigente
/// del plan del mes local. Las marcas se conservan por alimento y
/// cantidad: si el plan se regenera con otra cantidad, la marca se
/// invalida (ARQ-25) en vez de dar por comprado lo que no se compró.
class ServicioCompra {
  ServicioCompra({required this.dietas, required this.marcas});

  final ServicioDietas dietas;
  final RepositorioMarcasCompra marcas;

  /// ARQ-09: cola FIFO por agregado. Cada operación leer-modificar-guardar
  /// espera a que termine la anterior; un error no rompe la cola.
  Future<void> _cola = Future<void>.value();

  Future<T> _serializar<T>(Future<T> Function() operacion) {
    final resultado = _cola.then((_) => operacion());
    _cola = resultado.then<void>((_) {}, onError: (Object _) {});
    return resultado;
  }

  static String clavePeriodo(int anio, int mes, String periodo) =>
      '${anio}_${mes.toString().padLeft(2, '0')}_$periodo';

  /// null si no hay plan vigente para el mes de [fecha].
  Future<ListaCompra?> lista(DateTime fecha, String clavePeriodoMes) =>
      _serializar(() => _lista(fecha, clavePeriodoMes));

  Future<ListaCompra?> _lista(DateTime fecha, String clavePeriodoMes) async {
    final plan = await dietas.planDelMes(fecha);
    if (plan == null) return null;
    final periodos = PeriodoCompra.delMes(plan.anio, plan.mes);
    final periodo = periodos.firstWhere(
      (p) => p.clave == clavePeriodoMes,
      orElse: () => periodos.first,
    );
    final base = await dietas.baseAlimentos();
    final articulos =
        CalculadoraCompra(base).calcular(plan, periodo.desde, periodo.hasta);
    final clave = clavePeriodo(plan.anio, plan.mes, periodo.clave);
    final guardadas = await marcas.cargarFirmas(clave);
    final porId = {for (final a in articulos) a.alimentoId: a};
    final adquiridos = <String>{};
    final firmasVigentes = <String, double?>{};
    var migrar = false;
    for (final e in guardadas.entries) {
      final articulo = porId[e.key];
      if (articulo == null) continue;
      if (e.value == null) {
        // Marca antigua sin cantidad: se adopta la actual una vez.
        adquiridos.add(e.key);
        firmasVigentes[e.key] = articulo.firmaCantidad;
        migrar = true;
      } else if (e.value == articulo.firmaCantidad) {
        adquiridos.add(e.key);
        firmasVigentes[e.key] = e.value;
      }
      // Cantidad distinta: marca invalidada (no se arrastra).
    }
    if (migrar || firmasVigentes.length != guardadas.length) {
      await marcas.guardarFirmas(clave, firmasVigentes);
    }
    return ListaCompra(
      plan: plan,
      periodo: periodo,
      articulos: articulos,
      adquiridos: adquiridos,
    );
  }

  Future<void> marcar(
    ListaCompra lista,
    String alimentoId,
    bool adquirido,
  ) =>
      _serializar(() async {
        // ARQ-09: se releen las marcas vigentes dentro de la sección
        // crítica; usar la foto de [lista] perdería marcas concurrentes.
        final clave =
            clavePeriodo(lista.plan.anio, lista.plan.mes, lista.periodo.clave);
        final nuevas = Map.of(await marcas.cargarFirmas(clave));
        if (adquirido) {
          final articulo = lista.articulos
              .where((a) => a.alimentoId == alimentoId)
              .firstOrNull;
          nuevas[alimentoId] = articulo?.firmaCantidad;
        } else {
          nuevas.remove(alimentoId);
        }
        await marcas.guardarFirmas(clave, nuevas);
      });
}

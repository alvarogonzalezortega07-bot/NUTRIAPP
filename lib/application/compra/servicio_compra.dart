import '../../domain/compra/lista_compra.dart';
import '../../domain/dieta/plan.dart';
import '../dieta/servicio_dietas.dart';

/// Marcas de «adquirido» por periodo (p. ej. 2026_11_S1).
abstract interface class RepositorioMarcasCompra {
  Future<Set<String>> cargar(String periodo);
  Future<void> guardar(String periodo, Set<String> adquiridos);
}

class RepositorioMarcasCompraMemoria implements RepositorioMarcasCompra {
  final Map<String, Set<String>> _datos = {};

  @override
  Future<Set<String>> cargar(String periodo) async =>
      Set.of(_datos[periodo] ?? const {});

  @override
  Future<void> guardar(String periodo, Set<String> adquiridos) async =>
      _datos[periodo] = Set.of(adquiridos);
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
}

/// Casos de uso de LISTA DE LA COMPRA. Fuente exclusiva: versión vigente
/// del plan del mes local. Las marcas se conservan por alimento aunque el
/// plan se regenere (si el alimento sigue en la lista).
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
    final guardadas = await marcas.cargar(
      clavePeriodo(plan.anio, plan.mes, periodo.clave),
    );
    final vigentes = {for (final a in articulos) a.alimentoId};
    return ListaCompra(
      plan: plan,
      periodo: periodo,
      articulos: articulos,
      adquiridos: guardadas.intersection(vigentes),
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
        final nuevas = Set.of(await marcas.cargar(clave));
        adquirido ? nuevas.add(alimentoId) : nuevas.remove(alimentoId);
        await marcas.guardar(clave, nuevas);
      });
}

import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/hidratacion/hidratacion.dart';
import '../perfil/repositorio_perfil.dart';

abstract interface class RepositorioHidratacion {
  Future<Map<String, DiaHidratacion>> cargar();
  Future<void> guardar(Map<String, DiaHidratacion> dias);
}

class RepositorioHidratacionMemoria implements RepositorioHidratacion {
  Map<String, DiaHidratacion> _d = {};
  @override
  Future<Map<String, DiaHidratacion>> cargar() async => Map.of(_d);
  @override
  Future<void> guardar(Map<String, DiaHidratacion> dias) async =>
      _d = Map.of(dias);
}

class EstadoHidratacion {
  const EstadoHidratacion(
    this.dia,
    this.objetivoMl, {
    this.restriccionLiquidos = false,
  });
  final DiaHidratacion dia;
  final int objetivoMl;

  /// RA-28: restricción de líquidos en los informes: objetivo
  /// conservador y aviso visible en la tarjeta.
  final bool restriccionLiquidos;
  double get progreso =>
      objetivoMl == 0 ? 0 : (dia.ml / objetivoMl).clamp(0, 1).toDouble();
}

/// Registro diario de líquidos con objetivo personalizado.
class ServicioHidratacion {
  ServicioHidratacion({
    required this.repositorio,
    required this.perfiles,
    this.reloj = DateTime.now,
    this.clinico,
  });

  final RepositorioHidratacion repositorio;
  final RepositorioPerfil perfiles;

  /// RA-28: perfil clínico para detectar restricción de líquidos.
  final Future<PerfilClinico?> Function()? clinico;
  final DateTime Function() reloj;

  /// ARQ-09: cola FIFO por agregado. Cada operación leer-modificar-guardar
  /// espera a que termine la anterior; un error no rompe la cola.
  Future<void> _cola = Future<void>.value();

  Future<T> _serializar<T>(Future<T> Function() operacion) {
    final resultado = _cola.then((_) => operacion());
    _cola = resultado.then<void>((_) {}, onError: (Object _) {});
    return resultado;
  }

  Future<EstadoHidratacion> hoy() async {
    final d = (await repositorio.cargar())[claveDia(reloj())] ??
        const DiaHidratacion();
    final sexo = (await perfiles.cargar())?.sexo;
    final pc = await clinico?.call();
    final restriccion = pc != null && restriccionLiquidosDetectada(pc);
    return EstadoHidratacion(
      d,
      objetivoBebidaMl(
        sexo: sexo,
        minutosEjercicio: d.minutosEjercicio,
        calor: d.calor,
        restriccionLiquidos: restriccion,
      ),
      restriccionLiquidos: restriccion,
    );
  }

  Future<EstadoHidratacion> _cambiar(
    DiaHidratacion Function(DiaHidratacion) f,
  ) =>
      _serializar(() => _cambiarSerializado(f));

  Future<EstadoHidratacion> _cambiarSerializado(
    DiaHidratacion Function(DiaHidratacion) f,
  ) async {
    final todos = await repositorio.cargar();
    final k = claveDia(reloj());
    todos[k] = f(todos[k] ?? const DiaHidratacion());
    // Se conservan los últimos 90 días.
    final claves = todos.keys.toList()..sort();
    for (final c in claves.take((claves.length - 90).clamp(0, claves.length))) {
      todos.remove(c);
    }
    await repositorio.guardar(todos);
    return hoy();
  }

  Future<EstadoHidratacion> sumar(int ml) =>
      _cambiar((d) => d.copiar(ml: (d.ml + ml).clamp(0, 10000)));

  Future<EstadoHidratacion> ajustar({int? minutosEjercicio, bool? calor}) =>
      _cambiar(
        (d) => d.copiar(minutosEjercicio: minutosEjercicio, calor: calor),
      );
}

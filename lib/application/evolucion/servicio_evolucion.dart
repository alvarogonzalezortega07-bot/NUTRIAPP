import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/modelos.dart';
import '../../domain/perfil/perfil.dart' show Objetivo;
import '../perfil/repositorio_perfil.dart';

abstract interface class RepositorioMediciones {
  Future<List<Medicion>> listar();
  Future<void> guardarTodas(List<Medicion> mediciones);
}

class RepositorioMedicionesMemoria implements RepositorioMediciones {
  List<Medicion> _m = [];
  @override
  Future<List<Medicion>> listar() async => List.unmodifiable(_m);
  @override
  Future<void> guardarTodas(List<Medicion> mediciones) async =>
      _m = List.of(mediciones);
}

/// Casos de uso de EVOLUCIÓN Y PROGRESO.
class ServicioEvolucion {
  ServicioEvolucion({required this.mediciones, required this.perfiles});

  final RepositorioMediciones mediciones;
  final RepositorioPerfil perfiles;

  /// ARQ-09: cola FIFO por agregado. Cada operación leer-modificar-guardar
  /// espera a que termine la anterior; un error no rompe la cola.
  Future<void> _cola = Future<void>.value();

  Future<T> _serializar<T>(Future<T> Function() operacion) {
    final resultado = _cola.then((_) => operacion());
    _cola = resultado.then<void>((_) {}, onError: (Object _) {});
    return resultado;
  }

  Future<List<Medicion>> listar() async => List.of(await mediciones.listar())
    ..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Añade una medición; si [actualizarPerfil], el peso pasa al perfil
  /// (y con él a los cálculos, al IMC y a la próxima dieta). Cada medición
  /// guarda la altura usada para su IMC.
  Future<void> anadir(Medicion m, {bool actualizarPerfil = true}) =>
      anadirVarias([m], actualizarPerfil: actualizarPerfil);

  /// Añade varias mediciones con UNA sola escritura cifrada (importaciones de
  /// Health Connect: antes se reescribía el archivo entero por cada pesada).
  Future<void> anadirVarias(
    List<Medicion> nuevas, {
    bool actualizarPerfil = true,
  }) =>
      _serializar(
        () => _anadirVarias(nuevas, actualizarPerfil: actualizarPerfil),
      );

  static int _contadorIds = 0;

  /// Identidad única para mediciones nuevas sin id propio (ARQ-31):
  /// instante + contador del proceso; dos pesadas en el mismo
  /// segundo ya no colisionan ni se pisan.
  static String _nuevoId(Medicion m) =>
      'm_${m.fecha.toUtc().microsecondsSinceEpoch}_${_contadorIds++}';

  Future<void> _anadirVarias(
    List<Medicion> nuevas, {
    bool actualizarPerfil = true,
  }) async {
    if (nuevas.isEmpty) return;
    final p = await perfiles.cargar();
    final conId = [
      for (final m in nuevas) m.idPropio == null ? m.conId(_nuevoId(m)) : m,
    ];
    final ids = {for (final m in conId) m.id};
    final todas = [
      for (final x in await mediciones.listar())
        if (!ids.contains(x.id)) x,
      for (final m in conId) m.conAltura(p?.alturaCm),
    ];
    await mediciones.guardarTodas(todas);
    if (actualizarPerfil && p != null) {
      final ultima = todas.reduce((a, b) => a.fecha.isAfter(b.fecha) ? a : b);
      if (ids.contains(ultima.id)) {
        // RA3-ARQ-05: actualización atómica del campo peso sobre el
        // perfil vigente, sin pisar cambios de otros agregados.
        await perfiles.actualizar(
          (actual) => actual == null || actual.pesoKg == ultima.pesoKg
              ? null
              : actual.copiar(pesoKg: () => ultima.pesoKg),
        );
      }
    }
  }

  /// Registra en el historial el peso y la altura guardados desde PERFIL
  /// (fuente única del IMC). No duplica: si ya hay una medición de hoy con
  /// el mismo peso y la misma altura, no hace nada.
  Future<void> registrarDesdePerfil({
    required double pesoKg,
    double? alturaCm,
    required DateTime fecha,
  }) =>
      _serializar(
        () => _registrarDesdePerfil(
            pesoKg: pesoKg, alturaCm: alturaCm, fecha: fecha),
      );

  Future<void> _registrarDesdePerfil({
    required double pesoKg,
    double? alturaCm,
    required DateTime fecha,
  }) async {
    final lista = await mediciones.listar();
    final ultima = lista.isEmpty
        ? null
        : lista.reduce((a, b) => a.fecha.isAfter(b.fecha) ? a : b);
    if (ultima != null &&
        ultima.pesoKg == pesoKg &&
        (ultima.alturaCm ?? alturaCm) == alturaCm) {
      return;
    }
    final nueva = Medicion(
      fecha: fecha,
      pesoKg: pesoKg,
      alturaCm: alturaCm,
      origen: 'perfil',
    );
    await mediciones.guardarTodas([...lista, nueva.conId(_nuevoId(nueva))]);
  }

  /// Borra una medición. Si era la más reciente y el perfil tenía su peso,
  /// el perfil vuelve al peso de la medición anterior (el IMC sigue al
  /// historial real, nunca a una pesada borrada).
  Future<void> borrar(String id) => _serializar(() => _borrar(id));

  Future<void> _borrar(String id) async {
    final lista = await mediciones.listar();
    final restantes = [
      for (final x in lista)
        if (x.id != id) x,
    ];
    await mediciones.guardarTodas(restantes);
    final borrada = lista.where((x) => x.id == id).firstOrNull;
    if (borrada == null) return;
    final eraUltima = lista.every((x) => !x.fecha.isAfter(borrada.fecha));
    if (eraUltima) {
      // Reversión completa (ARQ-31): si no queda ninguna medición,
      // el peso borrado no se queda en el perfil: vuelve a null.
      // RA3-ARQ-05: atómico y solo si el perfil sigue con ese peso.
      final nuevoPeso = restantes.isEmpty
          ? null
          : restantes.reduce((a, b) => a.fecha.isAfter(b.fecha) ? a : b).pesoKg;
      await perfiles.actualizar(
        (actual) => actual == null || actual.pesoKg != borrada.pesoKg
            ? null
            : actual.copiar(pesoKg: () => nuevoPeso),
      );
    }
  }

  /// UX-13: objetivo del perfil para colorear la tendencia según lo
  /// que el usuario busca (bajar no siempre es «bien»).
  Future<Objetivo?> objetivo() async => (await perfiles.cargar())?.objetivo;

  /// UX-13: edita una medición conservando su identidad (mismo id):
  /// sustituye la anterior, no crea otra.
  Future<void> editar(Medicion m, {bool actualizarPerfil = true}) =>
      anadir(m, actualizarPerfil: actualizarPerfil);

  Future<(ResumenEvolucion?, Sexo?)> resumen() async {
    final p = await perfiles.cargar();
    final r = ResumenEvolucion.de(
      await mediciones.listar(),
      alturaCm: p?.alturaCm,
    );
    return (r, p?.sexo);
  }
}

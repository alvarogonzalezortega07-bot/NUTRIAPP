import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/modelos.dart';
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

abstract interface class FuenteMediciones {
  Future<List<Medicion>> leer(DateTime fin);
}

class AccesoMediciones implements Exception {
  const AccesoMediciones(this.mensaje);
  final String mensaje;
}

/// Casos de uso de EVOLUCIÓN Y PROGRESO.
class ServicioEvolucion {
  ServicioEvolucion(
      {required this.mediciones, required this.perfiles, this.fuente});

  final RepositorioMediciones mediciones;
  final RepositorioPerfil perfiles;
  final FuenteMediciones? fuente;

  Future<void> _escritura = Future.value();

  Future<T> _modificar<T>(Future<T> Function() operacion) {
    final resultado = _escritura.then((_) => operacion());
    _escritura =
        resultado.then((_) {}, onError: (Object error, StackTrace pila) {});
    return resultado;
  }

  Future<List<Medicion>> listar() async => List.of(await mediciones.listar())
    ..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Añade una medición; si [actualizarPerfil], el peso pasa al perfil
  /// (y con él a los cálculos y a la próxima dieta).
  Future<void> anadir(Medicion m, {bool actualizarPerfil = true}) =>
      _modificar(() async {
        final todas = [
          for (final x in await mediciones.listar())
            if (x.id != m.id) x,
          m,
        ];
        await mediciones.guardarTodas(todas);
        if (actualizarPerfil) {
          final p = await perfiles.cargar();
          if (p != null) {
            final ultima =
                todas.reduce((a, b) => a.fecha.isAfter(b.fecha) ? a : b);
            if (ultima.id == m.id) {
              await perfiles.guardar(p.copiar(pesoKg: () => m.pesoKg));
            }
          }
        }
      });

  Future<List<Medicion>> buscarImportables(DateTime hasta) async {
    final datos = await fuente?.leer(hasta) ?? [];
    final existentes = {
      for (final m in await mediciones.listar()) m.fecha.toUtc()
    };
    return [
      for (final dato in datos)
        if (existentes.add(dato.fecha.toUtc())) dato,
    ]..sort((a, b) => b.fecha.compareTo(a.fecha));
  }

  Future<int> importar(Iterable<Medicion> seleccionadas) {
    final seleccion = List.of(seleccionadas);
    return _modificar(() async {
      final actuales = await mediciones.listar();
      final fechas = {for (final m in actuales) m.fecha.toUtc()};
      final nuevas = [
        for (final m in seleccion)
          if (Medicion.validar(peso: m.pesoKg).isEmpty &&
              fechas.add(m.fecha.toUtc()))
            m,
      ];
      if (nuevas.isNotEmpty) {
        await mediciones.guardarTodas([...actuales, ...nuevas]);
      }
      return nuevas.length;
    });
  }

  Future<void> borrar(String id) => _modificar(() async {
        await mediciones.guardarTodas([
          for (final x in await mediciones.listar())
            if (x.id != id) x,
        ]);
      });

  Future<(ResumenEvolucion?, Sexo?)> resumen() async {
    final p = await perfiles.cargar();
    final r =
        ResumenEvolucion.de(await mediciones.listar(), alturaCm: p?.alturaCm);
    return (r, p?.sexo);
  }
}

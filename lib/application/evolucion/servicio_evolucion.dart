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
  Future<void> guardarTodas(List<Medicion> mediciones) async => _m = List.of(mediciones);
}

/// Casos de uso de EVOLUCIÓN Y PROGRESO.
class ServicioEvolucion {
  ServicioEvolucion({required this.mediciones, required this.perfiles});

  final RepositorioMediciones mediciones;
  final RepositorioPerfil perfiles;

  Future<List<Medicion>> listar() async =>
      List.of(await mediciones.listar())..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Añade una medición; si [actualizarPerfil], el peso pasa al perfil
  /// (y con él a los cálculos y a la próxima dieta).
  Future<void> anadir(Medicion m, {bool actualizarPerfil = true}) async {
    final todas = [
      for (final x in await mediciones.listar())
        if (x.id != m.id) x,
      m,
    ];
    await mediciones.guardarTodas(todas);
    if (actualizarPerfil) {
      final p = await perfiles.cargar();
      if (p != null) {
        final ultima = todas.reduce((a, b) => a.fecha.isAfter(b.fecha) ? a : b);
        if (ultima.id == m.id) await perfiles.guardar(p.copiar(pesoKg: () => m.pesoKg));
      }
    }
  }

  Future<void> borrar(String id) async => mediciones.guardarTodas([
        for (final x in await mediciones.listar())
          if (x.id != id) x,
      ]);

  Future<(ResumenEvolucion?, Sexo?)> resumen() async {
    final p = await perfiles.cargar();
    final r = ResumenEvolucion.de(await mediciones.listar(), alturaCm: p?.alturaCm);
    return (r, p?.sexo);
  }
}

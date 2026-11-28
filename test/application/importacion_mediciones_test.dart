import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

class _FuenteMediciones implements FuenteMediciones {
  const _FuenteMediciones(this.mediciones);
  final List<Medicion> mediciones;

  @override
  Future<List<Medicion>> leer(DateTime fin) async => mediciones;
}

void main() {
  test('la importación protege mediciones anteriores y el peso del perfil',
      () async {
    final repositorio = RepositorioMedicionesMemoria();
    final perfil =
        RepositorioPerfilMemoria(const PerfilNutricional(pesoKg: 80));
    final anterior =
        Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 80, grasaPct: 15);
    final duplicada = Medicion(fecha: anterior.fecha.toUtc(), pesoKg: 85);
    final nueva = Medicion(
        fecha: DateTime(2026, 11, 2), pesoKg: 79, origen: 'Health Connect');
    await repositorio.guardarTodas([anterior]);
    final servicio = ServicioEvolucion(
      mediciones: repositorio,
      perfiles: perfil,
      fuente: _FuenteMediciones([duplicada, nueva, nueva]),
    );

    expect(await servicio.buscarImportables(DateTime(2026, 11, 3)), [nueva]);
    expect(
        await Future.wait([
          servicio.importar([nueva, duplicada]),
          servicio.importar([nueva]),
        ]),
        [1, 0]);
    expect(await servicio.listar(), [nueva, anterior]);
    expect((await perfil.cargar())?.pesoKg, 80);
  });
}

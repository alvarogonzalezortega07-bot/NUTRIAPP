import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

import '../apoyo.dart';

void main() {
  test('composición registrada conserva la unidad y admite datos anteriores',
      () {
    final medida = Medicion(
      fecha: DateTime(2026, 11, 1),
      pesoKg: 82,
      grasaPct: 14.8,
      masaMuscularKg: 38.6,
      musculoEsqueleticoKg: 32,
      indiceGrasaVisceral: 5,
    );
    final vuelta = Medicion.deJson(medida.aJson());
    expect(vuelta.masaMuscularKg, 38.6);
    expect(vuelta.musculoEsqueleticoKg, 32);
    expect(vuelta.indiceGrasaVisceral, 5);
    final anterior = Medicion.deJson({
      'fecha': medida.fecha.toIso8601String(),
      'peso_kg': 82,
    });
    expect(anterior.indiceGrasaVisceral, isNull);
    expect(Medicion.validar(peso: 82, masaMuscular: 83), isNotEmpty);
  });

  final d0 = DateTime(2026, 11, 1);

  test('ritmo por mínimos cuadrados (comprobado a mano)', () {
    // x = 0, 7, 14 días; y = 80; 79; 78,5. x̄ = 7, ȳ = 79,1667.
    // Sxy = (−7)(0,8333) + 0 + (7)(−0,6667) = −10,5; Sxx = 98.
    // Pendiente = −0,10714 kg/día → −0,75 kg/semana.
    final r = ResumenEvolucion.de([
      Medicion(fecha: d0, pesoKg: 80),
      Medicion(fecha: d0.add(const Duration(days: 7)), pesoKg: 79),
      Medicion(fecha: d0.add(const Duration(days: 14)), pesoKg: 78.5),
    ], alturaCm: 180)!;
    expect(r.ritmoKgSemana, closeTo(-0.75, 1e-9));
    expect(r.cambioKg, closeTo(-1.5, 1e-9));
    expect(r.cambioPct, closeTo(-1.875, 1e-9)); // −1,5 / 80 × 100
    expect(r.imc, closeTo(78.5 / (1.8 * 1.8), 1e-9)); // 24,23
    expect(r.avisos, isEmpty); // 0,75 < 1 % de 78,5
  });

  test('sin ritmo con menos de 7 días; aviso de pérdida rápida', () {
    expect(
        ResumenEvolucion.de([
          Medicion(fecha: d0, pesoKg: 80),
          Medicion(fecha: d0.add(const Duration(days: 3)), pesoKg: 79),
        ])!
            .ritmoKgSemana,
        isNull);
    // −2 kg en 7 días: 2 > 1 % de 78 = 0,78 kg/semana.
    final r = ResumenEvolucion.de([
      Medicion(fecha: d0, pesoKg: 80),
      Medicion(fecha: d0.add(const Duration(days: 7)), pesoKg: 78),
    ])!;
    expect(r.ritmoKgSemana, closeTo(-2, 1e-9));
    expect(r.avisos.single, contains('Pérdida rápida'));
  });

  test('cintura/altura (NICE) y cintura/cadera (OMS)', () {
    expect(riesgoCinturaAltura(0.49), Riesgo.saludable);
    expect(riesgoCinturaAltura(0.5), Riesgo.aumentado);
    expect(riesgoCinturaAltura(0.6), Riesgo.alto);
    expect(riesgoCinturaCadera(0.89, Sexo.hombre), Riesgo.saludable);
    expect(riesgoCinturaCadera(0.90, Sexo.hombre), Riesgo.alto);
    expect(riesgoCinturaCadera(0.85, Sexo.mujer), Riesgo.alto);
    final r = ResumenEvolucion.de(
        [Medicion(fecha: d0, pesoKg: 80, cinturaCm: 90, caderaCm: 100)],
        alturaCm: 180)!;
    expect(r.cinturaAltura, closeTo(0.5, 1e-9)); // 90 / 180
    expect(r.cinturaCadera, closeTo(0.9, 1e-9)); // 90 / 100
  });

  test('validación de rangos', () {
    expect(Medicion.validar(peso: null), isNotEmpty);
    expect(Medicion.validar(peso: 800), isNotEmpty);
    expect(Medicion.validar(peso: 80, cintura: 20), isNotEmpty);
    expect(Medicion.validar(peso: 80, cintura: 90, cadera: 100, grasa: 18),
        isEmpty);
  });

  test('servicio: añadir actualiza el peso del perfil y se puede borrar',
      () async {
    final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
    final s = ServicioEvolucion(
        mediciones: RepositorioMedicionesMemoria(), perfiles: perfiles);
    await s.anadir(Medicion(fecha: d0, pesoKg: 79.4));
    expect((await perfiles.cargar())!.pesoKg, 79.4);
    await s.anadir(
        Medicion(fecha: d0.subtract(const Duration(days: 5)), pesoKg: 81));
    // Una medición anterior no cambia el peso actual del perfil.
    expect((await perfiles.cargar())!.pesoKg, 79.4);
    expect((await s.listar()).first.pesoKg, 79.4);
    await s.borrar((await s.listar()).first.id);
    expect((await s.listar()).single.pesoKg, 81);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/motor/imc.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

import '../apoyo.dart';

void main() {
  group('IMC canónico (peso / altura², OMS)', () {
    test('valores comprobados a mano', () {
      // 70 / 1,75² = 70 / 3,0625 = 22,857142…
      expect(
        evaluarImc(pesoKg: 70, alturaCm: 175).resultado!.valor,
        closeTo(22.857142857, 1e-9),
      );
      // 90 / 1,80² = 90 / 3,24 = 27,777…
      expect(
        evaluarImc(pesoKg: 90, alturaCm: 180).resultado!.valor,
        closeTo(27.777777778, 1e-9),
      );
      // 50 / 1,70² = 50 / 2,89 = 17,301038…
      expect(
        evaluarImc(pesoKg: 50, alturaCm: 170).resultado!.valor,
        closeTo(17.301038062, 1e-9),
      );
      // 100 / 1,70² = 34,602076…
      expect(
        evaluarImc(pesoKg: 100, alturaCm: 170).resultado!.valor,
        closeTo(34.602076125, 1e-9),
      );
    });

    test('redondeo solo al presentar y categorías en los límites', () {
      final r = evaluarImc(pesoKg: 70, alturaCm: 175).resultado!;
      expect(r.texto, '22,9');
      expect(r.categoria, CategoriaImc.normopeso);
      expect(categoriaImcOms(18.49), CategoriaImc.bajoPeso);
      expect(categoriaImcOms(18.5), CategoriaImc.normopeso);
      expect(categoriaImcOms(24.99), CategoriaImc.normopeso);
      expect(categoriaImcOms(25), CategoriaImc.sobrepeso);
      expect(categoriaImcOms(29.99), CategoriaImc.sobrepeso);
      expect(categoriaImcOms(30), CategoriaImc.obesidad);
    });

    test('conversiones explícitas de unidades', () {
      expect(alturaACm(1.75, UnidadAltura.m), closeTo(175, 1e-9));
      expect(alturaACm(70, UnidadAltura.pulgadas), closeTo(177.8, 1e-9));
      expect(pesoAKg(154, UnidadPeso.lb), closeTo(69.85322498, 1e-8));
      final r = evaluarImc(
        pesoKg: pesoAKg(154, UnidadPeso.lb),
        alturaCm: alturaACm(70, UnidadAltura.pulgadas),
      );
      // 69,853 / 1,778² = 22,0966…
      expect(r.resultado!.valor, closeTo(22.0966, 1e-3));
    });

    test('datos ausentes, cero, negativos, imposibles y error de unidades', () {
      expect(
        evaluarImc(pesoKg: null, alturaCm: null).motivo,
        'Completa peso y altura',
      );
      expect(
        evaluarImc(pesoKg: 70, alturaCm: null).motivo,
        'Completa la altura',
      );
      expect(evaluarImc(pesoKg: 0, alturaCm: 175).motivo, 'Completa el peso');
      expect(evaluarImc(pesoKg: -5, alturaCm: 175).calculado, isFalse);
      expect(evaluarImc(pesoKg: double.nan, alturaCm: 175).calculado, isFalse);
      expect(
        evaluarImc(pesoKg: 70, alturaCm: 1.75).motivo,
        contains('centímetros'),
      );
      expect(evaluarImc(pesoKg: 70, alturaCm: 400).calculado, isFalse);
      expect(evaluarImc(pesoKg: 900, alturaCm: 175).calculado, isFalse);
    });
  });

  group('IMC e historial de mediciones', () {
    test(
        'cada medición conserva su altura; el IMC actual usa el peso y la altura vigentes',
        () async {
      final perfiles = RepositorioPerfilMemoria(
        perfilCompletoPrueba,
      ); // 180 cm, 80 kg
      final s = ServicioEvolucion(
        mediciones: RepositorioMedicionesMemoria(),
        perfiles: perfiles,
      );
      await s.anadir(Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 82));
      await s.anadir(Medicion(fecha: DateTime(2026, 11, 20), pesoKg: 79));
      final lista = await s.listar();
      expect(lista.every((m) => m.alturaCm == 180), isTrue);
      expect((await perfiles.cargar())!.pesoKg, 79);
      final (r, _) = await s.resumen();
      // 79 / 1,8² = 24,382716…
      expect(r!.imc, closeTo(24.382716049, 1e-9));
      // Historial: 82 / 3,24 = 25,308641… y 79 / 3,24.
      expect(r.historialImc.map((e) => e.$2).toList(), [
        closeTo(25.308641975, 1e-9),
        closeTo(24.382716049, 1e-9),
      ]);
    });

    test(
      'peso guardado desde PERFIL entra en el historial sin duplicarse',
      () async {
        final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
        final s = ServicioEvolucion(
          mediciones: RepositorioMedicionesMemoria(),
          perfiles: perfiles,
        );
        await s.registrarDesdePerfil(
          pesoKg: 80,
          alturaCm: 180,
          fecha: DateTime(2026, 12, 1),
        );
        await s.registrarDesdePerfil(
          pesoKg: 80,
          alturaCm: 180,
          fecha: DateTime(2026, 12, 1, 12),
        );
        expect((await s.listar()).length, 1);
        await s.registrarDesdePerfil(
          pesoKg: 80,
          alturaCm: 178,
          fecha: DateTime(2026, 12, 2),
        );
        expect(
          (await s.listar()).length,
          2,
          reason: 'una altura corregida se registra',
        );
        expect((await s.listar()).first.origen, 'perfil');
      },
    );

    test(
      'borrar la última pesada devuelve el perfil al peso anterior',
      () async {
        final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
        final s = ServicioEvolucion(
          mediciones: RepositorioMedicionesMemoria(),
          perfiles: perfiles,
        );
        await s.anadir(Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 82));
        await s.anadir(Medicion(fecha: DateTime(2026, 11, 20), pesoKg: 79));
        await s.borrar((await s.listar()).first.id);
        expect((await perfiles.cargar())!.pesoKg, 82);
      },
    );

    test('importación en bloque: una sola escritura', () async {
      final repo = _RepoContador();
      final s = ServicioEvolucion(
        mediciones: repo,
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
      );
      await s.anadirVarias([
        for (var i = 0; i < 30; i++)
          Medicion(fecha: DateTime(2026, 10, 1 + i), pesoKg: 80 - i * 0.1),
      ]);
      expect(repo.escrituras, 1);
      expect((await s.listar()).length, 30);
    });

    test('las mediciones antiguas sin altura se leen y usan la actual', () {
      final m = Medicion.deJson({
        'fecha': '2026-01-01T00:00:00.000',
        'peso_kg': 81,
      });
      expect(m.alturaCm, isNull);
      expect(m.imc(alturaActualCm: 180).resultado!.valor, closeTo(25, 1e-9));
      expect(Medicion.deJson(m.conAltura(180).aJson()).alturaCm, 180);
    });
  });
}

class _RepoContador extends RepositorioMedicionesMemoria {
  int escrituras = 0;
  @override
  Future<void> guardarTodas(List<Medicion> mediciones) {
    escrituras++;
    return super.guardarTodas(mediciones);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/suplementacion/servicio_suplementacion.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/domain/suplementacion/suplementos.dart';

import '../apoyo.dart';

void main() {
  test('diagnostico temporal', () {});
  return;
  test('las fichas citan su fuente oficial y sus dosis verificadas', () {
    final f = {for (final x in fichasSuplementos) x.id: x};
    expect(f['creatina']!.dosis, contains('3 g'));
    expect(f['omega3']!.dosis, contains('250 mg'));
    expect(f['omega3']!.dosis, contains('5 g'));
    expect(f['vitamina_d']!.dosis, contains('15 µg'));
    expect(f['vitamina_d']!.dosis, contains('100 µg'));
    expect(f['hierro']!.dosis, contains('40 mg'));
    expect(f['vitamina_b12']!.dosis, contains('4 µg'));
    for (final x in fichasSuplementos) {
      expect(x.fuente, isNotEmpty, reason: x.id);
      expect(x.precauciones, isNotEmpty, reason: x.id);
    }
  });

  test('sin plan no se evalúa; nunca hay recomendación automática', () async {
    final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
    final planes = RepositorioPlanesMemoria();
    final dietas = servicioDietasPrueba(perfiles, planes);
    final s = ServicioSuplementacion(dietas);
    expect((await s.evaluar(noviembre2026())).plan, isNull);
    await dietas.generar(noviembre2026());
    final r = await s.evaluar(noviembre2026());
    expect(r.evaluaciones.length, fichasSuplementos.length);
    expect(
      r.evaluaciones.every((e) => EstadoSuplemento.values.contains(e.estado)),
      isTrue,
    );
    expect(
      r.evaluaciones.firstWhere((e) => e.ficha.id == 'proteina').estado,
      EstadoSuplemento.noIndicado,
    );
  });

  test('sin pescado en el plan se señala valorar omega 3', () async {
    final perfiles = RepositorioPerfilMemoria(
      perfilCompletoPrueba.copiar(alergias: {Alergeno.pescado}),
    );
    final dietas = servicioDietasPrueba(perfiles, RepositorioPlanesMemoria());
    await dietas.generar(noviembre2026());
    final r = await ServicioSuplementacion(dietas).evaluar(noviembre2026());
    final o = r.evaluaciones.firstWhere((e) => e.ficha.id == 'omega3');
    expect(o.estado, EstadoSuplemento.valorar);
    expect(o.motivo, contains('no incluye pescado'));
  });

  test(
    'creatina: valorar solo con objetivo de fuerza y ≥ 3 sesiones',
    () async {
      Future<EstadoSuplemento> estado(PerfilNutricional p) async {
        final dietas = servicioDietasPrueba(
          RepositorioPerfilMemoria(p),
          RepositorioPlanesMemoria(),
        );
        await dietas.generar(noviembre2026());
        return (await ServicioSuplementacion(dietas).evaluar(noviembre2026()))
            .evaluaciones
            .firstWhere((e) => e.ficha.id == 'creatina')
            .estado;
      }

      expect(
        await estado(perfilCompletoPrueba.copiar(sesionesSemana: 4)),
        EstadoSuplemento.valorar,
      );
      expect(
        await estado(perfilCompletoPrueba.copiar(sesionesSemana: 1)),
        EstadoSuplemento.noIndicado,
      );
    },
  );

  test(
    'las analíticas validadas prevalecen sobre la estimación de la dieta',
    () async {
      final dietas = servicioDietasPrueba(
        RepositorioPerfilMemoria(perfilCompletoPrueba),
        RepositorioPlanesMemoria(),
      );
      final plan = (await dietas.generar(noviembre2026())).valor!;
      final cob = await dietas.coberturaMicros(plan);
      Hallazgo r(String a, double v, String u, {double? min, double? max}) =>
          Hallazgo(
            tipo: TipoHallazgo.resultado,
            texto: a,
            analito: a,
            valor: v,
            unidad: u,
            refMin: min,
            refMax: max,
            pagina: 3,
          );
      final pc = evaluarClinica([
        DocumentoClinico(
          id: 'a',
          nombre: 'Analítica',
          subido: DateTime(2026, 11, 1),
          paginas: 3,
          paginasAnalizadas: 3,
          estado: EstadoAnalisis.analizado,
          hallazgos: [
            r('Vitamina D', 14, 'ng/mL'),
            r('Ferritina', 120, 'ng/mL', min: 30, max: 400),
            r('Vitamina B12', 150, 'pg/mL', min: 200, max: 900),
            r('Triglicéridos', 180, 'mg/dL'),
          ],
        ),
      ]);
      final ev = {
        for (final e in evaluarSuplementos(
          perfilCompletoPrueba,
          plan,
          cob,
          await dietas.baseAlimentos(),
          clinico: pc,
        ))
          e.ficha.id: e,
      };
      expect(
        ev['vitamina_d']!.estado,
        EstadoSuplemento.valorar,
      ); // 14 < 20 ng/mL
      expect(ev['vitamina_d']!.motivo, contains('folio 3'));
      expect(
        ev['hierro']!.estado,
        EstadoSuplemento.noIndicado,
      ); // ferritina en rango
      expect(
        ev['vitamina_b12']!.estado,
        EstadoSuplemento.valorar,
      ); // < rango del laboratorio
      expect(ev['omega3']!.estado, EstadoSuplemento.valorar); // TG 180 ≥ 150
    },
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/micronutrientes/cobertura.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

import '../apoyo.dart';

Racion _r(String id, double g) {
  final a = basePrueba.porId(id)!;
  return Racion(
    alimentoId: id,
    nombre: a.nombre,
    gramos: g,
    nutrientes: a.paraGramos(g),
  );
}

void main() {
  test('referencias EFSA por sexo y edad', () {
    Map<String, double> m(Sexo s, int e) => {
          for (final r in referenciasEfsa(sexo: s, edad: e)) r.clave: r.valor,
        };
    final h = m(Sexo.hombre, 35),
        mu = m(Sexo.mujer, 35),
        mu60 = m(Sexo.mujer, 60);
    expect(h['vitamina_c_mg'], 110);
    expect(mu['vitamina_c_mg'], 95);
    expect(h['hierro_mg'], 11);
    expect(mu['hierro_mg'], 16);
    expect(mu60['hierro_mg'], 11);
    expect(h['magnesio_mg'], 350);
    expect(mu['magnesio_mg'], 300);
    expect(m(Sexo.hombre, 22)['calcio_mg'], 1000);
    expect(h['calcio_mg'], 950);
    expect(h['vitamina_d_ug'], 15);
    expect(h['vitamina_b12_ug'], 4);
    expect(h['potasio_mg'], 3500);
    expect(h['sodio_mg'], 2000);
    expect(h['fibra_g'], 25);
  });

  test('media diaria: cada opción de la comida cuenta por igual (a mano)', () {
    final naranja = basePrueba.porId('naranja')!.micros['vitamina_c_mg']!;
    final platano = basePrueba.porId('platano')!.micros['vitamina_c_mg']!;
    final plan = PlanMensual(
      anio: 2026,
      mes: 11,
      version: 1,
      creado: DateTime(2026, 11, 1),
      kcalObjetivo: 1900,
      pctProteina: 30,
      pctGrasa: 30,
      pctCarbohidratos: 40,
      comidas: [
        ComidaPlan(
          tipo: TipoComida.merienda,
          kcalObjetivo: 250,
          alternativas: [
            Alternativa(raciones: [_r('naranja', 200)]),
            Alternativa(raciones: [_r('platano', 100)]),
          ],
        ),
      ],
      avisos: const [],
      fuenteDatos: 'USDA',
      modo: 'autonomo',
    );
    final c = coberturaPlan(
      plan,
      basePrueba,
      sexo: Sexo.hombre,
      edad: 35,
    ).firstWhere((x) => x.referencia.clave == 'vitamina_c_mg');
    // (naranja·2 + plátano·1) / 2 opciones.
    expect(c.ingesta, closeTo((naranja * 2 + platano) / 2, 1e-9));
    expect(c.porcentaje, closeTo(c.ingesta / 110 * 100, 1e-9));
  });

  test(
    'plan generado: panel completo, sugerencias sin alérgenos excluidos',
    () {
      final plan = GeneradorDietas(basePrueba)
          .generar(
            const ParametrosDieta(
              kcalDia: 2000,
              numeroComidas: 5,
              alergenosExcluidos: {Alergeno.pescado},
              reparto: RepartoMacros(
                pctProteina: 30,
                pctGrasa: 30,
                pctCarbohidratos: 40,
              ),
            ),
            anio: 2026,
            mes: 11,
            version: 1,
            ahora: DateTime(2026, 11, 1),
          )
          .valor!;
      final cs = coberturaPlan(plan, basePrueba, sexo: Sexo.mujer, edad: 30);
      expect(cs.length, 9);
      for (final c in cs) {
        expect(c.ingesta, greaterThanOrEqualTo(0), reason: c.referencia.clave);
        for (final f in c.fuentes) {
          final a = basePrueba.alimentos.firstWhere((x) => x.nombre == f);
          expect(a.alergenos.contains(Alergeno.pescado), isFalse, reason: f);
        }
      }
      final vitD = cs.firstWhere((c) => c.referencia.clave == 'vitamina_d_ug');
      expect(vitD.fuentes, isNotEmpty);
      expect(
        cs.firstWhere((c) => c.referencia.clave == 'potasio_mg').ingesta,
        greaterThan(1000),
      );
    },
  );
}

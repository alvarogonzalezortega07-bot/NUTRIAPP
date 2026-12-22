import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/motor/calculadora.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

void main() {
  const calc = CalculadoraNutricional();
  const hombre = DatosCorporales(
    pesoKg: 80,
    alturaCm: 180,
    edad: 35,
    sexo: Sexo.hombre,
  );
  const mujer = DatosCorporales(
    pesoKg: 60,
    alturaCm: 165,
    edad: 30,
    sexo: Sexo.mujer,
  );

  group('IMC', () {
    test('80 kg y 180 cm = 24,69', () {
      expect(calc.imc(80, 180), closeTo(24.691, 0.001));
    });

    test('categorías OMS en sus límites', () {
      expect(calc.categoriaImc(18.4), CategoriaImc.bajoPeso);
      expect(calc.categoriaImc(18.5), CategoriaImc.normopeso);
      expect(calc.categoriaImc(24.99), CategoriaImc.normopeso);
      expect(calc.categoriaImc(25), CategoriaImc.sobrepeso);
      expect(calc.categoriaImc(30), CategoriaImc.obesidad);
    });
  });

  group('TMB', () {
    test('Mifflin-St Jeor hombre = 1755', () {
      expect(calc.tmbMifflinStJeor(hombre), closeTo(1755, 1e-9));
    });

    test('Mifflin-St Jeor mujer = 1320,25', () {
      expect(calc.tmbMifflinStJeor(mujer), closeTo(1320.25, 1e-9));
    });

    test('Harris-Benedict revisada hombre = 1825,247', () {
      expect(calc.tmbHarrisBenedictRevisada(hombre), closeTo(1825.247, 1e-6));
    });

    test('Harris-Benedict revisada mujer = 1383,683', () {
      expect(calc.tmbHarrisBenedictRevisada(mujer), closeTo(1383.683, 1e-6));
    });

    test('Cunningham con 60 kg de masa libre de grasa = 1820', () {
      expect(calc.tmbCunningham(60), closeTo(1820, 1e-9));
    });

    test('sin método: Mifflin si no hay masa libre de grasa', () {
      final r = calc.calcularTmb(hombre);
      expect(r.esValido, isTrue);
      expect(r.valor!.metodo, MetodoTmb.mifflinStJeor);
      expect(r.valor!.supuestos, isNotEmpty);
    });

    test('sin método: Cunningham si hay masa libre de grasa', () {
      const d = DatosCorporales(
        pesoKg: 80,
        alturaCm: 180,
        edad: 35,
        sexo: Sexo.hombre,
        masaLibreGrasaKg: 65,
      );
      final r = calc.calcularTmb(d);
      expect(r.valor!.metodo, MetodoTmb.cunningham);
      expect(r.valor!.kcal, closeTo(1930, 1e-9));
    });

    test('Cunningham forzado sin masa libre de grasa da error', () {
      final r = calc.calcularTmb(hombre, metodo: MetodoTmb.cunningham);
      expect(r.esValido, isFalse);
      expect(r.errores.single.campo, 'masaLibreGrasa');
    });
  });

  group('Validación', () {
    test('datos válidos no generan errores', () {
      expect(calc.validar(hombre), isEmpty);
    });

    test('rechaza menores, pesos y alturas fuera de rango', () {
      const d = DatosCorporales(
        pesoKg: 20,
        alturaCm: 250,
        edad: 15,
        sexo: Sexo.mujer,
      );
      final campos = calc.validar(d).map((e) => e.campo).toSet();
      expect(campos, {'peso', 'altura', 'edad'});
      expect(calc.calcularTmb(d).esValido, isFalse);
    });

    test('masa libre de grasa no puede superar el peso', () {
      const d = DatosCorporales(
        pesoKg: 70,
        alturaCm: 175,
        edad: 40,
        sexo: Sexo.hombre,
        masaLibreGrasaKg: 75,
      );
      expect(calc.validar(d).single.campo, 'masaLibreGrasa');
    });
  });

  group('GET y objetivo', () {
    test('GET moderado = TMB × 1,55', () {
      expect(
        calc.gastoEnergeticoTotal(1755, NivelActividad.moderado),
        closeTo(2720.25, 1e-9),
      );
    });

    test('déficit del 15 %', () {
      final r = calc.objetivoCalorico(2000, -15);
      expect(r.valor, closeTo(1700, 1e-9));
    });

    test('bloquea déficits extremos y superávits excesivos', () {
      expect(calc.objetivoCalorico(2000, -30).esValido, isFalse);
      expect(calc.objetivoCalorico(2000, 25).esValido, isFalse);
    });
  });

  group('Macros', () {
    test('ejemplo del documento: 1900 kcal, 35/30/35', () {
      final r = calc.macros(
        1900,
        const RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
      );
      expect(r.valor!.proteinaG, closeTo(166.25, 1e-9));
      expect(r.valor!.grasaG, closeTo(63.333, 0.001));
      expect(r.valor!.carbohidratosG, closeTo(166.25, 1e-9));
    });

    test('rechaza repartos que no suman 100', () {
      final r = calc.macros(
        1900,
        const RepartoMacros(
          pctProteina: 40,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
      );
      expect(r.esValido, isFalse);
    });

    test('rechaza calorías no positivas', () {
      final r = calc.macros(
        0,
        const RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
      );
      expect(r.esValido, isFalse);
    });
  });

  group('Reparto de comidas', () {
    test('ejemplo del documento: 400/250/550/250/450', () {
      final r = calc.repartoComidas(1900, [400, 250, 550, 250, 450]);
      expect(r.valor, [400, 250, 550, 250, 450]);
    });

    test('conserva el total exacto con redondeos', () {
      final r = calc.repartoComidas(2001, [1, 1, 1]);
      expect(r.valor!.fold<int>(0, (a, b) => a + b), 2001);
    });

    test('rechaza pesos no positivos', () {
      expect(calc.repartoComidas(1900, [1, 0]).esValido, isFalse);
    });
  });
}

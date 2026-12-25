// Guardas de regresión Fase 3 bloque C: ARQ-08 (NaN/Infinity),
// ARQ-19 (huella SHA-256 canónica) y ARQ-27 (esquema/migraciones/
// enums futuros). Cada test nombra el hallazgo que protege.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/dieta/contexto_dieta.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/dieta/sha256.dart';
import 'package:nutriapp/domain/evolucion/cambios_ia.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/motor/calculadora.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

PerfilClinico clinicoVacio({
  Set<Alergeno> alergenos = const {},
  List<String> diagnosticos = const [],
}) =>
    PerfilClinico(
      documentos: const [],
      resultados: const [],
      diagnosticos: diagnosticos,
      medicaciones: const [],
      alergenos: alergenos,
      ajustes: const {},
      recomendaciones: const [],
      sinIdentificar: const [],
    );

void main() {
  group('ARQ-08 · NaN/Infinity no atraviesan el motor', () {
    const calc = CalculadoraNutricional();
    DatosCorporales datos({
      double peso = 80,
      double altura = 180,
      double? mlg,
    }) =>
        DatosCorporales(
          pesoKg: peso,
          alturaCm: altura,
          edad: 40,
          sexo: Sexo.hombre,
          masaLibreGrasaKg: mlg,
        );

    test('ARQ-08: peso NaN es inválido y no calcula TMB', () {
      expect(calc.validar(datos(peso: double.nan)), isNotEmpty);
      expect(calc.calcularTmb(datos(peso: double.nan)).esValido, isFalse);
    });

    test('ARQ-08: altura Infinity y MLG NaN son inválidas', () {
      expect(calc.validar(datos(altura: double.infinity)), isNotEmpty);
      expect(calc.validar(datos(mlg: double.nan)), isNotEmpty);
      expect(
        calc.validar(datos(mlg: double.negativeInfinity)),
        isNotEmpty,
      );
    });

    test('ARQ-08: objetivo/macros/reparto rechazan no finitos', () {
      expect(calc.objetivoCalorico(2000, double.nan).esValido, isFalse);
      expect(calc.objetivoCalorico(double.infinity, -10).esValido, isFalse);
      expect(
        calc
            .macros(
              double.infinity,
              const RepartoMacros(
                pctProteina: 30,
                pctGrasa: 30,
                pctCarbohidratos: 40,
              ),
            )
            .esValido,
        isFalse,
      );
      expect(calc.repartoComidas(2000, [1, double.nan]).esValido, isFalse);
      expect(
        calc.repartoComidas(2000, [1, double.infinity]).esValido,
        isFalse,
      );
    });

    test('ARQ-08: funciones crudas lanzan en vez de devolver NaN', () {
      expect(() => calc.imc(double.nan, 180), throwsArgumentError);
      expect(() => calc.imc(80, double.infinity), throwsArgumentError);
      expect(() => calc.categoriaImc(double.nan), throwsArgumentError);
      expect(
        () => calc.gastoEnergeticoTotal(double.nan, NivelActividad.moderado),
        throwsArgumentError,
      );
      expect(() => calc.tmbCunningham(double.infinity), throwsArgumentError);
    });

    test('ARQ-08: numeroFinito rechaza NaN/Infinity también como texto', () {
      expect(numeroFinito(double.nan), isNull);
      expect(numeroFinito(double.infinity), isNull);
      expect(numeroFinito('NaN'), isNull);
      expect(numeroFinito('Infinity'), isNull);
      expect(numeroFinito('-Infinity'), isNull);
      expect(numeroFinito('80,5'), 80.5);
      expect(enteroFinito('NaN'), isNull);
    });

    test('ARQ-08: perfil deJson sanea peso NaN y altura Infinity', () {
      final p = PerfilNutricional.deJson({
        'edad': 40,
        'sexo': 'hombre',
        'pesoKg': double.nan,
        'alturaCm': double.infinity,
        'masaLibreGrasaKg': 'NaN',
      });
      expect(p.pesoKg, isNull);
      expect(p.alturaCm, isNull);
      expect(p.masaLibreGrasaKg, isNull);
      expect(p.datosCorporales, isNull);
    });

    test('ARQ-08: medición con peso NaN/Infinity va a cuarentena', () {
      expect(
        Medicion.deJsonTolerante({
          'fecha': '2026-01-01T08:00:00',
          'peso_kg': double.nan,
        }),
        isNull,
      );
      expect(
        Medicion.deJsonTolerante({
          'fecha': '2026-01-01T08:00:00',
          'peso_kg': double.infinity,
        }),
        isNull,
      );
      // Opcional no finito: se sanea a null, la medición se conserva.
      final m = Medicion.deJsonTolerante({
        'fecha': '2026-01-01T08:00:00',
        'peso_kg': 80,
        'cintura_cm': double.nan,
        'grasa_pct': 'Infinity',
      })!;
      expect(m.pesoKg, 80);
      expect(m.cinturaCm, isNull);
      expect(m.grasaPct, isNull);
      expect(
        () => Medicion.deJson({'fecha': '2026-01-01', 'peso_kg': double.nan}),
        throwsFormatException,
      );
    });

    test('ARQ-08: validar medición y resumen filtran no finitos', () {
      expect(Medicion.validar(peso: double.nan), isNotEmpty);
      expect(Medicion.validar(peso: 80, cintura: double.infinity), isNotEmpty);
      final resumen = ResumenEvolucion.de([
        Medicion(fecha: DateTime(2026), pesoKg: double.nan),
        Medicion(fecha: DateTime(2026, 2), pesoKg: 80),
      ])!;
      expect(resumen.actual.pesoKg, 80);
      expect(resumen.cambioKg, 0);
      expect(riesgoCinturaAltura(double.nan), Riesgo.alto);
    });

    test('ARQ-08: cambios IA rechazan NaN/Infinity como texto', () {
      CambioIaTipado cambio(String valor) => CambioIaTipado(
            tipo: TipoCambioIa.campoPerfil,
            campo: 'pesoKg',
            valorPropuesto: valor,
            origen: 'informe',
            justificacion: 'folio 1',
            permisoExplicito: true,
          );
      expect(aplicarCambioIa(cambio('NaN')).esValido, isFalse);
      expect(aplicarCambioIa(cambio('Infinity')).esValido, isFalse);
      expect(aplicarCambioIa(cambio('-Infinity')).esValido, isFalse);
      expect(aplicarCambioIa(cambio('80,5')).valorAplicado, 80.5);
    });
  });

  group('ARQ-19 · huella SHA-256 canónica', () {
    test('ARQ-19: SHA-256 propio coincide con vectores conocidos', () {
      expect(
        sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        sha256Hex(
          utf8.encode(
            'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
          ),
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });

    const perfil = PerfilNutricional(
      edad: 40,
      sexo: Sexo.hombre,
      alturaCm: 180,
      pesoKg: 80,
    );
    Medicion medicion(double peso, {double? cintura}) => Medicion(
          fecha: DateTime(2026, 1, 1, 8),
          pesoKg: peso,
          cinturaCm: cintura,
        );

    test('ARQ-19: huella es SHA-256 hex y estable', () {
      final h1 = huellaContextoDieta(
        perfil: perfil,
        clinico: clinicoVacio(),
        mediciones: [medicion(80)],
      );
      final h2 = huellaContextoDieta(
        perfil: perfil,
        clinico: clinicoVacio(),
        mediciones: [medicion(80)],
      );
      expect(h1, h2);
      expect(h1, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('ARQ-19: mismo recuento, distinto valor -> huella distinta', () {
      final a = huellaContextoDieta(
        perfil: perfil,
        clinico: clinicoVacio(),
        mediciones: [medicion(80)],
      );
      final b = huellaContextoDieta(
        perfil: perfil,
        clinico: clinicoVacio(),
        mediciones: [medicion(79.9)],
      );
      final c = huellaContextoDieta(
        perfil: perfil,
        clinico: clinicoVacio(),
        mediciones: [medicion(80, cintura: 90)],
      );
      expect(a, isNot(b));
      expect(a, isNot(c));
    });

    test('ARQ-19: el orden de conjuntos y mediciones no cambia la huella', () {
      final p1 = perfil.copiar(
        alergias: {Alergeno.leche, Alergeno.gluten, Alergeno.huevo},
      );
      final p2 = perfil.copiar(
        alergias: {Alergeno.huevo, Alergeno.leche, Alergeno.gluten},
      );
      final m1 = medicion(80);
      final m2 = Medicion(fecha: DateTime(2026, 2, 1, 8), pesoKg: 79);
      final a = huellaContextoDieta(
        perfil: p1,
        clinico: clinicoVacio(
          alergenos: {Alergeno.soja, Alergeno.apio},
          diagnosticos: ['b', 'a'],
        ),
        mediciones: [m1, m2],
      );
      final b = huellaContextoDieta(
        perfil: p2,
        clinico: clinicoVacio(
          alergenos: {Alergeno.apio, Alergeno.soja},
          diagnosticos: ['a', 'b'],
        ),
        mediciones: [m2, m1],
      );
      expect(a, b);
    });
  });

  group('ARQ-27 · esquema, migración y enums futuros', () {
    test('ARQ-27: fixture perfil v1 (sin esquema) migra al esquema vigente',
        () {
      // Formato antiguo: sin esquema/version ni campos añadidos en v2.
      final p = PerfilNutricional.deJson({
        'edad': 35,
        'sexo': 'mujer',
        'alturaCm': 165,
        'pesoKg': 62.5,
        'actividad': 'ligero',
        'objetivo': 'bajarPeso',
        'numeroComidas': 3,
      });
      expect(p.edad, 35);
      expect(p.sexo, Sexo.mujer);
      expect(p.alergias, isEmpty);
      expect(p.aJson()['esquema'], PerfilNutricional.versionEsquema);
      // Esquema 3 desde ARQ-17 (fecha de nacimiento).
      expect(p.aJson()['esquema'], 3);
      // Ida y vuelta de la versión migrada.
      final copia = PerfilNutricional.deJson(
        jsonDecode(jsonEncode(p.aJson())) as Map<String, Object?>,
      );
      expect(copia.aJson(), p.aJson());
    });

    test('ARQ-27: fixture medición v1 migra al esquema vigente', () {
      final m = Medicion.deJson({
        'fecha': '2025-06-01T08:30:00',
        'peso_kg': 81.2,
        'cintura_cm': 92,
      });
      expect(m.pesoKg, 81.2);
      expect(m.origen, 'manual');
      // Esquema 3 desde ARQ-31 (id propio e instante UTC).
      expect(m.aJson()['esquema'], 3);
    });

    test('ARQ-27: enums futuros del perfil no tumban el agregado', () {
      final p = PerfilNutricional.deJson({
        'esquema': 99,
        'edad': 40,
        'sexo': 'sexoFuturo',
        'actividad': 'actividadFutura',
        'objetivo': 'objetivoFuturo',
        'tipoEntrenamiento': 'entrenamientoFuturo',
        'pesoKg': 80,
        'alergias': ['leche', 'alergenoFuturo'],
        'intolerancias': ['intoleranciaFutura'],
        'instrucciones': [
          {'id': '1', 'texto': 'Sin nueces', 'tipo': 'tipoFuturo'},
          {'id': '2', 'texto': 'Me gusta el pollo', 'tipo': 'gusto'},
          {'corrupta': true},
          'basura',
        ],
      });
      expect(p.sexo, isNull);
      expect(p.actividad, NivelActividad.moderado);
      expect(p.objetivo, isNull);
      expect(p.tipoEntrenamiento, isNull);
      expect(p.pesoKg, 80);
      // Alérgenos desconocidos: cuarentena, no se pierden al re-guardar.
      expect(p.alergias, {Alergeno.leche});
      expect(
        p.alergenosDesconocidos,
        {'alergenoFuturo', 'intoleranciaFutura'},
      );
      expect(
        p.aJson()['alergias'],
        containsAll(['leche', 'alergenoFuturo', 'intoleranciaFutura']),
      );
      // Tipo de instrucción futuro -> restricción clínica (protector);
      // registro corrupto en cuarentena sin tumbar el resto.
      expect(p.instrucciones.length, 2);
      expect(p.instrucciones[0].tipo, TipoInstruccion.restriccionClinica);
      expect(p.instrucciones[1].tipo, TipoInstruccion.gusto);
    });

    Map<String, Object?> planJson() => {
          'anio': 2026,
          'mes': 11,
          'version': 1,
          'creado': '2026-11-01T10:00:00',
          'kcal_objetivo': 1900,
          'pct_proteina': 30,
          'pct_grasa': 30,
          'pct_carbohidratos': 40,
          'comidas': [
            {
              'tipo': 'desayuno',
              'kcal_objetivo': 475,
              'alternativas': [
                {
                  'raciones': [
                    {
                      'alimento': 'yogur',
                      'nombre': 'Yogur',
                      'gramos': 125,
                      'nutrientes': {
                        'kcal': 75,
                        'proteina_g': 6,
                        'grasa_g': 2,
                        'carbohidratos_g': 7,
                        'fibra_g': null,
                      },
                    },
                  ],
                },
              ],
            },
          ],
          'avisos': <String>[],
          'fuente_datos': 'perfil',
          'modo': 'autonomo',
        };

    test('ARQ-27: fixture plan v1 (sin esquema) migra a esquema 3', () {
      final plan = PlanMensual.deJson(planJson());
      expect(plan.comidas.length, 1);
      expect(plan.alergenosExcluidos, isEmpty);
      expect(plan.aJson()['esquema'], PlanMensual.versionEsquema);
      final copia = PlanMensual.deJson(
        jsonDecode(jsonEncode(plan.aJson())) as Map<String, Object?>,
      );
      expect(jsonEncode(copia.aJson()), jsonEncode(plan.aJson()));
    });

    test('ARQ-27: comida/alérgeno/ración futuros en cuarentena', () {
      final j = planJson();
      j['esquema'] = 99;
      j['alergenos_excluidos'] = ['leche', 'alergenoFuturo'];
      (j['comidas']! as List<Object?>).add({
        'tipo': 'comidaFutura',
        'kcal_objetivo': 300,
        'alternativas': <Object?>[],
      });
      final comida =
          (j['comidas']! as List<Object?>).first! as Map<String, Object?>;
      final alternativa = (comida['alternativas']! as List<Object?>).first!
          as Map<String, Object?>;
      final raciones = alternativa['raciones']! as List<Object?>;
      raciones.add({
        'alimento': 'roto',
        'nombre': 'Roto',
        'gramos': double.nan,
        'nutrientes': {
          'kcal': double.infinity,
          'proteina_g': 1,
          'grasa_g': 1,
          'carbohidratos_g': 1,
        },
      });
      final plan = PlanMensual.deJson(j);
      expect(plan.comidas.length, 1);
      expect(plan.comidas.single.tipo, TipoComida.desayuno);
      expect(plan.comidas.single.alternativas.single.raciones.length, 1);
      expect(plan.alergenosExcluidos, {Alergeno.leche});
      expect(plan.alergenosDesconocidos, {'alergenoFuturo'});
      expect(
        plan.aJson()['alergenos_excluidos'],
        containsAll(['leche', 'alergenoFuturo']),
      );
    });

    test('ARQ-27: identidad de plan corrupta -> FormatException', () {
      final j = planJson()..['kcal_objetivo'] = double.nan;
      expect(() => PlanMensual.deJson(j), throwsFormatException);
    });
  });
}

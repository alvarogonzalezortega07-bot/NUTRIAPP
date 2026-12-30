/// Guardas de regresión Fase 6 bloque A: ARQ-11/12/13/15/16/17/18/
/// 20/21/22/23/24/25/26/31/34/36/37. Cada test nombra su hallazgo;
/// valores esperados calculados a mano.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/alimentos/buscador.dart';
import 'package:nutriapp/domain/alimentos/valoracion.dart' hide Nivel;
import 'package:nutriapp/domain/clinico/analitos.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/compra/lista_compra.dart';
import 'package:nutriapp/domain/dieta/contexto_dieta.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/dieta/validacion_plan.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/micronutrientes/cobertura.dart';
import 'package:nutriapp/domain/motor/calculadora.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/domain/suplementacion/suplementos.dart';
import 'package:nutriapp/domain/texto.dart';

void main() {
  late BaseAlimentos base;
  late GeneradorDietas gen;

  setUpAll(() {
    base = BaseAlimentos.deJson(
      jsonDecode(
        File('assets/alimentos/alimentos_usda.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );
    gen = GeneradorDietas(base);
  });

  PlanMensual planBase({
    int mes = 11,
    int pctP = 30,
    int pctG = 30,
    int pctH = 40,
    List<ComidaPlan>? comidas,
  }) =>
      PlanMensual(
        anio: 2026,
        mes: mes,
        version: 1,
        creado: DateTime(2026, 11, 1),
        kcalObjetivo: 2000,
        pctProteina: pctP,
        pctGrasa: pctG,
        pctCarbohidratos: pctH,
        comidas: comidas ??
            [
              ComidaPlan(
                tipo: TipoComida.almuerzo,
                kcalObjetivo: 700,
                alternativas: [
                  Alternativa(raciones: [
                    Racion(
                      alimentoId: 'pollo_pechuga',
                      nombre: 'Pollo',
                      gramos: 150,
                      nutrientes: base.porId('pollo_pechuga')!.paraGramos(150),
                    ),
                  ]),
                ],
              ),
            ],
        avisos: const [],
        fuenteDatos: 'prueba',
        modo: 'autonomo',
      );

  group('ARQ-11 validación de plan completa', () {
    test('mes fuera de 1-12, % negativo y tipos repetidos bloquean', () {
      expect(
          validarPlanAntesDeGuardar(planBase(mes: 13), base).esValido, isFalse);
      expect(
        validarPlanAntesDeGuardar(planBase(pctP: -10, pctG: 60, pctH: 50), base)
            .errores
            .join(),
        contains('negativo'),
      );
      final repetida = planBase(comidas: [
        ...planBase().comidas,
        ...planBase().comidas,
      ]);
      expect(
        validarPlanAntesDeGuardar(repetida, base).errores.join(),
        contains('repetida'),
      );
    });

    test('alternativa vacía y ración > 1000 g bloquean', () {
      final vacia = planBase(comidas: [
        const ComidaPlan(
          tipo: TipoComida.cena,
          kcalObjetivo: 500,
          alternativas: [Alternativa(raciones: [])],
        ),
      ]);
      expect(validarPlanAntesDeGuardar(vacia, base).errores.join(),
          contains('vacía'));
      final enorme = planBase(comidas: [
        ComidaPlan(
          tipo: TipoComida.cena,
          kcalObjetivo: 500,
          alternativas: [
            Alternativa(raciones: [
              Racion(
                alimentoId: 'pollo_pechuga',
                nombre: 'Pollo',
                gramos: 1500,
                nutrientes: base.porId('pollo_pechuga')!.paraGramos(1500),
              ),
            ]),
          ],
        ),
      ]);
      expect(validarPlanAntesDeGuardar(enorme, base).errores.join(),
          contains('1.000'));
    });
  });

  group('ARQ-12 numeroComidas', () {
    test('generar con 6 comidas devuelve error, no 5 en silencio', () {
      final r = gen.generar(
        const ParametrosDieta(
          kcalDia: 1900,
          reparto: RepartoMacros(
            pctProteina: 30,
            pctGrasa: 30,
            pctCarbohidratos: 40,
          ),
          numeroComidas: 6,
        ),
        anio: 2026,
        mes: 11,
        version: 1,
        ahora: DateTime(2026, 11, 26),
      );
      expect(r.esValido, isFalse);
      expect(r.errores.first.campo, 'comidas');
    });

    test('perfil restaurado con 6 comidas se acota a 5 en deJson', () {
      final p = PerfilNutricional.deJson({
        'numeroComidas': 6,
        'sesionesSemana': 99,
      });
      expect(p.numeroComidas, 5);
      expect(p.sesionesSemana, 14);
    });
  });

  test('ARQ-13 ninguna ración servida bajo su mínimo real', () {
    for (final kcal in [1000, 1400, 1900, 2600, 4000]) {
      final plan = gen
          .generar(
            ParametrosDieta(
              kcalDia: kcal,
              reparto: const RepartoMacros(
                pctProteina: 35,
                pctGrasa: 30,
                pctCarbohidratos: 35,
              ),
              numeroComidas: 5,
            ),
            anio: 2026,
            mes: 11,
            version: 1,
            ahora: DateTime(2026, 11, 26),
          )
          .valor!;
      for (final c in plan.comidas) {
        for (final alt in c.alternativas) {
          for (final r in alt.raciones) {
            final a = base.porId(r.alimentoId)!;
            if (a.racionMinG != null) {
              expect(
                r.gramos,
                greaterThanOrEqualTo(a.racionMinG! - 0.01),
                reason: '$kcal kcal ${a.id} ${r.gramos}g < ${a.racionMinG}',
              );
            }
            if (a.racionMaxG != null) {
              expect(r.gramos, lessThanOrEqualTo(a.racionMaxG! + 0.01),
                  reason: '$kcal kcal ${a.id}');
            }
          }
        }
      }
    }
  });

  test('ARQ-15 exclusiones fuertes avisan de variedad reducida', () {
    // Excluir casi todo salvo unos pocos alimentos por rol.
    final conservar = {
      'pollo_pechuga',
      'arroz_blanco_cocido',
      'brocoli',
      'aceite_oliva',
      'yogur_griego_0',
      'avena',
      'manzana',
      'almendras',
      'huevo',
      'pan_integral',
      'leche_semidesnatada',
      'platano',
    };
    final plan = gen
        .generar(
          ParametrosDieta(
            kcalDia: 1900,
            reparto: const RepartoMacros(
              pctProteina: 30,
              pctGrasa: 30,
              pctCarbohidratos: 40,
            ),
            numeroComidas: 4,
            alimentosExcluidos: {
              for (final a in base.alimentos)
                if (!conservar.contains(a.id)) a.id,
            },
          ),
          anio: 2026,
          mes: 11,
          version: 1,
          ahora: DateTime(2026, 11, 26),
        )
        .valor!;
    expect(
      plan.avisos.join('\n'),
      contains('variedad reducida'),
      reason: plan.avisos.join('\n'),
    );
  });

  group('ARQ-16 actividad reconciliada', () {
    const calc = CalculadoraNutricional();
    test('sedentario + 7 sesiones usa factor medio y avisa', () {
      final (factor, aviso) =
          calc.factorActividadReconciliado(NivelActividad.sedentario, 7);
      // (1,2 + 1,725) / 2 = 1,4625
      expect(factor, closeTo(1.4625, 0.0001));
      expect(aviso, contains('reconciliada'));
    });
    test('muy intenso + 0 sesiones también reconcilia', () {
      final (factor, aviso) =
          calc.factorActividadReconciliado(NivelActividad.muyIntenso, 0);
      expect(factor, closeTo((1.9 + 1.2) / 2, 0.0001));
      expect(aviso, isNotNull);
    });
    test('coherente no cambia ni avisa', () {
      final (factor, aviso) =
          calc.factorActividadReconciliado(NivelActividad.moderado, 4);
      expect(factor, 1.55);
      expect(aviso, isNull);
    });
    test('turnos y ayuno se declaran en la personalización', () {
      final par = gen
          .parametrosDesdePerfil(
            const PerfilNutricional(
              edad: 40,
              sexo: Sexo.hombre,
              alturaCm: 180,
              pesoKg: 80,
              actividad: NivelActividad.sedentario,
              sesionesSemana: 7,
              turnosRotatorios: true,
              interesAyuno: true,
            ),
          )
          .valor!;
      final texto = par.personalizacion.join('\n');
      expect(texto, contains('reconciliada'));
      expect(texto, contains('Turnos rotatorios'));
      expect(texto, contains('Ayuno intermitente'));
    });
  });

  group('ARQ-17 edad derivada de la fecha de nacimiento', () {
    test('cumpleaños: edad cambia el día exacto', () {
      final p = PerfilNutricional(fechaNacimiento: DateTime(1990, 6, 15));
      expect(p.edadEn(DateTime(2026, 6, 14)), 35);
      expect(p.edadEn(DateTime(2026, 6, 15)), 36);
    });
    test('esquema 3 ida y vuelta; legado sin fecha conserva edad', () {
      final p = PerfilNutricional(
        edad: 36,
        fechaNacimiento: DateTime(1990, 6, 15),
      );
      final j = p.aJson();
      expect(j['esquema'], 3);
      expect(j['fecha_nacimiento'], '1990-06-15');
      expect(
          PerfilNutricional.deJson(j).fechaNacimiento, DateTime(1990, 6, 15));
      final legado = PerfilNutricional.deJson({'edad': 41});
      expect(legado.edad, 41);
      expect(legado.fechaNacimiento, isNull);
      expect(legado.edadEn(DateTime(2030, 1, 1)), 41);
    });
    test('datosCorporales usa la edad derivada', () {
      final p = PerfilNutricional(
        fechaNacimiento: DateTime(2000, 1, 1),
        sexo: Sexo.mujer,
        alturaCm: 165,
        pesoKg: 60,
      );
      expect(p.datosCorporalesEn(DateTime(2026, 6, 1))!.edad, 26);
    });
  });

  group('ARQ-18 masa libre de grasa plausible', () {
    const calc = CalculadoraNutricional();
    test('MLG del 99 % del peso se rechaza', () {
      final r = calc.calcularTmb(
        const DatosCorporales(
          pesoKg: 80,
          alturaCm: 180,
          edad: 35,
          sexo: Sexo.hombre,
          masaLibreGrasaKg: 79.2,
        ),
      );
      expect(r.esValido, isFalse);
      expect(r.errores.first.campo, 'masaLibreGrasa');
    });
    test('Cunningham que difiere >15 % de Mifflin avisa con cifras', () {
      // MLG 70 kg en 80 kg (12,5 % grasa): Cunningham 500+22*70=2040;
      // Mifflin 10*80+6,25*180-5*35+5=1760; dif 15,9 %.
      final r = calc
          .calcularTmb(
            const DatosCorporales(
              pesoKg: 80,
              alturaCm: 180,
              edad: 35,
              sexo: Sexo.hombre,
              masaLibreGrasaKg: 70,
            ),
          )
          .valor!;
      expect(r.kcal, 2040);
      expect(r.supuestos.join(' '), contains('difieren más del 15 %'));
    });
  });

  DocumentoClinico doc(
    List<Hallazgo> h, {
    String id = 'd1',
    DateTime? fecha,
    bool excluido = false,
    EstadoAnalisis estado = EstadoAnalisis.analizado,
  }) =>
      DocumentoClinico(
        id: id,
        nombre: 'Doc $id',
        subido: fecha ?? DateTime(2026, 11, 20),
        fecha: fecha,
        paginas: 1,
        paginasAnalizadas: 1,
        estado: estado,
        hallazgos: h,
        excluidoPorUsuario: excluido,
      );

  group('ARQ-20 documento excluido, revocación y vigencia', () {
    test('documento en error excluido no bloquea la dieta', () {
      final ctx = construirContextoDieta(
        perfil: const PerfilNutricional(edad: 40),
        documentos: [
          doc(const [],
              id: 'roto', estado: EstadoAnalisis.error, excluido: true),
        ],
      );
      expect(ctx.informesPendientes, isEmpty);
      expect(ctx.listoParaGenerar, isTrue);
    });
    test('negación posterior revoca alergia y diagnóstico', () {
      final pc = evaluarClinica([
        doc([
          const Hallazgo(
            tipo: TipoHallazgo.alergia,
            texto: 'Alergia a frutos de cáscara',
            pagina: 1,
            alergeno: Alergeno.frutosDeCascara,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Celiaquía',
            pagina: 1,
          ),
        ], id: 'viejo', fecha: DateTime(2024, 1, 1)),
        doc([
          const Hallazgo(
            tipo: TipoHallazgo.alergia,
            texto: 'Sin alergia a frutos de cáscara',
            pagina: 1,
            alergeno: Alergeno.frutosDeCascara,
            negado: true,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Se descarta celiaquía',
            pagina: 1,
            negado: true,
          ),
        ], id: 'nuevo', fecha: DateTime(2026, 11, 1)),
      ]);
      expect(pc.alergenos, isNot(contains(Alergeno.frutosDeCascara)));
      expect(pc.alergenos, isNot(contains(Alergeno.gluten)));
      expect(pc.diagnosticos, isEmpty);
    });
    test('diagnóstico de hace >5 años se declara sin retirar', () {
      final pc = evaluarClinica(
        [
          doc([
            const Hallazgo(
              tipo: TipoHallazgo.diagnostico,
              texto: 'Hipertensión arterial',
              pagina: 1,
            ),
          ], fecha: DateTime(2019, 1, 1)),
        ],
        ahora: DateTime(2026, 11, 26),
      );
      expect(pc.ajustes.keys, contains(AjusteDietetico.limitarSodio));
      expect(pc.recomendaciones.join(' '), contains('sin reconfirmar'));
    });
  });

  group('ARQ-21 umbrales clínicos sin sesgos', () {
    Analito a(String clave) => analitos.firstWhere((x) => x.clave == clave);
    test('HDL 45: bajo en mujer, normal en hombre, rango sin sexo', () {
      expect(
        evaluarValor(a('hdl'), 45, null, null, sexo: Sexo.mujer).$1,
        Nivel.atencion,
      );
      expect(
        evaluarValor(a('hdl'), 45, null, null, sexo: Sexo.hombre).$1,
        Nivel.normal,
      );
      expect(
          evaluarValor(a('hdl'), 45, null, null).$2, contains('si eres mujer'));
    });
    test('glucosa y HbA1c bajas ya no son «normal»', () {
      expect(evaluarValor(a('glucosa'), 60, null, null).$1, Nivel.atencion);
      expect(evaluarValor(a('glucosa'), 50, null, null).$1, Nivel.alerta);
      expect(evaluarValor(a('hba1c'), 3.5, null, null).$1, Nivel.atencion);
    });
    test('LDL bajo se describe por debajo, sin ajuste de saturada', () {
      final (nivel, mensaje, _, ajustes) = evaluarValor(a('ldl'), 40, 70, 130);
      expect(nivel, Nivel.atencion);
      expect(mensaje, contains('por debajo'));
      expect(ajustes, isEmpty);
    });
    test('eGFR sin normalizar no se acepta como equivalente', () {
      final egfr = a('filtrado_glomerular');
      expect(convertir(egfr, 55, 'ml/min'), isNull);
      expect(convertir(egfr, 55, 'ml/min/1.73m2'), 55);
      expect(convertir(egfr, 55, 'mL/min/1,73 m²'), 55);
    });
  });

  group('ARQ-22 cobertura sin referencia masculina por defecto', () {
    test('sin sexo: hierro y vitamina C son rango prudente', () {
      final refs = {
        for (final r in referenciasEfsa()) r.clave: r,
      };
      expect(refs['hierro_mg']!.esRango, isTrue);
      expect(refs['hierro_mg']!.valor, 16);
      expect(refs['vitamina_c_mg']!.esRango, isTrue);
      final mujer = {
        for (final r in referenciasEfsa(sexo: Sexo.mujer, edad: 30)) r.clave: r,
      };
      expect(mujer['hierro_mg']!.valor, 16);
      expect(mujer['hierro_mg']!.esRango, isFalse);
    });
    test('porcentaje es cota inferior si faltan datos', () {
      const c = Cobertura(
        Referencia('vitamina_d_ug', 'Vitamina D', 'µg', 15, TipoReferencia.ai),
        7.5,
        false,
        [],
      );
      expect(c.porcentajeTexto, contains('≥ 50 %'));
    });
    test('fuentes sugeridas excluyen alimentos excluidos', () {
      final plan = planBase();
      final conExclusion = coberturaPlan(
        plan,
        base,
        sexo: Sexo.hombre,
        edad: 40,
        alimentosExcluidos: {
          for (final a in base.alimentos) a.id,
        },
      );
      for (final c in conExclusion) {
        expect(c.fuentes, isEmpty, reason: c.referencia.clave);
      }
    });
  });

  group('ARQ-23 suplementación con datos reales', () {
    PlanMensual planConPescado(int diasPescado) => PlanMensual(
          anio: 2026,
          mes: 11,
          version: 1,
          creado: DateTime(2026, 11, 1),
          kcalObjetivo: 2000,
          pctProteina: 30,
          pctGrasa: 30,
          pctCarbohidratos: 40,
          comidas: [
            ComidaPlan(
              tipo: TipoComida.almuerzo,
              kcalObjetivo: 700,
              alternativas: [
                for (var k = 0; k < 4; k++)
                  Alternativa(raciones: [
                    Racion(
                      alimentoId: k < diasPescado ? 'salmon' : 'pollo_pechuga',
                      nombre: k < diasPescado ? 'Salmón' : 'Pollo',
                      gramos: 150,
                      nutrientes: base
                          .porId(k < diasPescado ? 'salmon' : 'pollo_pechuga')!
                          .paraGramos(150),
                    ),
                  ]),
              ],
            ),
          ],
          avisos: const [],
          fuenteDatos: 'prueba',
          modo: 'autonomo',
        );

    List<Evaluacion> evaluar(PlanMensual plan, PerfilNutricional perfil,
            {PerfilClinico? clinico, DateTime? ahora}) =>
        evaluarSuplementos(
          perfil,
          plan,
          coberturaPlan(plan, base, sexo: perfil.sexo, edad: 40),
          base,
          clinico: clinico,
          ahora: ahora ?? DateTime(2026, 11, 26),
        );

    test('pescado 1 de 4 días ya no es «incluye pescado» suficiente', () {
      final ev = evaluar(
        planConPescado(1),
        const PerfilNutricional(sexo: Sexo.hombre),
      );
      final omega = ev.firstWhere((e) => e.ficha.id == 'omega3');
      expect(omega.estado, EstadoSuplemento.valorar);
      expect(omega.motivo, contains('1 de cada 4 días'));
    });
    test('proteína real bajo objetivo se valora con cifras', () {
      // 150 g pollo ≈ 46 g proteína frente a objetivo 150 g.
      final ev = evaluar(
        planConPescado(0),
        const PerfilNutricional(sexo: Sexo.hombre),
      );
      final prot = ev.firstWhere((e) => e.ficha.id == 'proteina');
      expect(prot.estado, EstadoSuplemento.valorar);
      expect(prot.motivo, contains('objetivo de 150 g'));
    });
    test('creatina mira el tipo de entrenamiento', () {
      final resistencia = evaluar(
        planConPescado(4),
        const PerfilNutricional(
          sexo: Sexo.hombre,
          objetivo: Objetivo.ganarMusculo,
          tipoEntrenamiento: TipoEntrenamiento.resistencia,
          sesionesSemana: 5,
        ),
      ).firstWhere((e) => e.ficha.id == 'creatina');
      expect(resistencia.estado, EstadoSuplemento.noIndicado);
      final fuerza = evaluar(
        planConPescado(4),
        const PerfilNutricional(
          sexo: Sexo.hombre,
          tipoEntrenamiento: TipoEntrenamiento.fuerza,
          sesionesSemana: 4,
        ),
      ).firstWhere((e) => e.ficha.id == 'creatina');
      expect(fuerza.estado, EstadoSuplemento.valorar);
    });
    test('analítica antigua y medicación se cruzan en el motivo', () {
      final pc = evaluarClinica([
        doc([
          const Hallazgo(
            tipo: TipoHallazgo.resultado,
            texto: 'Vitamina D',
            analito: 'Vitamina D',
            valor: 10,
            unidad: 'ng/mL',
            pagina: 1,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.medicacion,
            texto: 'Anticoagulante oral',
            pagina: 1,
          ),
        ], fecha: DateTime(2024, 1, 1)),
      ]);
      final ev = evaluar(
        planConPescado(0),
        const PerfilNutricional(sexo: Sexo.hombre),
        clinico: pc,
      );
      final vitD = ev.firstWhere((e) => e.ficha.id == 'vitamina_d');
      expect(vitD.motivo, contains('no decide; repítela'));
      final omega = ev.firstWhere((e) => e.ficha.id == 'omega3');
      expect(omega.motivo, contains('medicación registrada'));
    });
  });

  group('ARQ-24/25 compra coherente y convertida', () {
    test('opción por fecha absoluta coincide vista/compra', () {
      // 2026-11-26: días desde época % 4.
      final esperado = DateTime.utc(2026, 11, 26).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay %
          4;
      expect(PlanMensual.opcionEnFecha(DateTime(2026, 11, 26), 4), esperado);
      expect(opcionDelDia(26, 4, anio: 2026, mes: 11), esperado);
      expect(PlanMensual.opcionEnFecha(DateTime(2026, 11, 26), 0), 0);
    });
    test('estado por nombre y factor cocido→crudo', () {
      final alubia = base.porId('alubia_blanca')!;
      expect(EstadoPeso.deNombre(alubia.nombre), EstadoPeso.cocinado);
      expect(factorCompraDe(alubia), 0.4);
      final atun = base.porId('atun_natural')!;
      expect(EstadoPeso.deNombre(atun.nombre), EstadoPeso.escurrido);
      expect(factorCompraDe(atun), 1.54);
    });
    test('cantidad de compra convierte cocido a crudo', () {
      final plan = planBase(comidas: [
        ComidaPlan(
          tipo: TipoComida.almuerzo,
          kcalObjetivo: 700,
          alternativas: [
            Alternativa(raciones: [
              Racion(
                alimentoId: 'arroz_blanco_cocido',
                nombre: 'Arroz blanco cocido',
                gramos: 250,
                nutrientes: base.porId('arroz_blanco_cocido')!.paraGramos(250),
              ),
            ]),
          ],
        ),
      ]);
      final articulo = CalculadoraCompra(base).calcular(plan, 1, 1).single;
      // 250 g cocido × 0,4 = 100 g crudo a comprar.
      expect(articulo.gramosCompra, 100);
      expect(articulo.cantidadCompra, '100 g');
      expect(articulo.pesoCocinado, isTrue);
      expect(articulo.firmaCantidad, 100);
    });
  });

  test('ARQ-26 cruce de alérgenos por fdcId; desconocido es null', () {
    final completo = BaseCompleta(
      fuente: 'prueba',
      nutrientes: const [],
      alimentos: [
        AlimentoCompleto(
          fdcId: base.porId('salmon')!.fdcId,
          descripcion: 'Salmon',
          categoria: 'Pescado',
          valores: const [],
        ),
        const AlimentoCompleto(
          fdcId: 999999,
          descripcion: 'Inventado',
          categoria: 'Otro',
          valores: [],
        ),
      ],
    );
    expect(
      alergenosDeCompleto(completo.alimentos[0], base),
      contains(Alergeno.pescado),
    );
    expect(alergenosDeCompleto(completo.alimentos[1], base), isNull);
  });

  group('ARQ-31 medición identidad e instante UTC', () {
    test('aJson emite id y fecha UTC; deJson vuelve a local', () {
      final m = Medicion(
        idPropio: 'm_1',
        fecha: DateTime.utc(2026, 11, 26, 23, 30),
        pesoKg: 80,
      );
      final j = m.aJson();
      expect(j['esquema'], 3);
      expect(j['id'], 'm_1');
      expect(j['fecha'], contains('Z'));
      final leida = Medicion.deJson(j);
      expect(leida.id, 'm_1');
      expect(leida.fecha.toUtc(), DateTime.utc(2026, 11, 26, 23, 30));
    });
    test('legado sin id ni zona se lee como antes', () {
      final m = Medicion.deJson({
        'fecha': '2026-11-26T08:00:00.000',
        'peso_kg': 80,
      });
      expect(m.pesoKg, 80);
      expect(m.fecha.hour, 8);
    });
  });

  test('ARQ-34 normalizadores comparten implementación', () {
    expect(normalizar('Jamón Ibérico'), 'jamon iberico');
    expect(normalizarTexto('Jamón, ibérico!'), 'jamon iberico');
    expect(sinAcentosMinusculas('Ñandú'), 'nandu');
  });

  group('ARQ-36 detalles de dominio', () {
    test('verdura escala con las kcal de la comida', () {
      double verdura(int kcal) {
        final plan = gen
            .generar(
              ParametrosDieta(
                kcalDia: kcal,
                reparto: const RepartoMacros(
                  pctProteina: 30,
                  pctGrasa: 30,
                  pctCarbohidratos: 40,
                ),
                numeroComidas: 3,
              ),
              anio: 2026,
              mes: 11,
              version: 1,
              ahora: DateTime(2026, 11, 26),
            )
            .valor!;
        final almuerzo =
            plan.comidas.firstWhere((c) => c.tipo == TipoComida.almuerzo);
        return almuerzo.alternativas.first.raciones
            .where((r) =>
                base.porId(r.alimentoId)!.roles.contains(RolCulinario.verdura))
            .map((r) => r.gramos)
            .fold(0.0, (a, b) => a + b);
      }

      expect(verdura(1200), lessThan(150));
      expect(verdura(4000), greaterThan(150));
    });
    test('saturada alta no se suprime por grasa saludable', () {
      // Grasa 20 g, saturada 6 g (30 %), mono+poli 13 g (65 %), sal baja.
      final v = valorar(
        const DatosValoracion(
          kcal: 300,
          grasaG: 20,
          saturadaG: 6,
          monoinsaturadaG: 9,
          poliinsaturadaG: 4,
          azucaresG: 1,
          sodioMg: 50,
        ),
      );
      expect(
        v.motivos.any((m) => m.texto.contains('grasa saturada')),
        isTrue,
      );
      expect(v.veredicto, isNot(Veredicto.recomendable));
    });
    test('recorte no parte pares surrogados', () {
      const texto = 'abc😀def';
      expect(recortarSinRomper(texto, 4), 'abc');
      expect(recortarSinRomper(texto, 5), 'abc😀');
    });
    test('riesgo cintura/altura NaN nunca es saludable', () {
      expect(riesgoCinturaAltura(double.nan), Riesgo.alto);
    });
  });

  group('ARQ-37 integridad del asset USDA', () {
    test('326 alimentos, ids y fdc únicos, roles y alérgenos revisados', () {
      expect(base.alimentos.length, 326);
      expect(base.alimentos.map((a) => a.id).toSet().length, 326);
      expect(base.alimentos.map((a) => a.fdcId).toSet().length, 326);
      // Sin rol: lista cerrada revisada (condimentos y consulta).
      // Un alimento nuevo sin rol rompe este test a propósito.
      const sinRolPermitidos = {
        'aceite_nuez',
        'aceite_sesamo',
        'ajo',
        'albahaca',
        'alcaparras',
        'anchoa_aceite',
        'bebida_almendra',
        'guindilla',
        'hierbabuena',
        'hojas_parra',
        'hummus',
        'lentejas_rojas',
        'lima',
        'limon',
        'mantequilla',
        'membrillo',
        'oregano',
        'parmesano',
        'pecorino',
        'pepinillo',
        'perejil',
      };
      final sinRol = {
        for (final a in base.alimentos)
          if (a.roles.isEmpty) a.id,
      };
      expect(sinRol, sinRolPermitidos);
      // Cada alérgeno UE tiene alimentos etiquetados salvo mostaza:
      // no hay ningún alimento de mostaza en la base (revisado); si
      // se añade uno, debe venir etiquetado y este test se actualiza.
      for (final alergeno in Alergeno.values) {
        final n =
            base.alimentos.where((a) => a.alergenos.contains(alergeno)).length;
        if (alergeno == Alergeno.mostaza) {
          expect(n, 0, reason: 'mostaza sin alimentos en la base');
        } else {
          expect(n, greaterThan(0), reason: alergeno.name);
        }
      }
      // Huecos de micros acotados: no pueden crecer sin revisión.
      int nulos(String clave) =>
          base.alimentos.where((a) => a.micros[clave] == null).length;
      expect(nulos('vitamina_d_ug'), lessThanOrEqualTo(43));
      expect(nulos('azucares_g'), lessThanOrEqualTo(45));
      expect(nulos('sodio_mg'), lessThanOrEqualTo(1));
      // Raciones coherentes y kcal plausibles.
      for (final a in base.alimentos) {
        if (a.racionMinG != null && a.racionMaxG != null) {
          expect(a.racionMinG!, lessThanOrEqualTo(a.racionMaxG!), reason: a.id);
        }
        expect(a.por100g.kcal.isFinite, isTrue, reason: a.id);
        expect(a.por100g.kcal, greaterThanOrEqualTo(0), reason: a.id);
      }
      // Coherencia kcal ↔ macros (fibra a 2 kcal/g): única excepción
      // revisada, salvado de avena (USDA usa factores Atwater
      // específicos: 246 kcal frente a ~367 estimados).
      for (final a in base.alimentos) {
        final n = a.por100g;
        if (n.kcal < 50 || a.id == 'salvado_avena') continue;
        final estimado = n.proteinaG * 4 +
            n.grasaG * 9 +
            n.carbohidratosG * 4 -
            (n.fibraG ?? 0) * 2;
        expect(
          (estimado - n.kcal).abs() / n.kcal,
          lessThanOrEqualTo(0.25),
          reason: a.id,
        );
      }
      // Duplicidad semántica de leches: ids distintos y conocidos.
      final leches = [
        for (final a in base.alimentos)
          if (a.id.startsWith('leche')) a.id,
      ]..sort();
      expect(leches, [
        'leche_1',
        'leche_cabra',
        'leche_desnatada',
        'leche_entera',
        'leche_semidesnatada',
      ]);
    });
  });
}

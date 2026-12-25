// Guardas de regresión Fase 3 bloque B: ARQ-01, ARQ-05, ARQ-09, ARQ-10.
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/hidratacion/servicio_hidratacion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/compra/lista_compra.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/dieta/sustitucion.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/hidratacion/hidratacion.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

import '../apoyo.dart';

InstruccionPersonal _inst(String texto, TipoInstruccion tipo) =>
    InstruccionPersonal(
      id: texto,
      texto: texto,
      tipo: tipo,
      permanente: true,
    );

ServicioDietas _servicio(
  List<InstruccionPersonal> instrucciones,
  RepositorioPlanesMemoria planes,
) =>
    ServicioDietas(
      perfiles: RepositorioPerfilMemoria(
        perfilCompletoPrueba.copiar(instrucciones: instrucciones),
      ),
      planes: planes,
      cargarBase: () async => basePrueba,
    );

Set<Alergeno> _alergenosEnPlan(PlanMensual plan) => {
      for (final c in plan.comidas)
        for (final alt in c.alternativas)
          for (final r in alt.raciones)
            ...?basePrueba.porId(r.alimentoId)?.alergenos,
    };

Set<String> _idsEnPlan(PlanMensual plan) => {
      for (final c in plan.comidas)
        for (final alt in c.alternativas)
          for (final r in alt.raciones) r.alimentoId,
    };

void main() {
  group('ARQ-01 restricciones clínicas nunca filtradas', () {
    test('ARQ-01 «sin nueces» y «evitar marisco y huevo» excluyen duro',
        () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio([
        _inst('Sin nueces por alergia', TipoInstruccion.restriccionClinica),
        _inst(
          'Evitar el marisco y el huevo',
          TipoInstruccion.restriccionClinica,
        ),
      ], planes);

      final resultado = await servicio.generar(DateTime(2026, 12, 9));

      expect(resultado.esValido, isTrue, reason: '${resultado.errores}');
      final enPlan = _alergenosEnPlan(resultado.valor!);
      expect(enPlan, isNot(contains(Alergeno.frutosDeCascara)));
      expect(enPlan, isNot(contains(Alergeno.crustaceos)));
      expect(enPlan, isNot(contains(Alergeno.moluscos)));
      expect(enPlan, isNot(contains(Alergeno.huevo)));
      // La lista resuelta queda visible en la personalización del plan.
      expect(
        resultado.valor!.personalizacion.join(' '),
        contains('Restricción clínica aplicada como exclusión dura'),
      );
      expect(
        resultado.valor!.personalizacion.join(' '),
        contains('Frutos de cáscara'),
      );
      expect(
        await servicio.restriccionesActivas(),
        containsAll([
          Alergeno.frutosDeCascara,
          Alergeno.crustaceos,
          Alergeno.moluscos,
          Alergeno.huevo,
        ]),
      );
    });

    test('ARQ-01 restricción no resoluble bloquea con aviso, no se ignora',
        () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio([
        _inst(
          'Dieta especial de la clínica',
          TipoInstruccion.restriccionClinica,
        ),
      ], planes);

      final resultado = await servicio.generar(DateTime(2026, 12, 9));

      expect(resultado.esValido, isFalse);
      expect(
        resultado.errores.map((e) => e.mensaje).join(' '),
        contains('restricción clínica'),
      );
      expect(await planes.listar(), isEmpty);
    });

    test('ARQ-01 alimento de la base nombrado queda excluido', () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio([
        _inst(
          'Sin repollo por prescripción',
          TipoInstruccion.restriccionClinica,
        ),
      ], planes);

      final resultado = await servicio.generar(DateTime(2026, 12, 9));

      expect(resultado.esValido, isTrue, reason: '${resultado.errores}');
      expect(_idsEnPlan(resultado.valor!), isNot(contains('repollo')));
      expect(resultado.valor!.personalizacion.join(' '), contains('Repollo'));
    });
  });

  group('ARQ-10 negación por cláusulas', () {
    test('ARQ-10 «No quiero pescado, me gusta el pollo» solo excluye pescado',
        () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio([
        _inst('No quiero pescado, me gusta el pollo', TipoInstruccion.gusto),
      ], planes);

      final resultado = await servicio.generar(DateTime(2026, 12, 9));

      expect(resultado.esValido, isTrue, reason: '${resultado.errores}');
      expect(_alergenosEnPlan(resultado.valor!),
          isNot(contains(Alergeno.pescado)));
      final personalizacion = resultado.valor!.personalizacion;
      expect(
        personalizacion.any(
          (l) => l.startsWith('Exclusiones') && l.contains('Pescado'),
        ),
        isTrue,
        reason: '$personalizacion',
      );
      // El pollo queda preferido, no excluido: lista resuelta visible.
      expect(
        personalizacion.any(
          (l) => l.startsWith('Preferencias') && l.contains('pollo'),
        ),
        isTrue,
        reason: '$personalizacion',
      );
      expect(
        personalizacion.any(
          (l) => l.startsWith('Exclusiones') && l.contains('pollo'),
        ),
        isFalse,
        reason: '$personalizacion',
      );
    });

    test('ARQ-10 «pollo sin piel» no excluye el pollo', () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio([
        _inst('Pollo sin piel', TipoInstruccion.gusto),
      ], planes);

      final resultado = await servicio.generar(DateTime(2026, 12, 9));

      expect(resultado.esValido, isTrue, reason: '${resultado.errores}');
      final personalizacion = resultado.valor!.personalizacion;
      expect(
        personalizacion.any(
          (l) => l.startsWith('Exclusiones') && l.contains('pollo'),
        ),
        isFalse,
        reason: '$personalizacion',
      );
      expect(
        personalizacion.any(
          (l) => l.startsWith('Preferencias') && l.contains('pollo'),
        ),
        isTrue,
        reason: '$personalizacion',
      );
    });
  });

  group('ARQ-05 sustitución validada y recalculada', () {
    test(
        'ARQ-05 recalcula nutrientes, exige última versión, valida índices '
        'y respeta excluidos', () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio([
        _inst('leche', TipoInstruccion.exclusionVoluntaria),
      ], planes);
      final generado = await servicio.generar(DateTime(2026, 12, 9));
      expect(generado.esValido, isTrue, reason: '${generado.errores}');
      final plan = generado.valor!;

      // Primera ración con propuestas de sustitución.
      var comida = -1, alternativa = -1, indice = -1;
      PropuestaSustitucion? propuesta;
      for (var c = 0; c < plan.comidas.length && propuesta == null; c++) {
        for (var a = 0;
            a < plan.comidas[c].alternativas.length && propuesta == null;
            a++) {
          for (var r = 0;
              r < plan.comidas[c].alternativas[a].raciones.length;
              r++) {
            final ps = await servicio.sustitutos(plan, c, a, r);
            if (ps.isNotEmpty) {
              comida = c;
              alternativa = a;
              indice = r;
              propuesta = ps.first;
              break;
            }
          }
        }
      }
      expect(propuesta, isNotNull);
      final p = propuesta!;

      // Nutrientes manipulados en la propuesta: deben recalcularse.
      final manipulada = PropuestaSustitucion(
        alimento: p.alimento,
        gramos: p.gramos,
        nutrientes: const Nutrientes(
          kcal: 9999,
          proteinaG: 999,
          grasaG: 999,
          carbohidratosG: 999,
        ),
        diferenciaKcal: 0,
        diferenciaProteinaG: 0,
        puntuacion: 0,
      );
      final sustituido = await servicio.sustituir(
        plan,
        comida,
        alternativa,
        indice,
        manipulada,
        DateTime(2026, 12, 10),
      );
      expect(sustituido.esValido, isTrue, reason: '${sustituido.errores}');
      final nuevo = sustituido.valor!;
      expect(nuevo.version, plan.version + 1);
      final racion =
          nuevo.comidas[comida].alternativas[alternativa].raciones[indice];
      final esperado = basePrueba.porId(p.alimento.id)!.paraGramos(p.gramos);
      expect(racion.alimentoId, p.alimento.id);
      expect(racion.nutrientes.kcal, closeTo(esperado.kcal, 0.001));
      expect(racion.nutrientes.proteinaG, closeTo(esperado.proteinaG, 0.001));

      // Versión base vieja: error, sin revertir el cambio intermedio.
      final obsoleto = await servicio.sustituir(
        plan,
        comida,
        alternativa,
        indice,
        p,
        DateTime(2026, 12, 10),
      );
      expect(obsoleto.esValido, isFalse);
      expect(obsoleto.errores.map((e) => e.mensaje).join(' '),
          contains('versión más reciente'));
      expect((await planes.listar()).length, 2);

      // Índices fuera de rango: error controlado, nunca RangeError.
      final fuera = await servicio.sustituir(
        nuevo,
        99,
        0,
        0,
        p,
        DateTime(2026, 12, 10),
      );
      expect(fuera.esValido, isFalse);
      expect(await servicio.sustitutos(nuevo, -1, 0, 0), isEmpty);
      expect(await servicio.sustitutos(nuevo, 0, 99, 0), isEmpty);

      // Alimento excluido por instrucción: rechazado aunque se proponga.
      final leche = basePrueba.porId('leche_entera')!;
      final conLeche = await servicio.sustituir(
        nuevo,
        comida,
        alternativa,
        indice,
        PropuestaSustitucion(
          alimento: leche,
          gramos: 100,
          nutrientes: leche.paraGramos(100),
          diferenciaKcal: 0,
          diferenciaProteinaG: 0,
          puntuacion: 0,
        ),
        DateTime(2026, 12, 10),
      );
      expect(conLeche.esValido, isFalse);
      expect((await planes.listar()).length, 2);
    });
  });

  group('ARQ-09 operaciones serializadas por agregado', () {
    test('ARQ-09 dos generaciones concurrentes no comparten versión', () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = _servicio(const [], planes);

      final resultados = await Future.wait([
        servicio.generar(DateTime(2026, 12, 9)),
        servicio.generar(DateTime(2026, 12, 9)),
      ]);

      expect(resultados.every((r) => r.esValido), isTrue,
          reason: '${resultados.expand((r) => r.errores)}');
      expect(
        resultados.map((r) => r.valor!.version).toSet(),
        hasLength(2),
      );
      expect((await planes.listar()).length, 2);
    });

    test('ARQ-09 marcas de compra concurrentes no se pierden', () async {
      final marcas = _MarcasLentas();
      final compra = ServicioCompra(
        dietas: servicioDietasPrueba(
          RepositorioPerfilMemoria(perfilCompletoPrueba),
          RepositorioPlanesMemoria(),
        ),
        marcas: marcas,
      );
      final lista = ListaCompra(
        plan: PlanMensual(
          anio: 2026,
          mes: 12,
          version: 1,
          creado: DateTime(2026, 12, 1),
          kcalObjetivo: 2000,
          pctProteina: 30,
          pctGrasa: 30,
          pctCarbohidratos: 40,
          comidas: const [],
          avisos: const [],
          fuenteDatos: 'prueba',
          modo: 'autonomo',
        ),
        periodo: const PeriodoCompra('S1', 'Semana 1', 1, 7),
        articulos: const [],
        adquiridos: const {},
      );

      await Future.wait([
        compra.marcar(lista, 'pollo', true),
        compra.marcar(lista, 'arroz', true),
      ]);

      expect(
        await marcas.cargar('2026_12_S1'),
        containsAll(['pollo', 'arroz']),
      );
    });

    test('ARQ-09 mediciones concurrentes no se pierden', () async {
      final evolucion = ServicioEvolucion(
        mediciones: _MedicionesLentas(),
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
      );

      await Future.wait([
        evolucion.anadir(
          Medicion(fecha: DateTime(2026, 12, 1), pesoKg: 80),
          actualizarPerfil: false,
        ),
        evolucion.anadir(
          Medicion(fecha: DateTime(2026, 12, 2), pesoKg: 79),
          actualizarPerfil: false,
        ),
      ]);

      expect((await evolucion.listar()).length, 2);
    });

    test('ARQ-09 hidratación concurrente suma ambos aportes', () async {
      final hidratacion = ServicioHidratacion(
        repositorio: _HidratacionLenta(),
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        reloj: () => DateTime(2026, 12, 9),
      );

      await Future.wait([hidratacion.sumar(250), hidratacion.sumar(250)]);

      expect((await hidratacion.hoy()).dia.ml, 500);
    });
  });
}

/// Repositorios con latencia: sin serialización, el leer-modificar-guardar
/// concurrente perdería una de las dos escrituras (ARQ-09).
class _MarcasLentas extends RepositorioMarcasCompraMemoria {
  @override
  Future<Set<String>> cargar(String periodo) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.cargar(periodo);
  }

  @override
  Future<void> guardar(String periodo, Set<String> adquiridos) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.guardar(periodo, adquiridos);
  }
}

class _MedicionesLentas extends RepositorioMedicionesMemoria {
  @override
  Future<List<Medicion>> listar() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.listar();
  }

  @override
  Future<void> guardarTodas(List<Medicion> mediciones) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.guardarTodas(mediciones);
  }
}

class _HidratacionLenta extends RepositorioHidratacionMemoria {
  @override
  Future<Map<String, DiaHidratacion>> cargar() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.cargar();
  }

  @override
  Future<void> guardar(Map<String, DiaHidratacion> dias) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.guardar(dias);
  }
}

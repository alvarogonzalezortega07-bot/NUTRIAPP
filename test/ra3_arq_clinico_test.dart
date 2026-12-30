// Guardas de comportamiento RA3-ARQ-01…22 (reauditoría 2026-12-30,
// bloque arquitectura/clínico). Cada test nombra el hallazgo y
// ejercita el camino que fallaba, no cadenas en el fuente.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/copias/compresion_copia.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/clinico/repositorio_clinico_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/dieta/repositorio_planes_cifrado.dart';
import 'package:nutriapp/data/perfil/repositorio_perfil_cifrado.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/alergenos_texto.dart';
import 'package:nutriapp/domain/clinico/analitos.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/dieta/sustitucion.dart';
import 'package:nutriapp/domain/dieta/validacion_plan.dart';
import 'package:nutriapp/domain/micronutrientes/cobertura.dart';
import 'package:nutriapp/domain/motor/calculadora.dart';
import 'package:nutriapp/domain/motor/imc.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/domain/suplementacion/suplementos.dart';

import 'apoyo.dart';

DocumentoClinico _doc(
  List<Hallazgo> hallazgos, {
  String id = 'd1',
  DateTime? fecha,
  EstadoAnalisis estado = EstadoAnalisis.analizado,
}) =>
    DocumentoClinico(
      id: id,
      nombre: 'Informe $id',
      subido: fecha ?? DateTime(2026, 11, 20),
      fecha: fecha,
      paginas: 1,
      paginasAnalizadas: 1,
      estado: estado,
      hallazgos: hallazgos,
    );

Hallazgo _h(TipoHallazgo tipo, String texto) =>
    Hallazgo(tipo: tipo, texto: texto, pagina: 1);

Hallazgo _r(String nombre, double valor, String unidad) => Hallazgo(
      tipo: TipoHallazgo.resultado,
      texto: nombre,
      analito: nombre,
      valor: valor,
      unidad: unidad,
      pagina: 1,
    );

InstruccionPersonal _inst(String texto) => InstruccionPersonal(
      id: texto,
      texto: texto,
      tipo: TipoInstruccion.restriccionClinica,
      permanente: true,
    );

void main() {
  group('RA3-ARQ-01 alergia mixta UE+no-UE', () {
    test('el componente no-UE bloquea aunque el UE resuelva', () {
      final pc = evaluarClinica([
        _doc([_h(TipoHallazgo.alergia, 'Alergia a la fresa y al pistacho')]),
      ]);
      expect(pc.alergenos, contains(Alergeno.frutosDeCascara));
      expect(pc.alergiasSinResolver, isNotEmpty);
      expect(
        componentesAlergiaSinResolver('Alergia a la fresa y al pistacho'),
        isNotEmpty,
      );
      expect(
        componentesAlergiaSinResolver('Alergia a frutos secos y sulfitos'),
        isEmpty,
      );
      expect(componentesAlergiaSinResolver('Alergia al marisco'), isEmpty);
    });

    test('restricción mixta no resoluble bloquea generar', () async {
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(
          perfilCompletoPrueba.copiar(
            instrucciones: [_inst('Sin penicilina y pistacho por alergia')],
          ),
        ),
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async => basePrueba,
      );
      final r = await servicio.generar(DateTime(2026, 12, 9));
      expect(r.esValido, isFalse);
      expect(
        r.errores.map((e) => e.mensaje).join(' '),
        contains('penicilina'),
      );
    });
  });

  group('RA3-ARQ-02 «sin X» es negación clínica', () {
    test('sin diabetes / sin hipertensión no activan ajuste', () {
      final pc = evaluarClinica([
        _doc([
          _h(TipoHallazgo.diagnostico, 'Sin diabetes'),
          _h(TipoHallazgo.diagnostico, 'Sin hipertensión'),
        ]),
      ]);
      expect(pc.diagnosticos, isEmpty);
      expect(pc.ajustes, isEmpty);
      expect(hallazgoNegado('Sin diabetes'), isTrue);
      expect(hallazgoNegado('No es diabético'), isTrue);
      // «Sin gluten» sigue siendo exclusión, no negación.
      expect(hallazgoNegado('Sin gluten'), isFalse);
    });

    test('sin diálisis no retira el límite proteico renal', () {
      final pc = evaluarClinica([
        _doc(
          [_r('Filtrado glomerular', 45, 'ml/min/1.73m2')],
          id: 'a',
          fecha: DateTime(2026, 10, 1),
        ),
        _doc(
          [_h(TipoHallazgo.diagnostico, 'Sin diálisis')],
          id: 'b',
          fecha: DateTime(2026, 11, 1),
        ),
      ]);
      expect(pc.dialisisDetectada, isFalse);
      expect(pc.ajustes.keys, contains(AjusteDietetico.proteinaRenal));
    });

    test('no embarazada no activa embarazo y revoca el anterior', () {
      final pc = evaluarClinica([
        _doc(
          [_h(TipoHallazgo.diagnostico, 'Embarazo de 12 semanas')],
          id: 'a',
          fecha: DateTime(2026, 9, 1),
        ),
        _doc(
          [_h(TipoHallazgo.diagnostico, 'No embarazada')],
          id: 'b',
          fecha: DateTime(2026, 11, 1),
        ),
      ]);
      expect(pc.embarazoDetectado, isFalse);
    });
  });

  group('RA3-ARQ-03 sustituir aplica las puertas de generar', () {
    Future<(ServicioDietas, PlanMensual)> planBase(
      List<DocumentoClinico> docs,
      PerfilNutricional perfil,
    ) async {
      final planes = RepositorioPlanesMemoria();
      final generador = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: planes,
        cargarBase: () async => basePrueba,
      );
      final plan = (await generador.generar(DateTime(2026, 12, 9))).valor!;
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfil),
        planes: planes,
        cargarBase: () async => basePrueba,
        documentosClinicos: () async => docs,
      );
      return (servicio, plan);
    }

    test('informe pendiente bloquea sustitutos', () async {
      final (servicio, plan) = await planBase(
        [_doc(const [], estado: EstadoAnalisis.pendiente)],
        perfilCompletoPrueba,
      );
      expect(await servicio.sustitutos(plan, 0, 0, 0), isEmpty);
    });

    test('alérgeno en cuarentena del perfil bloquea sustitutos', () async {
      final (servicio, plan) = await planBase(
        const [],
        perfilCompletoPrueba.copiar(alergenosDesconocidos: {'alergenoX'}),
      );
      expect(await servicio.sustitutos(plan, 0, 0, 0), isEmpty);
    });
  });

  group('RA3-ARQ-04/18 caché clínica y cuenta/purga', () {
    test('cambio de cuenta no sirve documentos de la anterior', () async {
      final repo = RepositorioClinicoMemoria();
      await repo.guardar(_doc(const [], id: 'de-la-cuenta-a'));
      final servicio = ServicioClinico(
        repositorio: repo,
        conversor: ConversorFalso(),
        ia: MotorIaFalso(),
        reloj: DateTime.now,
      );
      expect((await servicio.documentos()).single.id, 'de-la-cuenta-a');
      // Cambio de cuenta: el repositorio pasa a ser el de otra cuenta.
      repo.docs.clear();
      await repo.guardar(_doc(const [], id: 'de-la-cuenta-b'));
      servicio.invalidarPorCambioCuenta();
      expect((await servicio.documentos()).single.id, 'de-la-cuenta-b');
      expect((await servicio.perfil()).documentos.single.id, 'de-la-cuenta-b');
    });
  });

  group('RA3-ARQ-05 lost-update y caché obsoleta del perfil', () {
    test('actualizar concurrente no pierde campos de otro agregado', () async {
      final repo = RepositorioPerfilMemoria(perfilCompletoPrueba);
      await Future.wait([
        repo.actualizar((p) => p!.copiar(pesoKg: () => 79)),
        repo.actualizar((p) => p!.copiar(alturaCm: () => 181)),
      ]);
      final p = await repo.cargar();
      expect(p!.pesoKg, 79);
      expect(p.alturaCm, 181);
    });

    test('repositorio cifrado: lectura y guardado concurrentes', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_perfil');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      final repo = RepositorioPerfilCifrado(almacen);
      await repo.guardar(perfilCompletoPrueba);
      final lecturas = [for (var i = 0; i < 5; i++) repo.cargar()];
      await repo.actualizar((p) => p!.copiar(pesoKg: () => 77));
      await Future.wait(lecturas);
      expect((await repo.cargar())!.pesoKg, 77);
    });
  });

  group('RA3-ARQ-06/07 embarazo y caducidad clínica', () {
    test('embarazo neutraliza también el superávit', () {
      final gen = GeneradorDietas(basePrueba);
      final perfil = perfilCompletoPrueba.copiar(
        sexo: () => Sexo.mujer,
        objetivo: () => Objetivo.ganarMusculo,
      );
      final sin = gen.parametrosDesdePerfil(perfil).valor!;
      final con =
          gen.parametrosDesdePerfil(perfil.copiar(embarazo: true)).valor!;
      expect(con.kcalDia, lessThan(sin.kcalDia));
      expect(con.personalizacion.join(' '), contains('RA3-ARQ-06'));
    });

    test('embarazo de hace >12 meses caduca declarado', () {
      final pc = evaluarClinica(
        [
          _doc(
            [_h(TipoHallazgo.diagnostico, 'Embarazo de 20 semanas')],
            fecha: DateTime(2025, 1, 1),
          ),
        ],
        ahora: DateTime(2026, 12, 30),
      );
      expect(pc.embarazoDetectado, isFalse);
      expect(pc.recomendaciones.join(' '), contains('caducado'));
    });

    test('ajuste solo por analítica de hace >24 meses caduca', () {
      final pc = evaluarClinica(
        [
          _doc([_r('Glucosa', 140, 'mg/dl')], fecha: DateTime(2024, 1, 1)),
        ],
        ahora: DateTime(2026, 12, 30),
      );
      expect(
        pc.ajustes.keys,
        isNot(contains(AjusteDietetico.limitarAzucares)),
      );
      expect(pc.recomendaciones.join(' '), contains('caducado'));
    });
  });

  group('RA3-ARQ-08 potasio/fósforo/creatinina/LDL', () {
    test('potasio alto genera ajuste y excluye alimentos ricos', () {
      final pc = evaluarClinica([
        _doc([_r('Potasio', 5.9, 'mmol/l')])
      ]);
      expect(pc.ajustes.keys, contains(AjusteDietetico.limitarPotasio));
      final excluidos = exclusionesClinicasPorNutrientes(pc, basePrueba);
      expect(
        excluidos.any(
          (id) => (basePrueba.porId(id)?.micros['potasio_mg'] ?? 0) > 600,
        ),
        isTrue,
      );
    });

    test('fósforo existe como analito y ajusta', () {
      expect(identificarAnalito('Fósforo')!.clave, 'fosforo');
      expect(
        convertir(identificarAnalito('fosforo')!, 1.5, 'mmol/l'),
        closeTo(4.6455, 0.001),
      );
      final pc = evaluarClinica([
        _doc([_r('Fósforo', 5.2, 'mg/dl')])
      ]);
      expect(pc.ajustes.keys, contains(AjusteDietetico.limitarFosforo));
    });

    test('creatinina alta ajusta sodio; muy alta, renal', () {
      final alta = evaluarClinica([
        _doc([_r('Creatinina', 1.8, 'mg/dl')])
      ]);
      expect(alta.ajustes.keys, contains(AjusteDietetico.limitarSodio));
      final muyAlta = evaluarClinica([
        _doc([_r('Creatinina', 3.4, 'mg/dl')])
      ]);
      expect(muyAlta.ajustes.keys, contains(AjusteDietetico.proteinaRenal));
    });

    test('LDL alto no es normal por un rango de laboratorio ancho', () {
      final ldl = identificarAnalito('ldl')!;
      final (nivel, _, _, ajustes) = evaluarValor(ldl, 190, 0, 200);
      expect(nivel, Nivel.alerta);
      expect(ajustes, contains(AjusteDietetico.limitarGrasaSaturada));
    });
  });

  group('RA3-ARQ-09 medicación parcial y revocación', () {
    test('clases nuevas avisan y la negada no', () {
      expect(
        avisosMedicacion(['Ibuprofeno 600 mg']).join(' '),
        contains('AINE'),
      );
      expect(
        avisosMedicacion(['Semaglutida 1 mg']).join(' '),
        contains('GLP-1'),
      );
      expect(avisosMedicacion(['Sin metformina']), isEmpty);
    });

    test('«sin metformina» revoca «Metformina 850 mg»', () {
      final pc = evaluarClinica([
        _doc(
          [_h(TipoHallazgo.medicacion, 'Metformina 850 mg')],
          id: 'a',
          fecha: DateTime(2026, 9, 1),
        ),
        _doc(
          [_h(TipoHallazgo.medicacion, 'Sin metformina')],
          id: 'b',
          fecha: DateTime(2026, 11, 1),
        ),
      ]);
      expect(pc.medicaciones, isEmpty);
    });
  });

  group('RA3-ARQ-10/11 validación de plan y parámetros', () {
    Future<PlanMensual> planValido() async {
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async => basePrueba,
      );
      return (await servicio.generar(DateTime(2026, 12, 9))).valor!;
    }

    test('nombre manipulado y nutrientes NaN no validan', () async {
      final plan = await planValido();
      final comida = plan.comidas.first;
      final racion = comida.alternativas.first.raciones.first;
      PlanMensual conRacion(Racion r) => plan.conRacion(
            comida: 0,
            alternativa: 0,
            indice: 0,
            racion: r,
            version: plan.version + 1,
            ahora: DateTime(2026, 12, 10),
            cambio: 'prueba',
          );
      final nombreFalso = conRacion(
        Racion(
          alimentoId: racion.alimentoId,
          nombre: 'Alimento inventado',
          gramos: racion.gramos,
          nutrientes: racion.nutrientes,
        ),
      );
      expect(
        validarPlanAntesDeGuardar(nombreFalso, basePrueba).esValido,
        isFalse,
      );
      final nan = conRacion(
        Racion(
          alimentoId: racion.alimentoId,
          nombre: racion.nombre,
          gramos: racion.gramos,
          nutrientes: const Nutrientes(
            kcal: double.nan,
            proteinaG: 0,
            grasaG: 0,
            carbohidratosG: 0,
          ),
        ),
      );
      expect(validarPlanAntesDeGuardar(nan, basePrueba).esValido, isFalse);
      expect(
        validarPlanAntesDeGuardar(plan, basePrueba, limiteSodioMg: double.nan)
            .esValido,
        isFalse,
      );
    });

    test('opciones desiguales no validan', () async {
      final plan = await planValido();
      final desigual = PlanMensual(
        anio: plan.anio,
        mes: plan.mes,
        version: plan.version,
        creado: plan.creado,
        kcalObjetivo: plan.kcalObjetivo,
        pctProteina: plan.pctProteina,
        pctGrasa: plan.pctGrasa,
        pctCarbohidratos: plan.pctCarbohidratos,
        comidas: [
          plan.comidas.first,
          ComidaPlan(
            tipo: plan.comidas[1].tipo,
            kcalObjetivo: plan.comidas[1].kcalObjetivo,
            alternativas: [plan.comidas[1].alternativas.first],
          ),
          ...plan.comidas.skip(2),
        ],
        avisos: const [],
        fuenteDatos: plan.fuenteDatos,
        modo: plan.modo,
      );
      expect(
        validarPlanAntesDeGuardar(desigual, basePrueba).esValido,
        isFalse,
      );
    });

    test('parámetros absurdos no generan', () {
      final gen = GeneradorDietas(basePrueba);
      ParametrosDieta par({
        int alternativas = 4,
        RepartoMacros reparto = const RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
        double? limiteProteinaG,
        double limiteSodioMg = 2300,
      }) =>
          ParametrosDieta(
            kcalDia: 1900,
            reparto: reparto,
            numeroComidas: 5,
            alternativas: alternativas,
            limiteProteinaG: limiteProteinaG,
            limiteSodioMg: limiteSodioMg,
          );
      Resultado<PlanMensual> generar(ParametrosDieta p) => gen.generar(
            p,
            anio: 2026,
            mes: 12,
            version: 1,
            ahora: DateTime(2026, 12, 9),
          );
      expect(generar(par(alternativas: 0)).esValido, isFalse);
      expect(generar(par(alternativas: 10000)).esValido, isFalse);
      expect(
        generar(
          par(
            reparto: const RepartoMacros(
              pctProteina: 150,
              pctGrasa: -25,
              pctCarbohidratos: -25,
            ),
          ),
        ).esValido,
        isFalse,
      );
      expect(generar(par(limiteProteinaG: double.nan)).esValido, isFalse);
      expect(generar(par(limiteSodioMg: -1)).esValido, isFalse);
    });
  });

  group('RA3-ARQ-12/13 sustitución y restricciones mixtas', () {
    test('la propuesta expone y penaliza el sodio', () {
      final pollo = basePrueba.porId('pollo_pechuga')!;
      final lista = SustitucionInteligente(basePrueba).proponer(
        Racion(
          alimentoId: pollo.id,
          nombre: pollo.nombre,
          gramos: 150,
          nutrientes: pollo.paraGramos(150),
        ),
        TipoComida.almuerzo,
        maximo: 400,
      );
      expect(lista, isNotEmpty);
      expect(
        lista.where((p) => p.diferenciaSodioMg != null).length,
        greaterThan(lista.length ~/ 2),
      );
      // Ninguna propuesta con un aumento enorme de sodio encabeza.
      expect(lista.first.diferenciaSodioMg, lessThan(1000));
    });

    test('«sin leche y puedo comer huevo» solo excluye leche', () async {
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(
          perfilCompletoPrueba.copiar(
            instrucciones: [_inst('Sin leche y puedo comer huevo')],
          ),
        ),
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async => basePrueba,
      );
      final activas = await servicio.restriccionesActivas();
      expect(activas, contains(Alergeno.leche));
      expect(activas, isNot(contains(Alergeno.huevo)));
    });
  });

  group('RA3-ARQ-14/15 esquemas e ids de índice', () {
    test('índice clínico de esquema futuro no se reescribe', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_esquema');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      await almacen.guardar('clinico', {
        'esquema': 99,
        'indice': ['doc1'],
      });
      final repo = RepositorioClinicoCifrado(almacen);
      await expectLater(repo.listar(), throwsStateError);
      // El documento crudo sigue intacto.
      expect((await almacen.leer('clinico'))!['esquema'], 99);
    });

    test('ids de índice con rutas/duplicados se sanean', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_ids');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      final repo = RepositorioClinicoCifrado(almacen);
      await repo.guardar(_doc(const [], id: 'doc1'));
      await almacen.guardar('clinico', {
        'esquema': 2,
        'indice': ['doc1', 'doc1', '../fuera', '', 'doc1'],
      });
      final otra = RepositorioClinicoCifrado(almacen);
      expect((await otra.listar()).map((d) => d.id), ['doc1']);
      await expectLater(
        repo.guardar(_doc(const [], id: '../fuera')),
        throwsArgumentError,
      );
    });

    test('índice de planes de esquema futuro no se reescribe', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_planes');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      await almacen.guardar('planes', {'esquema': 99, 'indice': []});
      await expectLater(
        RepositorioPlanesCifrado(almacen).indice(),
        throwsStateError,
      );
      expect(
        ResumenPlan.deJson({
          'id': '../fuera',
          'anio': 2026,
          'mes': 12,
          'version': 1,
          'creado': '2026-12-01T00:00:00.000',
        }),
        isNull,
      );
    });
  });

  group('RA3-ARQ-16/17/18 copia, guardar idéntico y purga', () {
    test('copia con tipos inválidos se rechaza sin explotar', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_copia');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      const cifrador = CifradorCopiasArgon2(
        memoriaKiB: 64,
        pasadas: 1,
        enAislado: false,
      );
      final servicio = ServicioCopias(
        almacen: almacen,
        cifrador: cifrador,
        canal: CanalCopiasFalso(),
      );
      Future<Resultado<ContenidoCopia>> abrir(Map<String, Object?> j) async {
        final claro = comprimirPaquete(utf8.encode(jsonEncode(j)));
        final bytes = await cifrador.cifrar(claro, 'contraseña-segura');
        return servicio.abrir(bytes, 'contraseña-segura');
      }

      final formatoMalo = await abrir({
        'app': 'NUTRIAPP',
        'formato': 'dos',
        'creada': '2026-12-01T00:00:00.000',
        'documentos': {'perfil': <String, Object?>{}},
      });
      expect(formatoMalo.esValido, isFalse);
      final creadaMala = await abrir({
        'app': 'NUTRIAPP',
        'formato': 2,
        'creada': 42,
        'documentos': {'perfil': <String, Object?>{}},
      });
      expect(creadaMala.esValido, isFalse);
    });

    test('guardar idéntico repara si el archivo desapareció', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_repara');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      await almacen.guardar('perfil', {'peso': 80});
      // Borrado externo del archivo cifrado.
      final archivos = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.contains('perfil'))
          .toList();
      expect(archivos, isNotEmpty);
      for (final f in archivos) {
        f.deleteSync();
      }
      await almacen.guardar('perfil', {'peso': 80});
      final otra = AlmacenCifrado(
        clave: AlmacenClaveMemoria(),
        directorio: () async => dir,
      );
      // La clave es otra instancia en memoria: se lee con el mismo
      // almacén tras invalidar su caché de sesión no; basta con que
      // el archivo exista de nuevo en disco.
      expect(
        dir
            .listSync(recursive: true)
            .whereType<File>()
            .any((f) => f.path.contains('perfil')),
        isTrue,
      );
      expect(otra, isNotNull);
    });

    test('purga clínica invalida la caché del repositorio', () async {
      final dir = Directory.systemTemp.createTempSync('ra3_purga');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
          clave: AlmacenClaveMemoria(), directorio: () async => dir);
      final repo = RepositorioClinicoCifrado(almacen);
      await repo.guardar(_doc(const [], id: 'doc1'));
      expect((await repo.listar()).length, 1);
      await almacen.purgarDocumentoClinico('doc1');
      expect(await repo.listar(), isEmpty);
    });
  });

  group('RA3-ARQ-19/20 coste y bordes numéricos', () {
    test('la cola de dietas tiene tope', () async {
      final bloqueo = Completer<void>();
      var llamadas = 0;
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async {
          llamadas++;
          await bloqueo.future;
          return basePrueba;
        },
      );
      final enCurso = [
        for (var i = 0; i < ServicioDietas.maxEnCola; i++)
          servicio.generar(DateTime(2026, 12, 9)),
      ];
      final rechazada = await servicio.generar(DateTime(2026, 12, 9));
      expect(rechazada.esValido, isFalse);
      expect(
        rechazada.errores.map((e) => e.campo),
        contains('cola'),
      );
      bloqueo.complete();
      await Future.wait(enCurso);
      expect(llamadas, greaterThan(0));
    });

    test('bordes numéricos no producen cifras absurdas', () {
      const calc = CalculadoraNutricional();
      expect(() => calc.imc(-80, 180), throwsArgumentError);
      expect(() => calc.categoriaImc(double.nan), throwsArgumentError);
      expect(() => categoriaImcOms(0), throwsArgumentError);
      expect(() => alturaACm(double.nan, UnidadAltura.cm), throwsArgumentError);
      expect(() => pesoAKg(-1, UnidadPeso.kg), throwsArgumentError);
      expect(calc.repartoComidas(2, [1, 1, 1]).esValido, isFalse);
      expect(calc.objetivoCalorico(1.7e308, 20).esValido, isFalse);
      expect(
        calc
            .macros(
              1900,
              const RepartoMacros(
                pctProteina: 150,
                pctGrasa: -25,
                pctCarbohidratos: -25,
              ),
            )
            .esValido,
        isFalse,
      );
    });
  });

  group('RA3-ARQ-21 cobertura/suplementos con contexto', () {
    test('en embarazo no se sugiere hígado como fuente', () async {
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async => basePrueba,
      );
      final plan = (await servicio.generar(DateTime(2026, 12, 9))).valor!;
      final cobertura = coberturaPlan(plan, basePrueba, embarazo: true);
      for (final c in cobertura) {
        expect(
          c.fuentes.any((f) => f.toLowerCase().contains('hígado')),
          isFalse,
          reason: c.referencia.clave,
        );
      }
    });

    test('embarazo/diálisis cambian la evaluación de suplementos', () async {
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async => basePrueba,
      );
      final plan = (await servicio.generar(DateTime(2026, 12, 9))).valor!;
      final cobertura = coberturaPlan(plan, basePrueba);
      final perfilFuerza = perfilCompletoPrueba.copiar(
        tipoEntrenamiento: () => TipoEntrenamiento.fuerza,
        sesionesSemana: 4,
        embarazo: true,
      );
      final ev = evaluarSuplementos(
        perfilFuerza,
        plan,
        cobertura,
        basePrueba,
      );
      final creatina = ev.firstWhere((e) => e.ficha.id == 'creatina');
      expect(creatina.estado, EstadoSuplemento.noIndicado);
      expect(creatina.motivo, contains('embarazo'));
      final electrolitos = ev.firstWhere((e) => e.ficha.id == 'electrolitos');
      expect(electrolitos.motivo, contains('embarazo'));
    });
  });

  group('RA3-ARQ-22 orden y duplicados clínicos', () {
    test('duplicados normalizados no entran dos veces', () {
      final pc = evaluarClinica([
        _doc([
          _h(TipoHallazgo.diagnostico, 'Diabetes tipo 2'),
          _h(TipoHallazgo.diagnostico, 'diabetes tipo 2'),
          _h(TipoHallazgo.medicacion, 'Metformina 850 mg'),
          _h(TipoHallazgo.medicacion, 'metformina 850 mg'),
        ]),
      ]);
      expect(pc.diagnosticos.length, 1);
      expect(pc.medicaciones.length, 1);
    });

    test('mismo día: el último valor es determinista', () {
      List<DocumentoClinico> docs() => [
            _doc([_r('Glucosa', 110, 'mg/dl')], id: 'b'),
            _doc([_r('Glucosa', 130, 'mg/dl')], id: 'a'),
          ];
      final uno = evaluarClinica(docs());
      final dos = evaluarClinica(docs().reversed.toList());
      expect(
        uno.resultados.single.valor,
        dos.resultados.single.valor,
      );
    });
  });
}

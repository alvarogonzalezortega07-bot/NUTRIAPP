import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/estado_agente.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/sistema/estado_red.dart';
import 'package:nutriapp/data/identidad/rutas_almacen.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/identidad/politica_copia.dart';
import 'package:nutriapp/presentation/widgets/banner_agente_ia.dart';

import '../apoyo.dart';

const _folioLactosa =
    '''{"tipo":"analitica","fecha":"2026-10-14","resumen":"Bioquímica.",
 "resultados":[{"nombre":"Glucosa","valor":"112","unidad":"mg/dL","ref_min":70,"ref_max":110}],
 "diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":["Intolerancia a la lactosa"],
 "recomendaciones":["Reducir azúcares"]}''';

const _folioOk =
    '{"tipo":"otro","fecha":null,"resumen":"ok","resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],"recomendaciones":[]}';

/// Motor cuyo estado lo fija la prueba (banner y cola).
class MotorEstado implements MotorAnalisis {
  MotorEstado(
    this.estado, {
    this.datosMoviles = false,
    this.progreso,
    this.detalle,
  });

  EstadoIa estado;
  bool datosMoviles;
  int? progreso;
  String? detalle;
  bool pausada = false;
  int lecturas = 0;
  int instalaciones = 0;
  Completer<void>? bloqueoLectura;

  @override
  Future<InfoIa> info() async => InfoIa(
        pausada ? EstadoIa.enPausa : estado,
        modelo: 'Gemma 4 E4B',
        progreso: progreso,
        tamanoGb: 3.66,
        datosMoviles: datosMoviles,
        detalle: detalle,
        restante:
            estado == EstadoIa.descargando ? const Duration(minutes: 4) : null,
      );

  @override
  Stream<int> instalar() async* {
    instalaciones++;
    estado = EstadoIa.descargando;
    yield progreso ?? 20;
    await Completer<void>().future;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.documento}) async {
    lecturas++;
    final b = bloqueoLectura;
    if (b != null) await b.future;
    return _folioOk;
  }

  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) =>
      leerImagen(Uint8List(0), instruccion);

  @override
  Future<void> precalentar() async {}

  @override
  Future<void> precargar() async {}

  @override
  Future<void> pausarDescarga() async => pausada = true;

  @override
  Future<void> reanudarDescarga() async => pausada = false;

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}

Future<void> _abrirBarra(WidgetTester tester, String clave) async {
  await tester.tap(find.byKey(Key(clave)));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: clave);
}

Future<void> _desplazar(WidgetTester tester) async {
  final listas = find.byType(Scrollable);
  if (listas.evaluate().isEmpty) return;
  await tester.drag(listas.first, const Offset(0, -280));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'navegar INICIO y las 6 pestañas, pulsar y desplazar no infiere ni desborda',
    (tester) async {
      await tamanoPrueba(tester, const Size(390, 1600));
      final ia = MotorIaFalso();
      final clinico = clinicoPrueba(ia: ia);
      final agente = AgenteIa(ia: ia, clinico: clinico);
      await tester.pumpWidget(
        appPrueba(
          perfil: RepositorioPerfilMemoria(perfilCompletoPrueba),
          clinico: clinico,
          agente: agente,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);
      expect(find.byKey(const Key('portada_escaner')), findsNothing);
      expect(find.byKey(const Key('boton_inicio')), findsOneWidget);

      await tester.tap(find.byKey(const Key('boton_ajustes')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('seccion_copias')), findsOneWidget);
      await _desplazar(tester);
      await tester.tap(find.byKey(const Key('ajustes_inicio')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('boton_avisos')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hoja_avisos')), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      for (final clave in [
        'barra_perfil',
        'barra_informes',
        'barra_suplementacion',
        'barra_dietaActual',
        'barra_misDietas',
        'barra_evolucion',
      ]) {
        await _abrirBarra(tester, clave);
        await _desplazar(tester);
      }

      await tester.tap(find.byKey(const Key('barra_perfil')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('campo_peso')), findsOneWidget);
      await tester.tap(find.byKey(const Key('campo_peso')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('barra_informes')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boton_adjuntar')), findsOneWidget);

      await tester.tap(find.byKey(const Key('barra_dietaActual')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boton_generar')), findsOneWidget);

      await tester.tap(find.byKey(const Key('barra_evolucion')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boton_anadir_medicion')), findsOneWidget);

      await tester.tap(find.byKey(const Key('barra_inicio')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portada_compra')));
      await tester.pumpAndSettle();
      await _desplazar(tester);
      await tester.tap(find.byKey(const Key('boton_inicio')));
      await tester.pumpAndSettle();

      expect(ia.lecturas, 0, reason: 'navegar y desplazar no debe inferir');
      expect(find.byKey(const Key('portada_escaner')), findsNothing);
      expect(find.textContaining('Escanea'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el banner unificado muestra cada fase del agente', (
    tester,
  ) async {
    Future<void> montar(MotorEstado ia, {ValueNotifier<EstadoRed>? red}) async {
      final agente = AgenteIa(
        ia: ia,
        clinico: clinicoPrueba(ia: ia),
        red: red,
      );
      await agente.refrescar();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BannerAgenteIa(
              key: Key('banner_${ia.estado.name}'),
              agente: agente,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await montar(MotorEstado(EstadoIa.descargando, progreso: 40));
    expect(find.textContaining('Descargando'), findsWidgets);
    expect(find.byKey(const Key('pausar_descarga_ia')), findsOneWidget);

    await montar(MotorEstado(EstadoIa.verificando));
    await tester.pump();
    expect(find.byKey(const Key('estado_agente_ia')), findsOneWidget);
    expect(find.textContaining('Comprobando la descarga'), findsWidgets);

    // Interfaz limpia: lista no reserva banner ni texto.
    await montar(MotorEstado(EstadoIa.lista));
    expect(find.byKey(const Key('estado_agente_ia')), findsNothing);
    expect(find.textContaining('Lista'), findsNothing);

    await montar(MotorEstado(EstadoIa.enPausa, progreso: 40));
    expect(find.textContaining('en pausa'), findsWidgets);
    expect(find.byKey(const Key('reanudar_descarga_ia')), findsOneWidget);

    await montar(MotorEstado(EstadoIa.error, detalle: 'Sin espacio'));
    expect(find.textContaining('tuvo un error'), findsWidgets);

    final red = ValueNotifier(EstadoRed.conectadaMovil);
    await montar(MotorEstado(EstadoIa.descargando, progreso: 10), red: red);
    expect(find.byKey(const Key('aviso_datos_moviles_ia')), findsOneWidget);
  });

  test('en cola y analizando salen del mismo agente', () async {
    final ia = MotorEstado(EstadoIa.lista);
    ia.bloqueoLectura = Completer<void>();
    final repo = RepositorioClinicoMemoria();
    final clinico = clinicoPrueba(ia: ia, repo: repo);
    final agente = AgenteIa(ia: ia, clinico: clinico);

    await repo.guardarOriginal(
      'cola-1',
      'informe_1.pdf',
      Uint8List.fromList([1]),
    );
    await repo.guardar(
      DocumentoClinico(
        id: 'cola-1',
        nombre: 'informe_1.pdf',
        subido: noviembre2026(),
        paginas: 1,
        estado: EstadoAnalisis.pendiente,
      ),
    );
    await agente.refrescar();
    expect(agente.estado.fase, FaseAgente.enCola);
    expect(agente.estado.rotulo, 'En cola');

    final analisis = clinico.reanudarPendientes();
    for (var i = 0; i < 20 && !clinico.procesando; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await agente.refrescar();
    expect(clinico.procesando, isTrue);
    expect(agente.estado.fase, FaseAgente.analizando);
    expect(agente.estado.rotulo, 'Analizando');
    ia.bloqueoLectura!.complete();
    await analisis;
    await clinico.esperar();
    await agente.refrescar();
    expect(agente.estado.fase, FaseAgente.lista);
  });

  testWidgets('pausar y reanudar la descarga desde el banner', (tester) async {
    final ia = MotorEstado(EstadoIa.descargando, progreso: 33);
    final agente = AgenteIa(
      ia: ia,
      clinico: clinicoPrueba(ia: ia),
    );
    await agente.refrescar();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BannerAgenteIa(agente: agente)),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('pausar_descarga_ia')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(ia.pausada, isTrue);
    expect(find.textContaining('en pausa'), findsWidgets);
    await tester.tap(find.byKey(const Key('reanudar_descarga_ia')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(ia.pausada, isFalse);
  });

  test('adjuntar durante la descarga deja el documento en cola', () async {
    final ia = MotorDescargaEspera();
    final clinico = clinicoPrueba(ia: ia);
    final agente = AgenteIa(ia: ia, clinico: clinico);
    final ciclo = agente.arrancar();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await clinico.adjuntar([
      ArchivoAdjunto('informe_1.pdf', Uint8List.fromList([4, 5, 6])),
    ]);
    expect(
      (await clinico.documentos()).single.estado,
      isNot(EstadoAnalisis.analizado),
    );
    expect(ia.lecturas, 0);
    ia.listo.complete();
    await ciclo;
    await clinico.esperar();
    expect(
      (await clinico.documentos()).single.estado,
      EstadoAnalisis.analizado,
    );
    expect(ia.lecturas, greaterThan(0));
  });

  test(
    'adjuntar con Gemma lista analiza y el mismo archivo no se duplica',
    () async {
      final ia = MotorIaFalso(respuestas: [_folioOk]);
      final clinico = clinicoPrueba(ia: ia);
      final bytes = Uint8List.fromList([7, 7, 7]);
      await clinico.adjuntar([ArchivoAdjunto('informe_1.pdf', bytes)]);
      await clinico.esperar();
      expect(
        (await clinico.documentos()).single.estado,
        EstadoAnalisis.analizado,
      );
      final lecturas = ia.lecturas;
      await clinico.adjuntar([ArchivoAdjunto('informe_1.pdf', bytes)]);
      await clinico.esperar();
      expect(await clinico.documentos(), hasLength(1));
      expect(ia.lecturas, lecturas);
    },
  );

  test('cancelar el análisis conserva documento y original', () async {
    final ia = MotorEstado(EstadoIa.lista);
    ia.bloqueoLectura = Completer<void>();
    final repo = RepositorioClinicoMemoria();
    final clinico = clinicoPrueba(ia: ia, repo: repo);
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final adjunto = clinico.adjuntar([ArchivoAdjunto('informe_1.pdf', bytes)]);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await clinico.cancelarAnalisis();
    ia.bloqueoLectura!.complete();
    await adjunto;
    await clinico.esperar();
    final docs = await clinico.documentos();
    expect(docs, hasLength(1));
    expect(await repo.original(docs.single.id), bytes);
  });

  test(
    'la dieta respeta la lactosa del informe y se marca desactualizada',
    () async {
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      final dietas = servicioDietasPrueba(perfiles, planes);
      final clinico = clinicoPrueba(
        ia: MotorIaFalso(respuestas: [_folioLactosa]),
      );
      dietas.clinico = clinico.perfil;
      dietas.documentosClinicos = clinico.documentos;
      await clinico.adjuntar([
        ArchivoAdjunto('informe_1.pdf', Uint8List.fromList([9])),
      ]);
      await clinico.esperar();
      for (final d in await clinico.documentos()) {
        for (final h in d.hallazgos) {
          if (h.pendienteRevision) {
            await clinico.confirmarDato(
              documentoId: d.id,
              pagina: h.pagina,
              texto: h.texto,
            );
          }
        }
      }
      final plan = (await dietas.generar(noviembre2026())).valor!;
      expect(plan.alergenosExcluidos, contains(Alergeno.leche));
      expect(plan.documentosUsados, isNotEmpty);
      final base = await dietas.baseAlimentos();
      for (final c in plan.comidas) {
        for (final a in c.alternativas) {
          for (final r in a.raciones) {
            expect(
              base.porId(r.alimentoId)!.alergenos.contains(Alergeno.leche),
              isFalse,
            );
          }
        }
      }
      expect(await dietas.dietaDesactualizada(noviembre2026()), isFalse);
      await perfiles.guardar(perfilCompletoPrueba.copiar(pesoKg: () => 91));
      expect(await dietas.dietaDesactualizada(noviembre2026()), isTrue);
      expect((await planes.listar()).single.id, plan.id);
    },
  );

  testWidgets('DIETA ACTUAL muestra Desactualizada si cambia el perfil', (
    tester,
  ) async {
    await tamanoPrueba(tester, const Size(390, 2200));
    final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
    final planes = RepositorioPlanesMemoria();
    await tester.pumpWidget(appPrueba(perfil: perfiles, planes: planes));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_generar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_plan')), findsOneWidget);
    await perfiles.guardar(perfilCompletoPrueba.copiar(pesoKg: () => 88));
    await tester.tap(find.byKey(const Key('barra_inicio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('dieta_desactualizada')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('dieta_desactualizada')), findsOneWidget);
    expect(find.text('Desactualizada'), findsOneWidget);
    expect((await planes.listar()), hasLength(1));
  });

  test('el almacén local vive en cuentas/local y no mueve el modelo', () async {
    final raiz = await Directory.systemTemp.createTemp('nutri_local_');
    addTearDown(() => raiz.delete(recursive: true));
    await Directory('${raiz.path}/modelos').create();
    await File('${raiz.path}/modelos/marcador.txt').writeAsString('e4b');
    await File('${raiz.path}/perfil.cifrado').writeAsString('dato');
    final local = await RutasAlmacen.prepararLocal(raiz: raiz);
    expect(local.path.endsWith('cuentas/local'), isTrue);
    expect(File('${local.path}/perfil.cifrado').existsSync(), isTrue);
    expect(File('${raiz.path}/perfil.cifrado').existsSync(), isFalse);
    expect(File('${raiz.path}/modelos/marcador.txt').readAsStringSync(), 'e4b');
    expect(PoliticaCopia.local.directorioDatos, RutasCopia.local);
    expect(
      PoliticaCopia.local.excluyeDeCopiaSistema(
        '${RutasCopia.local}/perfil.cifrado',
      ),
      isTrue,
    );
  });

  testWidgets('Ajustes explica el modo local y exporta .nutriapp', (
    tester,
  ) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', perfilCompletoPrueba.aJson());
    final canal = CanalCopiasFalso();
    await tester.pumpWidget(appPrueba(copias: copiasPrueba(almacen, canal)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_ajustes')));
    await tester.pumpAndSettle();
    expect(find.text('Acceso local en este dispositivo'), findsOneWidget);
    expect(find.byKey(const Key('aviso_recuperacion_local')), findsOneWidget);
    expect(find.textContaining('.nutriapp'), findsWidgets);
    await tester.ensureVisible(find.byKey(const Key('boton_crear_copia')));
    await tester.tap(find.byKey(const Key('boton_crear_copia')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('contrasena_copia')),
      'contraseña-segura',
    );
    await tester.enterText(
      find.byKey(const Key('contrasena_copia_2')),
      'contraseña-segura',
    );
    await tester.tap(find.byKey(const Key('confirmar_contrasena')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 3)),
    );
    await tester.pumpAndSettle();
    expect(canal.exportados.single.$1, contains('.nutriapp'));
  });

  test('no quedan restos del escáner en manifiesto ni dependencias', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(manifest.contains('android.permission.CAMERA'), isFalse);
    expect(pubspec.contains('mobile_scanner'), isFalse);
    expect(pubspec.contains('camera:'), isFalse);
  });
}

/// Descarga controlada: no está lista hasta que la prueba lo permite.
class MotorDescargaEspera implements MotorAnalisis {
  final listo = Completer<void>();
  bool lista = false;
  int lecturas = 0;

  @override
  Future<InfoIa> info() async => InfoIa(
        lista ? EstadoIa.lista : EstadoIa.descargando,
        modelo: 'Gemma 4 E4B',
        progreso: lista ? 100 : 15,
        tamanoGb: 3.66,
      );

  @override
  Stream<int> instalar() async* {
    yield 15;
    await listo.future;
    lista = true;
    yield 100;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.documento}) async {
    lecturas++;
    return _folioOk;
  }

  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) =>
      leerImagen(Uint8List(0), instruccion);

  @override
  Future<void> precalentar() async {}

  @override
  Future<void> precargar() async {}

  @override
  Future<void> pausarDescarga() async {}

  @override
  Future<void> reanudarDescarga() async {}

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}

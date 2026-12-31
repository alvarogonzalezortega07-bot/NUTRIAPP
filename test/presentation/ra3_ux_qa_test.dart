/// Guardas RA3-UX/QA renderizadas y medidas (no cadenas de fuente):
/// contraste calculado sobre superficies reales del tema nocturno,
/// estados de error con salida, rebuilds contados y listas virtuales.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/app.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';
import 'package:nutriapp/application/cache_futuro.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/sistema/servicio_sistema.dart';
import 'package:nutriapp/data/actualizacion/actualizador_android.dart';
import 'package:nutriapp/presentation/pantallas/ajustes.dart';
import 'package:nutriapp/presentation/pantallas/avisos.dart';
import 'package:nutriapp/presentation/pantallas/compra.dart';
import 'package:nutriapp/presentation/pantallas/informes_clinicos.dart';
import 'package:nutriapp/presentation/pantallas/preparacion.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/tema/tema.dart';
import 'package:nutriapp/presentation/widgets/banner_agente_ia.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';
import 'package:nutriapp/presentation/widgets/estilo.dart';
import 'package:nutriapp/presentation/widgets/estado_async.dart';

import '../apoyo.dart';

class _CompraFallaUnaVez extends ServicioCompra {
  _CompraFallaUnaVez(ServicioDietas dietas)
      : super(dietas: dietas, marcas: RepositorioMarcasCompraMemoria());
  int intentos = 0;

  @override
  Future<ListaCompra?> lista(DateTime fecha, String clave) async {
    intentos++;
    if (intentos == 1) throw StateError('fallo transitorio');
    return null;
  }
}

class _RepoClinicoFalla extends RepositorioClinicoMemoria {
  bool fallando = true;
  @override
  Future<List<DocumentoClinico>> listar() async {
    if (fallando) throw StateError('lectura fallida');
    return super.listar();
  }
}

class _SistemaFalla implements ServicioSistema {
  int intentos = 0;
  @override
  Future<EstadoSistema> estado() async {
    intentos++;
    if (intentos == 1) throw StateError('sin plataforma');
    return const EstadoSistema(
      permisoInstalar: true,
      bateriaLibre: true,
      esXiaomi: false,
    );
  }

  @override
  Future<void> pedirInstalar() async {}
  @override
  Future<void> pedirBateria() async {}
  @override
  Future<void> abrirInicioAutomatico() async {}
}

class _IaError implements MotorAnalisis {
  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.error, modelo: 'x', detalle: 'fallo');
  @override
  Stream<int> instalar() async* {}
  @override
  Future<String> leerImagen(Uint8List i, String s,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      '';
  @override
  Future<String> redactar(String s,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async =>
      '';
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

void main() {
  tearDown(() {
    estiloActual = const PreferenciasVisuales();
  });

  test('RA3-UX-01 contraste AA sobre superficies reales nocturnas', () {
    estiloActual = const PreferenciasVisuales(modo: ModoVisual.nocturno);
    final tema = temaOscuro();
    final pares = <(String, Color, Color)>[
      (
        'texto/superficie',
        tema.colorScheme.onSurface,
        tema.colorScheme.surface
      ),
      (
        'texto2/superficie',
        tema.colorScheme.onSurfaceVariant,
        tema.colorScheme.surface
      ),
      ('texto/tarjeta', colorTextoPanel, tema.cardTheme.color!),
      ('texto/campo', colorTextoPanel, tema.inputDecorationTheme.fillColor!),
      (
        'etiqueta/campo',
        tema.inputDecorationTheme.labelStyle!.color!,
        tema.inputDecorationTheme.fillColor!
      ),
      (
        'texto/chip',
        tema.chipTheme.labelStyle!.color!,
        tema.chipTheme.backgroundColor!
      ),
      ('texto/diálogo', colorTextoPanel, tema.dialogTheme.backgroundColor!),
      ('texto/hoja', colorTextoPanel, tema.bottomSheetTheme.backgroundColor!),
      ('texto/ficha', colorTextoPanel, colorSuperficieFicha),
      ('texto2/ficha', colorTextoPanelSecundario, colorSuperficieFicha),
      for (final pastel in [
        const Color(0xFFFDE7EE),
        const Color(0xFFFFF4D6),
        const Color(0xFFFFF3E0),
        const Color(0xFFE8F7EE),
        const Color(0xFFF6F3FF),
        const Color(0xFFE8F6FF),
        Colors.white,
      ])
        ('texto/pastel $pastel', colorTextoPanel, fondoSuave(pastel)),
      for (final acento in [
        const Color(0xFFB45F00),
        const Color(0xFFB3261E),
        const Color(0xFF1252C4),
        const Color(0xFFE2580B),
        const Color(0xFF6B2FD1),
      ])
        ('acento $acento/ficha', acentoTexto(acento), colorSuperficieFicha),
    ];
    for (final (nombre, texto, fondo) in pares) {
      expect(
        contrasteWcag(texto, fondo),
        greaterThanOrEqualTo(4.5),
        reason: '$nombre debe superar AA en nocturno',
      );
    }
  });

  testWidgets('RA3-UX-01 nocturno renderizado sin blanco sobre blanco',
      (tester) async {
    estiloActual = const PreferenciasVisuales(modo: ModoVisual.nocturno);
    await tester.pumpWidget(
      MaterialApp(
        theme: temaClaro(),
        darkTheme: temaOscuro(),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: Column(
            children: [
              const Card(child: ListTile(title: Text('Tarjeta'))),
              const Chip(label: Text('Chip')),
              const TextField(decoration: InputDecoration(labelText: 'Campo')),
              Container(
                color: fondoSuave(const Color(0xFFFDE7EE)),
                child: Text('Aviso', style: TextStyle(color: colorTextoPanel)),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Tarjeta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RA3-UX-02 compra: reintentar con éxito limpia el error',
      (tester) async {
    final dietas = servicioDietasPrueba(
        RepositorioPerfilMemoria(), RepositorioPlanesMemoria());
    final compra = _CompraFallaUnaVez(dietas);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PantallaCompra(
            servicio: compra,
            reloj: () => DateTime(2026, 11, 26),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo calcular'), findsWidgets);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compra_vacia')), findsOneWidget);
    expect(find.textContaining('No se pudo calcular'), findsNothing);
  });

  testWidgets('RA3-UX-03 informes: error con reintento, no spinner eterno',
      (tester) async {
    final repo = _RepoClinicoFalla();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PantallaInformesClinicos(servicio: clinicoPrueba(repo: repo)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    repo.fallando = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.byType(EstadoError), findsNothing);
  });

  testWidgets('RA3-UX-03 preparación: error con reintento y salida',
      (tester) async {
    final sistema = _SistemaFalla();
    await tester.pumpWidget(
      MaterialApp(home: PantallaPreparacion(sistema: sistema)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Continuar sin comprobar'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prep_listo')), findsOneWidget);
  });

  testWidgets('RA3-UX-04 banner en error ofrece Reintentar', (tester) async {
    final ia = _IaError();
    final agente = AgenteIa(ia: ia, clinico: clinicoPrueba(ia: ia));
    await agente.refrescar();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: BannerAgenteIa(agente: agente))),
    );
    await tester.pump();
    expect(find.byKey(const Key('reintentar_ia')), findsOneWidget);
    // TalkBack: región viva solo con la fase, sin porcentajes en ráfaga.
    final vivo = tester.widgetList<Semantics>(find.byType(Semantics)).where(
          (s) => s.properties.liveRegion == true,
        );
    expect(vivo, isNotEmpty);
    expect(vivo.first.properties.label, isNot(contains('%')));
  });

  testWidgets('RA3-UX-06 hoja Avisos con scroll a escala grande',
      (tester) async {
    await tamanoPrueba(tester, const Size(360, 640));
    final actualizacion = ServicioActualizacion(
      buildInstalado: 0,
      fuente: const FuenteActualizacionesWeb('https://ejemplo.invalido/v.json'),
      instalador: const InstaladorApkNulo(),
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.5)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => mostrarAvisos(
                context,
                actualizacion: actualizacion,
                clinico: clinicoPrueba(),
                planDelMes: Future.value(null),
                alAbrir: (_) {},
                alAjustes: () {},
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hoja_avisos')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('hoja_avisos')),
        matching: find.byType(SingleChildScrollView),
      ),
      findsOneWidget,
    );
    await tester.drag(
      find.byKey(const Key('hoja_avisos')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('RA3-UX-07 barra crece con la escala de texto', (tester) async {
    Future<double> altoBarra(double escala) async {
      await tamanoPrueba(tester, const Size(390, 800));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(escala)),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: BarraInferior(
              activa: Carpeta.inicio,
              alSeleccionar: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.getSize(find.byType(BarraInferior)).height;
    }

    expect(await altoBarra(2), greaterThan(await altoBarra(1)));
  });

  testWidgets('RA3-UX-09 navegar no reconstruye paneles ocultos',
      (tester) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    await tester.pumpWidget(appPrueba());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    final trasPerfil = construccionesPanelesArmazon;
    await tester.tap(find.byKey(const Key('barra_inicio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    // Ida y vuelta solo reconstruye los dos paneles que cambian de
    // visibilidad (inicio y perfil, 2+2), no los ocho del IndexedStack.
    expect(construccionesPanelesArmazon - trasPerfil, lessThanOrEqualTo(4));
  });

  testWidgets('RA3-UX-10 slider de Ajustes no reconstruye los paneles',
      (tester) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    await tester.pumpWidget(appPrueba());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_ajustes')));
    await tester.pumpAndSettle();
    final slider = find.byKey(const Key('ajuste_intensidad'));
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final paneles = construccionesPanelesAjustes;
    final gesto = await tester.startGesture(tester.getCenter(slider));
    await gesto.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(construccionesPanelesAjustes, paneles,
        reason: 'arrastrar solo reconstruye el slider');
    await gesto.up();
    await tester.pumpAndSettle();
  });

  testWidgets('RA3-UX-11 lista virtualizada construye solo lo visible',
      (tester) async {
    var construidos = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: listaVirtualizada(
            elementos: [
              for (var i = 0; i < 200; i++)
                () {
                  construidos++;
                  return SizedBox(height: 60, child: Text('fila $i'));
                },
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(construidos, lessThan(40));
  });

  test('RA3-UX-12 CacheFuturo con TTL desaloja y recarga', () async {
    final cache = CacheFuturo<int>(ttl: const Duration(milliseconds: 30));
    var cargas = 0;
    Future<int> cargar() async => ++cargas;
    expect(await cache.obtener('k', cargar), 1);
    expect(await cache.obtener('k', cargar), 1);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(await cache.obtener('k', cargar), 2);
    cache.invalidar();
  });
}

// Capturas visuales de las pantallas para revisión de diseño. Se ejecuta en
// CI con `flutter test capturas --update-goldens`; las imágenes se publican
// en la rama ci-status (carpeta capturas/). No forma parte de las pruebas.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/presentation/pantallas/inicio.dart' show recursosPortada;
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';
import 'package:nutriapp/presentation/widgets/icono_carpeta.dart';
import 'package:nutriapp/presentation/widgets/iconos_barra.dart';

import '../test/apoyo.dart';

Future<void> _fuentes() async {
  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz == null) return;
  final dir = Directory('$raiz/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return;
  final roboto = FontLoader('Roboto');
  for (final f in dir.listSync().whereType<File>()) {
    final n = f.path.split('/').last;
    if (n.startsWith('Roboto-') && n.endsWith('.ttf')) {
      roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await roboto.load();
  // Montserrat (rótulos y marca de la portada), incluida en la aplicación.
  final montserrat = FontLoader('Montserrat');
  for (final n in ['Bold', 'ExtraBold', 'Black', 'BlackItalic']) {
    final f = File('assets/fonts/Montserrat-$n.ttf');
    if (f.existsSync()) montserrat.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await montserrat.load();
  final iconos = File('${dir.path}/MaterialIcons-Regular.otf');
  if (iconos.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(
              Future.value(ByteData.sublistView(iconos.readAsBytesSync()))))
        .load();
  }
}

Future<void> _captura(WidgetTester t, String nombre) async {
  await t.pumpAndSettle();
  await expectLater(
      find.byType(MaterialApp).first, matchesGoldenFile('salida/$nombre.png'));
}

void main() {
  setUpAll(_fuentes);

  testWidgets('iconos de la barra inferior', (t) async {
    await tamanoPrueba(t, const Size(900, 420));
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF061B3B),
        body: Column(children: [
          const SizedBox(height: 16),
          Wrap(spacing: 18, runSpacing: 12, alignment: WrapAlignment.center, children: [
            for (final c in Carpeta.values)
              Column(mainAxisSize: MainAxisSize.min, children: [
                IconoBarraColor(carpeta: c, tamano: 120, activo: c == Carpeta.dietaActual),
                Text(c.etiquetaCorta, style: const TextStyle(color: Colors.white)),
              ]),
          ]),
          const Spacer(),
          BarraInferior(activa: Carpeta.dietaActual, alSeleccionar: (_) {}),
        ]),
      ),
    ));
    await t.runAsync(() async {
      for (final c in Carpeta.values) {
        await precacheImage(AssetImage(IconoBarraColor.recurso3d(c)), t.element(find.byType(Scaffold)));
      }
    });
    await t.pump();
    await _captura(t, '00_barra_iconos');
  });

  testWidgets('iconos de carpeta', (t) async {
    await tamanoPrueba(t, const Size(760, 300));
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: ColoresApp.fondo,
        body: Center(
          child: Wrap(spacing: 28, runSpacing: 24, children: [
            for (final c in Carpeta.values)
              Column(mainAxisSize: MainAxisSize.min, children: [
                IconoCarpeta(carpeta: c, tamano: 110),
                Text(c.etiquetaCorta),
              ]),
          ]),
        ),
      ),
    ));
    // Espera a que se decodifiquen las ilustraciones antes de capturar.
    await t.runAsync(() async {
      for (final c in Carpeta.values) {
        await precacheImage(AssetImage(c.imagen), t.element(find.byType(Scaffold)));
      }
    });
    await _captura(t, '00_iconos');
  });

  for (final (nombre, tam) in [
    ('movil', const Size(390, 844)),
    ('tableta', const Size(1194, 834)),
  ]) {
    testWidgets('pantallas $nombre', (t) async {
      await tamanoPrueba(t, tam);
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      await servicioDietasPrueba(perfiles, planes).generar(noviembre2026());
      await t.pumpWidget(appPrueba(perfil: perfiles, planes: planes));
      // Imágenes del diseño (portada, barra e interiores) ya decodificadas.
      await t.runAsync(() async {
        final ctx = t.element(find.byType(Scaffold).first);
        for (final a in [
          ...recursosPortada,
          'assets/portada/perfil_holograma.png',
          'assets/portada/ajustes_engranaje.png',
          'assets/portada/ajustes_holograma.png',
          'assets/barra/inicio.png',
          for (final c in Carpeta.values) ...[c.imagen, 'assets/barra/${c.name}.png'],
        ]) {
          try {
            await precacheImage(AssetImage(a), ctx);
          } on Object {
            // Sin imagen para esa carpeta (p. ej. Evolución en la barra).
          }
        }
      });
      await t.pumpAndSettle();
      await _captura(t, '${nombre}_01_inicio');
      for (final c in [
        Carpeta.perfil,
        Carpeta.informes,
        Carpeta.dietaActual,
        Carpeta.misDietas,
        Carpeta.suplementacion,
        Carpeta.evolucion,
        Carpeta.compra,
      ]) {
        await t.tap(find.byKey(const Key('boton_inicio')).hitTestable().first,
            warnIfMissed: false);
        await t.pumpAndSettle();
        final k = find.byKey(Key('portada_${c.name}'));
        await t.pumpAndSettle();
        await t.tap(k);
        await _captura(t, '${nombre}_${c.index + 1}_${c.name}');
      }
    });
  }

  // Portada en todas las relaciones de aspecto, vertical y horizontal, con
  // barra de estado y zona de gestos simuladas.
  for (final (nombre, tam) in [
    ('16x9', const Size(360, 640)),
    ('18x9', const Size(360, 720)),
    ('19-5x9', const Size(390, 844)),
    ('20x9_xiaomi14', const Size(393, 873)),
    ('4x3', const Size(768, 1024)),
    ('3x2', const Size(800, 1200)),
    ('16x10', const Size(800, 1280)),
    ('h_16x9', const Size(640, 360)),
    ('h_18x9', const Size(720, 360)),
    ('h_20x9', const Size(873, 393)),
    ('h_4x3', const Size(1024, 768)),
    ('h_3x2_pad6s', const Size(1200, 800)),
    ('h_16x10', const Size(1280, 800)),
  ]) {
    testWidgets('portada $nombre', (t) async {
      await tamanoPrueba(t, tam);
      t.view.padding = FakeViewPadding(top: 24, bottom: tam.height > tam.width ? 16 : 0);
      addTearDown(t.view.resetPadding);
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      await servicioDietasPrueba(perfiles, planes).generar(noviembre2026());
      await t.pumpWidget(appPrueba(perfil: perfiles, planes: planes));
      await t.runAsync(() async {
        final ctx = t.element(find.byType(Scaffold).first);
        final opcionales = [
          ...recursosPortada,
          'assets/barra/inicio.png',
          for (final carpeta in Carpeta.values)
            'assets/barra/${carpeta.name}.png',
        ];
        for (final asset in opcionales) {
          // No precargar recursos opcionales sin archivo físico: Flutter
          // reporta la excepción al binding aunque se capture el Future.
          try {
            final datos = await rootBundle.load(asset);
            if (datos.lengthInBytes == 0) continue;
          } on Object {
            continue;
          }
          await precacheImage(AssetImage(asset), ctx);
        }
      });
      await t.pumpAndSettle();
      await _captura(t, 'portada_$nombre');
    });
  }

  // PERFIL y AJUSTES en móvil Android, móvil con muesca (áreas seguras como
  // en iPhone) y tableta en vertical y horizontal.
  for (final (nombre, tam, arriba, abajo) in [
    ('movil', const Size(393, 873), 24.0, 16.0),
    ('muesca', const Size(393, 852), 59.0, 34.0),
    ('tableta_v', const Size(800, 1280), 24.0, 16.0),
    ('tableta_h', const Size(1280, 800), 24.0, 0.0),
    ('movil_h', const Size(873, 393), 24.0, 0.0),
  ]) {
    testWidgets('interiores $nombre', (t) async {
      await tamanoPrueba(t, tam);
      t.view.padding = FakeViewPadding(top: arriba, bottom: abajo);
      addTearDown(t.view.resetPadding);
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      await servicioDietasPrueba(perfiles, planes).generar(noviembre2026());
      await t.pumpWidget(appPrueba(perfil: perfiles, planes: planes));
      await t.runAsync(() async {
        final ctx = t.element(find.byType(Scaffold).first);
        final opcionales = [
          'assets/portada/perfil_holograma.png',
          'assets/portada/ajustes_engranaje.png',
          'assets/portada/ajustes_holograma.png',
          for (final carpeta in Carpeta.values)
            'assets/barra/${carpeta.name}.png',
        ];
        for (final asset in opcionales) {
          // pubspec puede declarar carpetas completas y listar rutas que no
          // tienen archivo físico; precacheImage reporta esos opcionales al
          // binding como error aunque el Future se capture.
          try {
            final datos = await rootBundle.load(asset);
            if (datos.lengthInBytes == 0) continue;
          } on Object {
            continue;
          }
          await precacheImage(AssetImage(asset), ctx);
        }
      });
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('portada_perfil')));
      await t.pumpAndSettle();
      await _captura(t, 'interior_${nombre}_perfil');
      await t.tap(find.byKey(const Key('boton_ajustes')));
      await t.pumpAndSettle();
      await _captura(t, 'interior_${nombre}_ajustes');
      for (final k in ['seccion_copias', 'integracion_health_connect', 'aviso_comidas']) {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pumpAndSettle();
        await _captura(t, 'interior_${nombre}_ajustes_$k');
      }
    });
  }
}

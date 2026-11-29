// Capturas visuales de las pantallas para revisión de diseño. Se ejecuta en
// CI con `flutter test capturas --update-goldens`; las imágenes se publican
// en la rama ci-status (carpeta capturas/). No forma parte de las pruebas.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/icono_carpeta.dart';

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
          'assets/portada/fondo_arriba.jpg',
          'assets/portada/fondo_medio.jpg',
          'assets/portada/fondo_suelo.jpg',
          'assets/portada/fondo_lados.jpg',
          'assets/portada/d_planta_izq.png',
          'assets/portada/d_planta_der.png',
          'assets/portada/d_lampara_izq.png',
          'assets/portada/d_lampara_der.png',
          'assets/portada/p_pedestal.png',
          for (final n in ['perfil', 'informes', 'suplementacion', 'dietaActual', 'misDietas', 'compra', 'evolucion'])
            for (final parte in ['m_${n}_sup', 'm_${n}_med', 'm_${n}_inf', 'c_$n']) 'assets/portada/$parte.png',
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
        await t.dragUntilVisible(k, find.byType(ListView).first, const Offset(0, -250));
  await t.ensureVisible(k);
        await t.pumpAndSettle();
        await t.tap(k);
        await _captura(t, '${nombre}_${c.index + 1}_${c.name}');
      }
    });
  }
}

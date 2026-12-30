import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';
import 'package:nutriapp/presentation/widgets/iconos_barra.dart';

import '../apoyo.dart';

void main() {
  for (final (nombre, tam) in [
    ('móvil vertical', const Size(393, 873)),
    ('móvil horizontal', const Size(873, 393)),
    ('tableta vertical', const Size(800, 1280)),
    ('tableta horizontal', const Size(1280, 800)),
    ('móvil estrecho', const Size(320, 640)),
  ]) {
    testWidgets(
      'barra inferior ($nombre): icono colorido propio, etiqueta, destino y área táctil',
      (t) async {
        await tamanoPrueba(t, tam);
        final pulsadas = <Carpeta>[];
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: BarraInferior(
                activa: Carpeta.perfil,
                alSeleccionar: pulsadas.add,
              ),
            ),
          ),
        );
        final accesos = [...Carpeta.barraIzquierda, ...Carpeta.barraDerecha];
        // UX-06: siete apartados en la barra (compra incluida).
        expect(accesos.length, 7);
        expect(accesos, contains(Carpeta.compra));
        for (final c in accesos) {
          expect(find.byKey(Key('icono_barra_${c.name}')), findsOneWidget);
          final icono = t.widget<IconoBarraColor>(
            find.descendant(
              of: find.byKey(Key('barra_${c.name}')),
              matching: find.byType(IconoBarraColor),
            ),
          );
          expect(
            icono.carpeta,
            c,
            reason: 'cada acceso dibuja el icono de su carpeta',
          );
          final caja = t.getSize(find.byKey(Key('barra_${c.name}')));
          // RA3-UX-07: objetivo táctil ≥48 dp en ambas dimensiones
          // (antes 44 de alto y ancho libre: en 320 dp eran 40 dp).
          expect(caja.height, greaterThanOrEqualTo(48),
              reason: 'área táctil suficiente');
          expect(caja.width, greaterThanOrEqualTo(48),
              reason: 'ancho táctil suficiente');
          await t.ensureVisible(find.byKey(Key('barra_${c.name}')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key('barra_${c.name}')));
          await t.pump();
        }
        expect(find.byKey(const Key('icono_barra_inicio')), findsOneWidget);
        await t.ensureVisible(find.byKey(const Key('barra_inicio')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('barra_inicio')));
        await t.pump();
        expect(
            pulsadas,
            [
              ...accesos,
              Carpeta.inicio,
            ],
            reason: 'cada acceso abre su carpeta, sin dobles toques');
        expect(t.takeException(), isNull);
      },
    );
  }
}

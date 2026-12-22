// Portada interactiva: selector de vista (limpia / interactiva con
// resúmenes), vista rápida de cada sección con acciones rápidas, volver a la
// portada y abrir el apartado.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/presentation/pantallas/inicio.dart';

import '../apoyo.dart';

void main() {
  testWidgets('selector de vista, resúmenes y vista rápida', (t) async {
    await tamanoPrueba(t, const Size(800, 1280));
    addTearDown(() => vistaInteractivaPortada.value = false);
    await t.pumpWidget(appPrueba());
    await t.pumpAndSettle();

    // Portada limpia: sin resúmenes.
    expect(find.text(resumenesPortada.values.first), findsNothing);

    // Vista interactiva: un resumen sobre cada carpeta.
    await t.tap(find.byKey(const Key('selector_vista')));
    await t.pumpAndSettle();
    for (final r in resumenesPortada.values) {
      expect(find.text(r), findsOneWidget, reason: r);
    }

    // En la vista interactiva, pulsar una carpeta abre su vista rápida…
    await t.tap(find.byKey(const Key('portada_dietaActual')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('vista_rapida_dietaActual')), findsOneWidget);
    expect(find.text('Generar dieta'), findsOneWidget);
    // …y se vuelve a la portada fácilmente.
    await t.tap(find.byKey(const Key('vista_rapida_volver')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('vista_rapida_dietaActual')), findsNothing);

    // Volver a la portada limpia.
    await t.tap(find.byKey(const Key('selector_vista')));
    await t.pumpAndSettle();
    expect(find.text(resumenesPortada.values.first), findsNothing);

    // Pulsación larga: vista rápida también en la portada limpia; «Abrir
    // apartado» entra en la sección.
    await t.longPress(find.byKey(const Key('portada_perfil')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('vista_rapida_perfil')), findsOneWidget);
    await t.tap(find.byKey(const Key('vista_rapida_abrir')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('vista_rapida_perfil')), findsNothing);
    expect(
      find.byKey(const Key('portada_perfil')),
      findsNothing,
      reason: 'se abrió el apartado',
    );
  });
}

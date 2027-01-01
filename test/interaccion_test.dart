// Recorrido completo de la interfaz: cada carpeta, botón, pestaña,
// desplegable y gesto, con las pautas de accesibilidad de Android (zona
// táctil mínima de 48 × 48 dp y botones etiquetados).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';

import 'apoyo.dart';

Future<void> _pautas(WidgetTester t, String donde) async {
  await t.pumpAndSettle();
  final h = t.ensureSemantics();
  await expectLater(
    t,
    meetsGuideline(androidTapTargetGuideline),
    reason: donde,
  );
  await expectLater(
    t,
    meetsGuideline(labeledTapTargetGuideline),
    reason: donde,
  );
  h.dispose();
}

Future<void> _irA(WidgetTester t, Carpeta c) async {
  await t.tap(find.byKey(const Key('boton_inicio')));
  await t.pumpAndSettle();
  final k = find.byKey(Key('portada_${c.name}'));
  await t.dragUntilVisible(
    k,
    find.byType(ListView).first,
    const Offset(0, -250),
  );
  await t.ensureVisible(k);
  await t.pumpAndSettle();
  await t.tap(k);
  await t.pumpAndSettle();
}

void main() {
  for (final (nombre, tam) in [
    ('móvil', const Size(390, 844)),
    ('tableta', const Size(1194, 834)),
  ]) {
    testWidgets('recorrido completo en $nombre', (t) async {
      final original = FlutterError.onError;
      FlutterError.onError = (d) {
        // ignore: avoid_print
        print('DETALLE_ERROR ${d.toString().replaceAll('\n', ' | ')}');
        original?.call(d);
      };
      addTearDown(() => FlutterError.onError = original);
      await tamanoPrueba(t, tam);
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      await servicioDietasPrueba(perfiles, planes).generar(noviembre2026());
      await t.pumpWidget(appPrueba(perfil: perfiles, planes: planes));
      await _pautas(t, 'portada');
      expect(find.byKey(const Key('estado_dieta_vigente')), findsOneWidget);

      // Todas las carpetas desde la portada, con su cabecera y botón Atrás.
      for (final c in [
        Carpeta.perfil,
        Carpeta.informes,
        Carpeta.dietaActual,
        Carpeta.misDietas,
        Carpeta.suplementacion,
        Carpeta.evolucion,
        Carpeta.compra,
      ]) {
        await _irA(t, c);
        // UX-23: título visible en líneas y completo por semántica.
        expect(
          find.bySemanticsLabel(c.titulo),
          findsWidgets,
          reason: c.name,
        );
        expect(find.byKey(const Key('boton_atras')), findsOneWidget);
        expect(t.takeException(), isNull, reason: c.name);
        await _pautas(t, c.name);
        await t.tap(find.byKey(const Key('boton_atras')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('titulo_mes_portada')),
          findsOneWidget,
          reason: 'Atrás desde ${c.name}',
        );
      }

      // Barra inferior: cada acceso y el menú Más.
      for (final k in [
        'barra_perfil',
        'barra_informes',
        'barra_suplementacion',
        'barra_misDietas',
        'barra_evolucion',
      ]) {
        await t.tap(find.byKey(Key(k)));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('boton_atras')), findsOneWidget, reason: k);
      }
      await t.tap(find.byKey(const Key('barra_dietaActual')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('cabecera_dietaActual')), findsOneWidget);
      // La barra inferior solo tiene 4 accesos y ningún botón «Más».
      expect(find.byKey(const Key('barra_mas')), findsNothing);
      expect(find.text('Más'), findsNothing);

      // DIETA ACTUAL: cada opción de cada comida y la hoja de sustitución.
      await _irA(t, Carpeta.dietaActual);
      final chips = find.byType(ChoiceChip);
      final n = chips.evaluate().length;
      expect(n, greaterThanOrEqualTo(20));
      for (var i = 0; i < n; i++) {
        final chip = chips.at(i);
        await t.ensureVisible(chip);
        await t.pumpAndSettle();
        await t.tap(chip);
        await t.pump();
        expect(
          t.widget<ChoiceChip>(chips.at(i)).selected,
          isTrue,
          reason: 'opción $i',
        );
      }
      await t.pumpAndSettle();
      final sustituir = find.byKey(const Key('sustituir_desayuno_0'));
      await t.ensureVisible(sustituir);
      await t.pumpAndSettle();
      await t.tap(sustituir);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('hoja_sustitucion')), findsOneWidget);
      await _pautas(t, 'hoja de sustitución');
      // Se cierra deslizando el asa hacia abajo, sin crear versión nueva.
      await t.flingFrom(
        t.getTopLeft(find.byKey(const Key('hoja_sustitucion'))) +
            const Offset(150, -22),
        const Offset(0, 600),
        1500,
      );
      await t.pumpAndSettle();
      if (find.byKey(const Key('hoja_sustitucion')).evaluate().isNotEmpty) {
        // Alternativa del usuario: pulsar fuera de la hoja.
        await t.tapAt(const Offset(20, 20));
        await t.pumpAndSettle();
      }
      expect(find.byKey(const Key('hoja_sustitucion')), findsNothing);
      expect((await planes.listar()).length, 1);

      // PERFIL: las cuatro pestañas y el desplegable de sexo.
      await _irA(t, Carpeta.perfil);
      for (final p in [
        'CUESTIONARIO IA',
        'DOCUMENTOS',
        'OBJETIVOS',
        'PREFERENCIAS',
        'OBSERVACIONES',
        'DATOS GENERALES',
      ]) {
        await t.ensureVisible(find.text(p));
        await t.pumpAndSettle();
        await t.tap(find.text(p));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: p);
        await _pautas(t, 'perfil $p');
      }
      await t.tap(find.byKey(const Key('campo_sexo')));
      await t.pumpAndSettle();
      await t.tap(find.text('Mujer').last);
      await t.pumpAndSettle();
      // Se guarda solo (sin pulsar «Guardar»).
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(find.text('Guardado en este dispositivo'), findsNothing);

      // Buscador de la portada → análisis de salud.
      await t.tap(find.byKey(const Key('boton_inicio')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('boton_buscar_alimentos')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('boton_buscar_alimentos')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('campo_buscar_alimento')),
        'lentejas',
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Lentejas cocidas'));
      await t.pumpAndSettle();
      expect(
        find.text('Recomendable: alto contenido de fibra (7,9 g/100 g).'),
        findsOneWidget,
      );
      await _pautas(t, 'ficha de alimento');
      expect(t.takeException(), isNull);
    });
  }
}

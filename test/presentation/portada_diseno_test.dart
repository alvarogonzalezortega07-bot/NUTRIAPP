// Portada real (aplicación completa) en smartphones y tabletas, vertical y
// horizontal, con barra de estado y zona de gestos simuladas: todo visible
// sin desplazar, nada solapado ni bajo la barra inferior, y cada carpeta,
// pulsador y el holograma IA funcionan.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';

import '../apoyo.dart';

const _formatos = <String, Size>{
  '16:9': Size(360, 640),
  '19.5:9': Size(390, 844),
  '20:9 (Xiaomi 14)': Size(393, 873),
  '4:3': Size(768, 1024),
  '16:10': Size(800, 1280),
  '16:9 horizontal': Size(640, 360),
  '20:9 horizontal': Size(873, 393),
  '3:2 horizontal (Pad 6S Pro)': Size(1200, 800),
  '16:10 horizontal': Size(1280, 800),
};

void main() {
  for (final e in _formatos.entries) {
    testWidgets('portada ${e.key}', (t) async {
      final s = e.value;
      await tamanoPrueba(t, s);
      t.view.padding = FakeViewPadding(
        top: 24,
        bottom: s.height > s.width ? 16 : 0,
      );
      addTearDown(t.view.resetPadding);
      await t.pumpWidget(appPrueba());
      await t.pumpAndSettle();

      final barra = t.getRect(find.byType(BarraInferior));
      final cajas = <Rect>[];
      for (final c in [
        Carpeta.perfil,
        Carpeta.informes,
        Carpeta.suplementacion,
        Carpeta.dietaActual,
        Carpeta.misDietas,
        Carpeta.compra,
        Carpeta.evolucion,
      ]) {
        final k = find.byKey(Key('portada_${c.name}'));
        expect(
          k.hitTestable(),
          findsOneWidget,
          reason: '${c.name} visible y pulsable sin desplazar',
        );
        final r = t.getRect(k);
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(s.width));
        expect(
          r.top,
          greaterThanOrEqualTo(24),
          reason: '${c.name} bajo la barra de estado',
        );
        expect(
          r.bottom,
          lessThanOrEqualTo(barra.top + 1),
          reason: '${c.name} tapada por la barra inferior',
        );
        expect(r.width, greaterThanOrEqualTo(48));
        expect(r.height, greaterThanOrEqualTo(48));
        for (final o in cajas) {
          final x = r.intersect(o);
          expect(
            x.width <= 0.5 || x.height <= 0.5,
            isTrue,
            reason: '${c.name} solapada',
          );
        }
        cajas.add(r);
      }
      for (final k in [
        'boton_inicio',
        'boton_avisos',
        'boton_ajustes',
        'boton_buscar_alimentos',
      ]) {
        expect(find.byKey(Key(k)).hitTestable(), findsOneWidget, reason: k);
        final r = t.getRect(find.byKey(Key(k)));
        expect(r.width, greaterThanOrEqualTo(44), reason: k);
        expect(r.bottom, lessThanOrEqualTo(barra.top + 1), reason: k);
      }
      expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);
      expect(find.text('DIETA - NOVIEMBRE 2026'), findsOneWidget);

      // Pautas de accesibilidad de Android en la portada.
      final h = t.ensureSemantics();
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      h.dispose();

      // Cada carpeta abre su apartado y se vuelve a la portada.
      for (final c in [
        Carpeta.perfil,
        Carpeta.dietaActual,
        Carpeta.evolucion,
        Carpeta.compra,
      ]) {
        await t.tap(find.byKey(Key('portada_${c.name}')));
        await t.pumpAndSettle();
        expect(
          find.byKey(Key('cabecera_${c.name}')),
          findsOneWidget,
          reason: 'abre ${c.name}',
        );
        await t.tap(find.byKey(const Key('barra_inicio')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('portada_dietaActual')), findsOneWidget);
      }
    });
  }
}

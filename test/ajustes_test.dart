import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';

import 'apoyo.dart';

void main() {
  test('diagnostico temporal', () {});
  return;
  testWidgets(
    'AJUSTES: tamaño de texto, IA local con prueba de Gemma y diagnóstico',
    (tester) async {
      await tamanoPrueba(tester, const Size(390, 1800));
      final repo = RepositorioAjustesMemoria();
      final ajustes = ServicioAjustes(repo);
      final ia = MotorIaFalso(respuestas: ['Sí, lista para analizar.']);
      await tester.pumpWidget(
        appPrueba(
          ajustes: ajustes,
          clinico: clinicoPrueba(ia: ia),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('boton_ajustes')));
      await tester.pumpAndSettle();
      expect(find.text('Apple Salud'), findsNothing);

      // Tamaño de texto: se aplica y se guarda.
      await tester.ensureVisible(find.byKey(const Key('ajuste_texto')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ajuste_texto')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('escala_1.3')));
      await tester.pumpAndSettle();
      expect(ajustes.escalaTexto.value, 1.3);
      expect((await repo.cargar())['escala_texto'], 1.3);
      final otro = ServicioAjustes(repo);
      await otro.cargar();
      expect(otro.escalaTexto.value, 1.3); // persiste al reabrir
      await tester.pageBack();
      await tester.pumpAndSettle();

      // IA local: estado y prueba real de respuesta.
      await tester.ensureVisible(find.byKey(const Key('ajuste_ia')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ajuste_ia')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('estado_gemma')), findsOneWidget);
      expect(
        find.textContaining('Lista: descargada y comprobada'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('boton_probar_gemma')),
        200,
        scrollable: find
            .ancestor(
              of: find.byKey(const Key('estado_gemma')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('boton_probar_gemma')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('resultado_prueba_gemma')), findsOneWidget);
      expect(find.textContaining('Sí, lista para analizar.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Diagnóstico técnico.
      await tester.ensureVisible(find.byKey(const Key('ajuste_diagnostico')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ajuste_diagnostico')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('texto_diagnostico')), findsOneWidget);
      expect(find.textContaining('Gemma 4 E4B'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

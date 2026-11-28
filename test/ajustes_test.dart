import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';

import 'apoyo.dart';

void main() {
  test('el aspecto persiste y conserva otros ajustes guardados', () async {
    final repositorio = RepositorioAjustesMemoria();
    await repositorio.guardar({'preferencia_anterior': 'conservar'});
    final servicio = ServicioAjustes(repositorio);
    final visual = aspectoInicial.copiar(
      modo: ModoVisual.nocturno,
      intensidad: .35,
      resplandor: false,
      animaciones: false,
      altoContraste: true,
    );
    await Future.wait([
      servicio.cambiarAspecto(visual),
      servicio.cambiarEscala(1.3),
    ]);
    final recargado = ServicioAjustes(repositorio);
    await recargado.cargar();
    expect(recargado.aspecto.value, visual);
    expect(recargado.escalaTexto.value, 1.3);
    expect((await repositorio.cargar())['preferencia_anterior'], 'conservar');
  });

  testWidgets(
      'AJUSTES: tamaño de texto, IA local con prueba de Gemma y diagnóstico',
      (tester) async {
    await tamanoPrueba(tester, const Size(390, 1800));
    final repo = RepositorioAjustesMemoria();
    final ajustes = ServicioAjustes(repo);
    final ia = MotorIaFalso(respuestas: ['Sí, lista para analizar.']);
    await tester.pumpWidget(
        appPrueba(ajustes: ajustes, clinico: clinicoPrueba(ia: ia)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_ajustes')));
    await tester.pumpAndSettle();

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
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();

    // IA local: estado y prueba real de respuesta.
    await tester.ensureVisible(find.byKey(const Key('ajuste_ia')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ajuste_ia')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('estado_gemma')), findsOneWidget);
    expect(find.text('Lista y cargada para analizar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('boton_probar_gemma')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resultado_prueba_gemma')), findsOneWidget);
    expect(find.textContaining('Sí, lista para analizar.'), findsOneWidget);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();

    // Diagnóstico técnico.
    await tester.ensureVisible(find.byKey(const Key('ajuste_diagnostico')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ajuste_diagnostico')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('texto_diagnostico')), findsOneWidget);
    expect(find.textContaining('Gemma 4 E4B'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

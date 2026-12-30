/// QA-16: golden versionado y comparado en CI (sin --update-goldens).
/// Widget determinista sin texto ni fuentes: formas y colores de marca.
/// Si el diseño cambia a propósito, regenerar con
/// `flutter test --update-goldens test/presentation/golden_fase6d_test.dart`
/// y revisar el PNG en el PR.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';

void main() {
  testWidgets('QA-16 golden de marca comparado', (tester) async {
    tester.view.physicalSize = const Size(240, 160);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFF021A33),
          body: Center(
            child: Container(
              width: 160,
              height: 96,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B3D66), Color(0xFF128091)],
                ),
                border: Border.all(color: const Color(0xFF8CE8FF), width: 3),
              ),
              child: const Center(
                child: Icon(Icons.restaurant_menu,
                    color: Color(0xFFDDF8FF), size: 48),
              ),
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/marca_qa16.png'),
    );
  });

  // QA2-01: golden de UI real (barra inferior completa con píldora
  // INICIO), no solo formas sintéticas. Regenerar a propósito con
  // --update-goldens y revisar el PNG.
  testWidgets('QA2-01 golden de la barra inferior real', (tester) async {
    tester.view.physicalSize = const Size(390, 160);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFF061B3B),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: BarraInferior(
              activa: Carpeta.inicio,
              alSeleccionar: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/barra_inferior_qa2.png'),
    );
  });
}

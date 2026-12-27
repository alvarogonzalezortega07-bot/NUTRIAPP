/// QA-16: golden versionado y comparado en CI (sin --update-goldens).
/// Widget determinista sin texto ni fuentes: formas y colores de marca.
/// Si el diseño cambia a propósito, regenerar con
/// `flutter test --update-goldens test/presentation/golden_fase6d_test.dart`
/// y revisar el PNG en el PR.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
}

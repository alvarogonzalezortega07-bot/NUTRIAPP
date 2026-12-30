import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/presentation/widgets/insignia_ia.dart';

import '../apoyo.dart';

void main() {
  testWidgets('interfaz limpia: sin insignia antes de la inferencia de humo', (
    tester,
  ) async {
    // Archivo verificado, humo pendiente: no puede mostrarse como lista.
    final servicio = clinicoPrueba(ia: _MotorDisponible());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: InsigniaIa(servicio: servicio)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.textContaining('IA ✓'), findsNothing);
    expect(find.textContaining('IA …'), findsNothing);
  });

  testWidgets('interfaz limpia: sin insignia permanente con IA lista', (
    tester,
  ) async {
    final servicio = clinicoPrueba(ia: MotorIaFalso(lista: true));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: InsigniaIa(servicio: servicio)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.textContaining('IA ✓'), findsNothing);
    expect(find.byType(InsigniaIa), findsOneWidget);
  });
}

class _MotorDisponible extends MotorIaFalso {
  _MotorDisponible() : super(lista: false);

  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.disponible, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);
}

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';
import 'package:nutriapp/presentation/widgets/comentario_ia.dart';

void main() {
  testWidgets('navegar a una pantalla no activa Gemma; la consulta requiere toque',
      (tester) async {
    final motor = _MotorContador();
    final servicio = ServicioAsistente(
      ia: motor,
      cache: CacheAsistenteMemoria(),
    );

    await tester.pumpWidget(MaterialApp(
      home: AmbitoAsistente(
        servicio: servicio,
        child: const Scaffold(
          body: ComentarioIa(clave: 'evolucion_prueba', instruccion: 'Resume estos datos'),
        ),
      ),
    ));
    await tester.pump();

    expect(motor.consultasInfo, 0);
    expect(motor.inferencias, 0);
    expect(find.byKey(const Key('consultar_ia_evolucion_prueba')), findsOneWidget);

    await tester.tap(find.byKey(const Key('consultar_ia_evolucion_prueba')));
    await tester.pumpAndSettle();

    expect(motor.consultasInfo, 1);
    expect(motor.inferencias, 1);
    expect(find.text('Comentario generado'), findsOneWidget);
  });
}

class _MotorContador implements MotorAnalisis {
  int consultasInfo = 0;
  int inferencias = 0;

  @override
  Future<InfoIa> info() async {
    consultasInfo++;
    return const InfoIa(EstadoIa.disponible);
  }

  @override
  Stream<int> instalar() => const Stream.empty();

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion) async =>
      'Comentario generado';

  @override
  Future<String> redactar(String instruccion) async {
    inferencias++;
    return 'Comentario generado';
  }

  @override
  Future<void> precalentar() async {}
}

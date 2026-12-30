import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';
import 'package:nutriapp/presentation/widgets/comentario_ia.dart';

void main() {
  testWidgets(
    'navegar a una pantalla no activa Gemma; la consulta requiere toque',
    (tester) async {
      final motor = _MotorContador();
      final servicio = ServicioAsistente(
        ia: motor,
        cache: CacheAsistenteMemoria(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AmbitoAsistente(
            servicio: servicio,
            child: const Scaffold(
              body: ComentarioIa(
                clave: 'evolucion_prueba',
                instruccion: 'Resume estos datos',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(motor.consultasInfo, 0);
      expect(motor.inferencias, 0);
      expect(
        find.byKey(const Key('consultar_ia_evolucion_prueba')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('consultar_ia_evolucion_prueba')));
      await tester.pumpAndSettle();

      expect(motor.consultasInfo, 1);
      expect(motor.inferencias, 1);
      expect(find.text('Comentario generado'), findsOneWidget);
    },
  );

  testWidgets('un fallo de Gemma ofrece reintentar sin mantenerla activa', (
    tester,
  ) async {
    final motor = _MotorContador()..fallarPrimeraInferencia = true;
    final servicio = ServicioAsistente(
      ia: motor,
      cache: CacheAsistenteMemoria(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AmbitoAsistente(
          servicio: servicio,
          child: const Scaffold(
            body: ComentarioIa(
              clave: 'dieta_prueba',
              instruccion: 'Resume estos datos',
            ),
          ),
        ),
      ),
    );
    expect(motor.inferencias, 0);

    await tester.tap(find.byKey(const Key('consultar_ia_dieta_prueba')));
    await tester.pumpAndSettle();
    expect(find.text('La IA local no está disponible ahora.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(motor.inferencias, 1);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Comentario generado'), findsOneWidget);
    expect(motor.inferencias, 2);
    expect(motor.consultasInfo, 2);
  });
}

class _MotorContador implements MotorAnalisis {
  int consultasInfo = 0;
  int inferencias = 0;
  bool fallarPrimeraInferencia = false;

  @override
  Future<InfoIa> info() async {
    consultasInfo++;
    return const InfoIa(EstadoIa.lista);
  }

  @override
  Stream<int> instalar() => const Stream.empty();

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      'Comentario generado';

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    inferencias++;
    if (fallarPrimeraInferencia && inferencias == 1) {
      throw StateError('Fallo temporal de inferencia');
    }
    return 'Comentario generado';
  }

  @override
  Future<void> precalentar() async {}

  @override
  Future<void> precargar() async {}

  @override
  Future<void> pausarDescarga() async {}

  @override
  Future<void> reanudarDescarga() async {}

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}

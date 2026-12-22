import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/gemma/proteccion_recursos.dart';
import 'package:nutriapp/ai/motor_analisis.dart';

void main() {
  test('batería crítica y poca RAM pausan nuevas inferencias', () async {
    const critica = EstadoRecursos(
      bateria: 8,
      cargando: false,
      ramDisponibleMb: 2048,
      ramBaja: false,
    );
    const ram = EstadoRecursos(
      bateria: 80,
      cargando: false,
      ramDisponibleMb: 200,
      ramBaja: true,
    );
    const ok = EstadoRecursos(
      bateria: 80,
      cargando: false,
      ramDisponibleMb: 2048,
      ramBaja: false,
    );
    expect(critica.bateriaCritica, isTrue);
    expect(ram.memoriaInsuficiente, isTrue);
    expect(ok.motivoPausa, isNull);

    final control = ProteccionRecursos(leer: () async => critica);
    await expectLater(
      control.comprobarAntesDeInferir(),
      throwsA(isA<AnalisisPausadoPorRecursos>()),
    );
  });

  test('si carga, la batería baja no bloquea', () {
    const e = EstadoRecursos(
      bateria: 5,
      cargando: true,
      ramDisponibleMb: 2048,
      ramBaja: false,
    );
    expect(e.bateriaCritica, isFalse);
  });
}

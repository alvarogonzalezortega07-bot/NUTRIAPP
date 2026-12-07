import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/gemma/proteccion_termica.dart';
import 'package:nutriapp/ai/motor_analisis.dart';

void main() {
  test('estado normal permite inferencia y no activa parada térmica', () {
    const estado = EstadoTermico(estado: 0, headroom: 0.4);
    expect(estado.posponerNuevaInferencia, isFalse);
    expect(estado.detenerInferencia, isFalse);
  });

  test('estado moderado pausa nuevas inferencias y severo detiene la activa', () {
    const moderado = EstadoTermico(estado: 2, headroom: 0.7);
    const severo = EstadoTermico(estado: 3, headroom: 0.99);
    expect(moderado.posponerNuevaInferencia, isTrue);
    expect(moderado.detenerInferencia, isFalse);
    expect(severo.detenerInferencia, isTrue);
  });

  test('headroom cercano al límite activa pausa aunque el estado no cambie', () {
    const estado = EstadoTermico(estado: 0, headroom: 0.92);
    expect(estado.posponerNuevaInferencia, isTrue);
    expect(estado.detenerInferencia, isFalse);
  });

  test('si el dispositivo no enfría, termina en pausa recuperable tras 30 s', () async {
    var esperas = 0;
    final control = ProteccionTermica(
      leer: () async => const EstadoTermico(estado: 2),
      esperar: (_) async {
        esperas++;
      },
    );

    await expectLater(control.comprobarAntesDeInferir(), throwsA(isA<AnalisisPausadoPorTemperatura>()));
    expect(esperas, 3);
  });
}

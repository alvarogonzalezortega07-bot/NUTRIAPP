import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/gemma/proteccion_termica.dart';
import 'package:nutriapp/ai/motor_analisis.dart';

void main() {
  test('estado normal permite inferencia y no activa parada térmica', () {
    const estado = EstadoTermico(estado: 0, headroom: 0.4);
    expect(estado.posponerNuevaInferencia, isFalse);
    expect(estado.detenerInferencia, isFalse);
  });

  test(
    'estado moderado pausa nuevas inferencias y severo detiene la activa',
    () {
      const moderado = EstadoTermico(estado: 2, headroom: 0.7);
      const severo = EstadoTermico(estado: 3, headroom: 0.99);
      expect(moderado.posponerNuevaInferencia, isTrue);
      expect(moderado.detenerInferencia, isFalse);
      expect(severo.detenerInferencia, isTrue);
    },
  );

  test(
    'headroom cercano al límite activa pausa aunque el estado no cambie',
    () {
      const estado = EstadoTermico(estado: 0, headroom: 0.92);
      expect(estado.posponerNuevaInferencia, isTrue);
      expect(estado.detenerInferencia, isFalse);
    },
  );

  test(
    'si el dispositivo no enfría, termina en pausa recuperable tras 30 s',
    () async {
      var esperas = 0;
      final control = ProteccionTermica(
        leer: () async => const EstadoTermico(estado: 2),
        esperar: (_) async {
          esperas++;
        },
      );

      await expectLater(
        control.comprobarAntesDeInferir(),
        throwsA(isA<AnalisisPausadoPorTemperatura>()),
      );
      expect(esperas, 3);
    },
  );

  test(
    'tras enfriar a NONE/LIGHT se reanuda sin lanzar pausa térmica',
    () async {
      var lecturas = 0;
      final control = ProteccionTermica(
        leer: () async {
          lecturas++;
          if (lecturas == 1) return const EstadoTermico(estado: 2);
          return const EstadoTermico(estado: 0, headroom: 0.2);
        },
        esperar: (_) async {},
      );
      await control.comprobarAntesDeInferir();
      expect(lecturas, greaterThanOrEqualTo(2));
    },
  );

  test('LIGHT (estado 1) no pospone ni detiene la inferencia', () {
    const light = EstadoTermico(estado: 1, headroom: 0.5);
    expect(light.posponerNuevaInferencia, isFalse);
    expect(light.detenerInferencia, isFalse);
  });

  test('el vigilante térmico se cancela y no deja un timer vivo', () async {
    final control = ProteccionTermica(
      leer: () async => const EstadoTermico(estado: 0),
    );
    var disparos = 0;
    final t = control.vigilar(() async => disparos++);
    expect(t.isActive, isTrue);
    t.cancel();
    expect(t.isActive, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(disparos, 0);
  });

  test('consultas concurrentes comparten una lectura térmica', () async {
    final lectura = Completer<EstadoTermico?>();
    var llamadas = 0;
    final control = ProteccionTermica(
      leer: () {
        llamadas++;
        return lectura.future;
      },
    );

    final a = control.comprobarAntesDeInferir();
    final b = control.comprobarAntesDeInferir();
    await Future<void>.delayed(Duration.zero);
    expect(llamadas, 1);
    lectura.complete(const EstadoTermico(estado: 0, headroom: 0.3));
    await Future.wait([a, b]);
    expect(llamadas, 1);
  });
}

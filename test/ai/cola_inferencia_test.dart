import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/cola_inferencia.dart';
import 'package:nutriapp/ai/prioridad_inferencia.dart';

void main() {
  test('nunca hay más de una inferencia concurrente', () async {
    final cola = ColaInferencia();
    var vivas = 0;
    var maxVivas = 0;
    Future<int> trabajo(int i) => cola.ejecutar(() async {
          vivas++;
          if (vivas > maxVivas) maxVivas = vivas;
          await Future<void>.delayed(const Duration(milliseconds: 8));
          vivas--;
          return i;
        });

    final resultados = await Future.wait([
      for (var i = 0; i < 24; i++) trabajo(i),
    ]);
    expect(resultados, [for (var i = 0; i < 24; i++) i]);
    expect(maxVivas, 1);
    expect(cola.maxConcurrente, 1);
    expect(cola.enCurso, 0);
  });

  test(
    '20 peticiones mixtas: la interactiva adelanta al fondo aún no iniciado',
    () async {
      final cola = ColaInferencia();
      final orden = <String>[];
      final primeraFondo = Completer<void>();
      final arrancoFondo = Completer<void>();

      final fondoLargo = ZonaInferencia.fondo(
        () => cola.ejecutar(() async {
          orden.add('fondo-1');
          arrancoFondo.complete();
          await primeraFondo.future;
          return 'f1';
        }),
      );
      await arrancoFondo.future;

      final fondos = <Future<String>>[
        for (var i = 2; i <= 12; i++)
          ZonaInferencia.fondo(
            () => cola.ejecutar(() async {
              orden.add('fondo-$i');
              return 'f$i';
            }),
          ),
      ];
      final interactivas = <Future<String>>[
        for (var i = 1; i <= 8; i++)
          cola.ejecutar(() async {
            orden.add('ui-$i');
            return 'u$i';
          }),
      ];

      primeraFondo.complete();
      await Future.wait([fondoLargo, ...fondos, ...interactivas]);

      expect(cola.maxConcurrente, 1);
      expect(orden.first, 'fondo-1');
      final primerUi = orden.indexWhere((e) => e.startsWith('ui-'));
      final ultimoFondoTrasUi =
          orden.lastIndexWhere((e) => e.startsWith('fondo-'));
      expect(primerUi, greaterThan(0));
      expect(
        primerUi,
        lessThan(ultimoFondoTrasUi),
        reason:
            'alguna petición interactiva debe ejecutarse antes de vaciar el fondo',
      );
      for (var i = 1; i <= 8; i++) {
        expect(orden, contains('ui-$i'));
      }
    },
  );

  test('cancelar el fondo completa las esperas y no bloquea lo interactivo',
      () async {
    final cola = ColaInferencia();
    final bloqueo = Completer<void>();
    final empezo = Completer<void>();

    final fondoActivo = ZonaInferencia.fondo(
      () => cola.ejecutar(() async {
        empezo.complete();
        await bloqueo.future;
        return 'activo';
      }),
    );
    await empezo.future;
    final fondoEspera = ZonaInferencia.fondo(
      () => cola.ejecutar(() async => 'no-debe'),
    );
    final ui = cola.ejecutar(() async => 'ui');

    cola.cancelarFondo();
    await expectLater(fondoEspera, throwsA(isA<InferenciaCancelada>()));
    bloqueo.complete();
    expect(await fondoActivo, 'activo');
    expect(await ui, 'ui');
    expect(cola.maxConcurrente, 1);
  });

  test('un error en una tarea no deja la cola bloqueada', () async {
    final cola = ColaInferencia();
    await expectLater(
      cola.ejecutar(() async => throw StateError('fallo')),
      throwsStateError,
    );
    expect(await cola.ejecutar(() async => 7), 7);
    expect(cola.ocupada, isFalse);
  });
}

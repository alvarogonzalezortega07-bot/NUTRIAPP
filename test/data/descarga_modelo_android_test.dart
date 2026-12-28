import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/descargas/descarga_modelo_android.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(DescargaModeloAndroid.canal, null);
  });

  test(
    'el progreso se reconstruye del servicio sin iniciar otra descarga',
    () async {
      var inicios = 0;
      messenger.setMockMethodCallHandler(DescargaModeloAndroid.canal, (
        call,
      ) async {
        if (call.method == 'iniciar') inicios++;
        return <Object?, Object?>{
          'listo': false,
          'solicitada': true,
          'bytes': 25,
          'tamano': 100,
          'verificando': false,
          'ocupado': true,
        };
      });

      final estado = await DescargaModeloAndroid.estadoActual(100);

      expect(estado?.progreso, 25);
      expect(inicios, 0);
    },
  );

  test('el sondeo termina con error si Android agota sus reintentos', () async {
    final carpeta = await Directory.systemTemp.createTemp('nutriapp-descarga-');
    addTearDown(() => carpeta.delete(recursive: true));
    messenger.setMockMethodCallHandler(DescargaModeloAndroid.canal, (
      call,
    ) async {
      if (call.method == 'iniciar') return null;
      return <Object?, Object?>{
        'listo': false,
        'solicitada': false,
        'falloFinal': true,
        'terminal': true,
        'error': 'Se agotaron los reintentos',
        'codigo': 'reintento_agotado',
        'bytes': 0,
        'tamano': 10,
      };
    });
    final descarga = DescargaModeloAndroid(
      url: 'https://example.invalid/modelo',
      destino: File('${carpeta.path}/modelo.litertlm'),
      tamano: 10,
      sha256: List.filled(64, '0').join(),
    );

    await expectLater(descarga.ejecutar((_) {}), throwsA(isA<StateError>()));
  });

  test('PERF-IA-03 listo() completa sin deadlock del single-flight', () async {
    final carpeta = await Directory.systemTemp.createTemp('nutriapp-listo-');
    addTearDown(() => carpeta.delete(recursive: true));
    final descarga = DescargaModeloAndroid(
      url: 'https://example.invalid/modelo',
      destino: File('${carpeta.path}/modelo.litertlm'),
      tamano: 10,
      sha256: List.filled(64, '0').join(),
    );
    // Regresión: whenComplete devolviendo el propio Future se esperaba
    // a sí mismo y el sondeo de descarga colgaba para siempre.
    expect(await descarga.listo().timeout(const Duration(seconds: 5)), isFalse);
    expect(await descarga.listo().timeout(const Duration(seconds: 5)), isFalse);
  });
}

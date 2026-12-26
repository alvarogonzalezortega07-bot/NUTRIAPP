import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'ai/gemma/motor_gemma.dart';
import 'app.dart';
import 'composicion.dart';
import 'data/identidad/arranque_firebase.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sin google-services.json Firebase no arranca y el modo local sigue igual.
  await ArranqueFirebase.iniciar();
  if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) {
    // Aísla la prueba del transporte de la portada, Firebase, OCR y tareas de
    // actualización. Se mantiene la misma Activity y el mismo canal Android.
    runApp(const MaterialApp(home: SizedBox.shrink()));
    Timer.run(() {
      final motor = crearMotorIa();
      debugPrint('NUTRIAPP_E2E_MODELO: descarga automática al abrir');
      motor.instalar().listen(
            (progreso) => debugPrint('NUTRIAPP_E2E_MODELO: progreso=$progreso'),
            onError: (Object error, StackTrace stack) =>
                debugPrint('NUTRIAPP_E2E_MODELO: error=$error'),
            onDone: () =>
                debugPrint('NUTRIAPP_E2E_MODELO: flujo de descarga finalizado'),
          );
    });
    return;
  }
  // UX-20: caché de imágenes acotada (128 MB): suficiente para la
  // portada sin retener 320 MB en dispositivos de 8 GB.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 128 << 20
    ..maximumSize = 200;
  final dependencias = crearDependencias();
  runApp(NutriApp(dependencias: dependencias));
}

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
  // UX-20/PERF-UI-04 + RA3-UX-12: caché de imágenes acotada a 32 MB;
  // con decodificación a tamaño de pantalla no hace falta retener más
  // memoria junto al modelo de IA local.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 32 << 20
    ..maximumSize = 80;
  final dependencias = crearDependencias();
  runApp(NutriApp(dependencias: dependencias));
}

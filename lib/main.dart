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
  // Caché de imágenes holgada: con el límite por defecto (100 MB) la portada
  // (marcos, ilustraciones y fondo en alta resolución) expulsaba imágenes y
  // las volvía a decodificar al navegar, con tirones y bloqueos.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 320 << 20
    ..maximumSize = 400;
  final dependencias = crearDependencias();
  runApp(NutriApp(dependencias: dependencias));
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'composicion.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Caché de imágenes holgada: con el límite por defecto (100 MB) la portada
  // (marcos, ilustraciones y fondo en alta resolución) expulsaba imágenes y
  // las volvía a decodificar al navegar, con tirones y bloqueos.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 320 << 20
    ..maximumSize = 400;
  final dependencias = crearDependencias();
  runApp(NutriApp(dependencias: dependencias));

  // El APK E2E solicita explícitamente Gemma para probar la descarga real.
  // Esta ruta solo se compila con NUTRIAPP_E2E_MODELO y nunca en producción.
  if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) {
    // El ensayo no debe depender de que el primer frame visual haya terminado:
    // su objetivo es medir el servicio de descarga, no la carga de la portada.
    Timer.run(() {
      debugPrint('NUTRIAPP_E2E_MODELO: solicitud de transporte iniciada');
      dependencias.clinico.ia.instalar().listen(
        (progreso) => debugPrint('NUTRIAPP_E2E_MODELO: progreso=$progreso'),
        onError: (Object error, StackTrace stack) =>
            debugPrint('NUTRIAPP_E2E_MODELO: error=$error'),
        onDone: () => debugPrint('NUTRIAPP_E2E_MODELO: flujo de descarga finalizado'),
      );
    });
  }
}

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
  runApp(NutriApp(dependencias: crearDependencias()));
}

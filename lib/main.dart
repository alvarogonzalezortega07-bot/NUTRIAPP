import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'composicion.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(NutriApp(repositorioPerfil: crearRepositorioPerfil()));
}

import 'package:material_ui/material_ui.dart';

import 'carpetas.dart';

ThemeData temaClaro() {
  final base = ColorScheme.fromSeed(
    seedColor: Carpeta.perfil.colorOscuro,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: ColoresApp.fondo,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

ThemeData temaOscuro() {
  final base = ColorScheme.fromSeed(
    seedColor: Carpeta.perfil.colorOscuro,
    brightness: Brightness.dark,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

import 'package:material_ui/material_ui.dart';

import '../../application/ajustes/servicio_ajustes.dart';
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

ThemeData temaInterior(ThemeData base, Carpeta carpeta, AspectoVisual visual) {
  final gama = ColorScheme.fromSeed(
    seedColor: carpeta.colorOscuro,
    contrastLevel: visual.altoContraste ? 1 : 0,
  );
  final papel = visual.altoContraste
      ? Colors.white
      : Color.lerp(Colors.white, carpeta.fondoInterior,
          visual.modo == ModoVisual.nocturno ? .78 : .48)!;
  final borde = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
    side: BorderSide(
        color: visual.altoContraste
            ? Colors.black
            : carpeta.colorOscuro.withValues(alpha: .2)),
  );
  return base.copyWith(
    colorScheme: gama,
    scaffoldBackgroundColor: carpeta.fondoInterior,
    cardTheme: CardThemeData(
      color: papel,
      elevation: visual.altoContraste ? 0 : 2,
      shape: borde,
    ),
    dialogTheme: DialogThemeData(backgroundColor: papel, shape: borde),
    bottomSheetTheme:
        BottomSheetThemeData(backgroundColor: papel, shape: borde),
    popupMenuTheme: PopupMenuThemeData(color: papel, shape: borde),
    dividerColor: borde.side.color,
  );
}

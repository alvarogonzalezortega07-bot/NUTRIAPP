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
    // Interiores «confort visual»: tarjetas de cristal claro con borde blanco
    // y sombra suave azulada; campos claros con borde fino.
    // Tarjetas dentro de los paneles: píldora clara con filo azul claro, como
    // los grupos de datos del diseño.
    cardTheme: CardThemeData(
      color: const Color(0xFFF2FBFF),
      elevation: 1,
      shadowColor: const Color(0x260B2A5B),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF8CC8DA)),
      ),
    ),
    // Campos y desplegables como en el diseño: píldora blanca con borde azul
    // claro, iconos y textos en azul marino.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFEFFBFF),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: const TextStyle(
        color: Color(0xFF28536A),
        fontWeight: FontWeight.w600,
      ),
      floatingLabelStyle: const TextStyle(
        color: Color(0xFF0B3A8C),
        fontWeight: FontWeight.w800,
      ),
      prefixIconColor: const Color(0xFF0E4FB8),
      suffixIconColor: const Color(0xFF092A43),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF8CC8DA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF17DFFF), width: 2),
      ),
    ),
    // Interruptores verdes como en el diseño.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? const Color(0xFF17C943)
            : const Color(0xFFB4C6D6),
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? const Color(0xFF11A836)
            : const Color(0xFF93A9BD),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: Color(0xFF17DFFF),
      inactiveTrackColor: Color(0xFF0D3A5A),
      thumbColor: Color(0xFF29E8FF),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white.withValues(alpha: 0.9),
      side: const BorderSide(color: Color(0xFFC9DCF0)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

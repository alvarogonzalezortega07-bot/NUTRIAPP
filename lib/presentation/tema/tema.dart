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
        borderSide: const BorderSide(color: Color(0xFF0077B6), width: 2.5),
      ),
    ),
    // Interruptores verdes como en el diseño.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? const Color(0xFF0C7F39)
            : const Color(0xFFB4C6D6),
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? const Color(0xFF076B2C)
            : const Color(0xFF93A9BD),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: Color(0xFF0077B6),
      inactiveTrackColor: Color(0xFF0D3A5A),
      thumbColor: Color(0xFF0077B6),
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
  // UX-03: nocturno real — superficies oscuras con texto claro AA,
  // nunca texto oscuro sobre panel oscuro.
  const texto = Color(0xFFEAF6FF);
  const texto2 = Color(0xFFB9D9EE);
  return ThemeData(
    useMaterial3: true,
    colorScheme: base.copyWith(
      surface: const Color(0xFF0E2042),
      onSurface: texto,
      onSurfaceVariant: texto2,
    ),
    scaffoldBackgroundColor: const Color(0xFF071A3A),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: texto),
      bodyMedium: TextStyle(color: texto),
      bodySmall: TextStyle(color: texto2),
      titleLarge: TextStyle(color: texto),
      titleMedium: TextStyle(color: texto),
      labelLarge: TextStyle(color: texto),
    ),
    cardTheme: CardThemeData(
      color: const Color(0xFF142A52),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF2E5A8C)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF0E2042),
      labelStyle: const TextStyle(color: texto2),
      floatingLabelStyle: const TextStyle(color: texto),
      prefixIconColor: const Color(0xFF7FD8FF),
      suffixIconColor: texto,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF2E5A8C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF0077B6), width: 2.5),
      ),
    ),
  );
}

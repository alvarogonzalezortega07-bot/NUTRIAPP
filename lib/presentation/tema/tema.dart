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
    // RA3-UX-08: objetivo táctil mínimo 48 dp en todo botón Material.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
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
  // RA3-UX-01: nocturno completo. Antes solo se definían superficie,
  // tarjeta y campos: chips, diálogos, hojas, menús, botones y el resto
  // de la escala tipográfica heredaban valores que, combinados con las
  // superficies claras fijas de los interiores, daban blanco sobre
  // blanco (1,13:1). Ahora TODA superficie Material es oscura y todo
  // texto claro AA; las superficies propias usan fondoSuave().
  const texto = Color(0xFFEAF6FF);
  const texto2 = Color(0xFFB9D9EE);
  const superficie = Color(0xFF0E2042);
  const superficieAlta = Color(0xFF142A52);
  const borde = Color(0xFF2E5A8C);
  const acento = Color(0xFF7FD8FF);
  final esquema = base.copyWith(
    surface: superficie,
    onSurface: texto,
    onSurfaceVariant: texto2,
    surfaceContainerLowest: const Color(0xFF071A3A),
    surfaceContainerLow: superficie,
    surfaceContainer: superficieAlta,
    surfaceContainerHigh: const Color(0xFF1B3564),
    surfaceContainerHighest: const Color(0xFF22406F),
    primary: acento,
    onPrimary: const Color(0xFF04263B),
    primaryContainer: const Color(0xFF0E4FB8),
    onPrimaryContainer: texto,
    secondary: acento,
    onSecondary: const Color(0xFF04263B),
    secondaryContainer: const Color(0xFF1B3564),
    onSecondaryContainer: texto,
    tertiary: const Color(0xFF9BF23C),
    onTertiary: const Color(0xFF12300A),
    error: const Color(0xFFFFB4AB),
    onError: const Color(0xFF5F1410),
    errorContainer: const Color(0xFF5A1D24),
    onErrorContainer: const Color(0xFFFFDAD6),
    outline: borde,
    outlineVariant: const Color(0xFF24466E),
    inverseSurface: texto,
    onInverseSurface: const Color(0xFF092A43),
  );
  TextStyle estilo(Color c, [FontWeight? peso]) =>
      TextStyle(color: c, fontWeight: peso);
  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: const Color(0xFF071A3A),
    canvasColor: superficie,
    dividerColor: borde,
    iconTheme: const IconThemeData(color: texto),
    textTheme: TextTheme(
      displayLarge: estilo(texto),
      displayMedium: estilo(texto),
      displaySmall: estilo(texto),
      headlineLarge: estilo(texto),
      headlineMedium: estilo(texto),
      headlineSmall: estilo(texto),
      titleLarge: estilo(texto, FontWeight.w700),
      titleMedium: estilo(texto, FontWeight.w600),
      titleSmall: estilo(texto, FontWeight.w600),
      bodyLarge: estilo(texto),
      bodyMedium: estilo(texto),
      bodySmall: estilo(texto2),
      labelLarge: estilo(texto, FontWeight.w600),
      labelMedium: estilo(texto2, FontWeight.w600),
      labelSmall: estilo(texto2, FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: superficieAlta,
      elevation: 1,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: borde),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: superficie,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: const TextStyle(color: texto2, fontWeight: FontWeight.w600),
      floatingLabelStyle:
          const TextStyle(color: texto, fontWeight: FontWeight.w800),
      hintStyle: const TextStyle(color: texto2),
      helperStyle: const TextStyle(color: texto2),
      errorStyle: const TextStyle(color: Color(0xFFFFB4AB)),
      prefixIconColor: acento,
      suffixIconColor: texto,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: borde),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: acento, width: 2.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFFFB4AB)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: superficieAlta,
      selectedColor: const Color(0xFF0E4FB8),
      disabledColor: superficie,
      labelStyle: const TextStyle(color: texto, fontWeight: FontWeight.w600),
      secondaryLabelStyle:
          const TextStyle(color: texto, fontWeight: FontWeight.w700),
      side: const BorderSide(color: borde),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? const Color(0xFF0C7F39)
            : const Color(0xFF33507A),
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? const Color(0xFF2FD04A) : borde,
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: acento,
      inactiveTrackColor: Color(0xFF33507A),
      thumbColor: acento,
      overlayColor: Color(0x337FD8FF),
      valueIndicatorColor: superficieAlta,
      valueIndicatorTextStyle: TextStyle(color: texto),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF0E4FB8),
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: texto,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: borde),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: acento,
        minimumSize: const Size(48, 48),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: texto,
        minimumSize: const Size(48, 48),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: superficieAlta,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: estilo(texto, FontWeight.w800).copyWith(fontSize: 18),
      contentTextStyle: estilo(texto),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: superficieAlta,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: superficieAlta,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF22406F),
      contentTextStyle: estilo(texto),
      actionTextColor: acento,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: superficieAlta,
      surfaceTintColor: Colors.transparent,
      textStyle: estilo(texto),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: estilo(texto),
      menuStyle: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(superficieAlta),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: acento,
      textColor: texto,
      titleTextStyle: estilo(texto, FontWeight.w600),
      subtitleTextStyle: estilo(texto2),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      iconColor: acento,
      collapsedIconColor: texto2,
      textColor: texto,
      collapsedTextColor: texto,
      backgroundColor: superficieAlta,
      collapsedBackgroundColor: superficie,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: acento,
      linearTrackColor: Color(0xFF33507A),
      circularTrackColor: Color(0xFF33507A),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? const Color(0xFF0C7F39)
            : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(Colors.white),
      side: const BorderSide(color: texto2, width: 2),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? acento : texto2,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: superficie,
        foregroundColor: texto,
        selectedBackgroundColor: const Color(0xFF0E4FB8),
        selectedForegroundColor: Colors.white,
        side: const BorderSide(color: borde),
        minimumSize: const Size(48, 48),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: superficie,
      indicatorColor: const Color(0xFF1B3564),
      labelTextStyle: WidgetStatePropertyAll(estilo(texto2)),
      iconTheme: const WidgetStatePropertyAll(IconThemeData(color: texto)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: superficie,
      foregroundColor: texto,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: estilo(texto, FontWeight.w800).copyWith(fontSize: 17),
    ),
    dividerTheme: const DividerThemeData(color: borde),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFF22406F),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: estilo(texto),
    ),
  );
}

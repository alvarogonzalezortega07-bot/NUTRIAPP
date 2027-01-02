import 'package:material_ui/material_ui.dart';

/// Inicio + las 8 carpetas, con colores inspirados en el nombre de cada una.
/// Portada, barra inferior y cabeceras usan siempre esta misma fuente.
enum Carpeta {
  inicio(
    'INICIO',
    'Inicio',
    'Tu resumen nutricional',
    Icons.home_rounded,
    Color(0xFF3FE0FF),
    Color(0xFF1456C8),
  ),
  // Cian clínico: identidad y cuerpo (como en la portada de referencia).
  perfil(
    'PERFIL NUTRICIONAL',
    'Perfil',
    'Datos, objetivos y preferencias',
    Icons.person_rounded,
    Color(0xFF2EC8FF),
    Color(0xFF0A6ED6),
  ),
  // Violeta: analíticas e informes.
  informes(
    'INFORMES CLÍNICOS PERSONALES',
    'Informes',
    'Analíticas, estudios y documentos',
    Icons.biotech_rounded,
    Color(0xFFB86BFF),
    Color(0xFF5A1BC4),
  ),
  // Verde lima: el plato del mes (carpeta central).
  dietaActual(
    'DIETA ACTUAL',
    'Dieta',
    'Tu plan del mes en curso',
    Icons.restaurant_menu_rounded,
    Color(0xFF9BF23C),
    Color(0xFF1E9E1A),
  ),
  // Magenta: archivo de planes mensuales.
  misDietas(
    'MIS DIETAS',
    'Mis dietas',
    'Archivo mensual de planes',
    Icons.menu_book_rounded,
    Color(0xFFFF4FC3),
    Color(0xFFB0127A),
  ),
  // Naranja: cápsulas y suplementos.
  suplementacion(
    'SUPLEMENTACIÓN',
    'Suplementos',
    'Evaluación mensual con evidencia',
    Icons.medication_rounded,
    Color(0xFFFFB02E),
    Color(0xFFE2580B),
  ),
  // Verde azulado / turquesa: progreso y composición corporal.
  evolucion(
    'EVOLUCIÓN Y PROGRESO',
    'Evolución',
    'Mediciones, tendencias y proyecciones',
    Icons.monitor_heart_rounded,
    Color(0xFF2EE6D0),
    Color(0xFF07867F),
  ),
  // Azul eléctrico: cesta de la compra.
  compra(
    'LISTA DE LA COMPRA',
    'Compra',
    'Cantidades del plan vigente',
    Icons.shopping_basket_rounded,
    Color(0xFF3AA8FF),
    Color(0xFF1246E0),
  );

  const Carpeta(
    this.titulo,
    this.etiquetaCorta,
    this.descripcion,
    this.icono,
    this.colorClaro,
    this.colorOscuro,
  );

  final String titulo;
  final String etiquetaCorta;
  final String descripcion;
  final IconData icono;
  final Color colorClaro;
  final Color colorOscuro;

  LinearGradient get degradado => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colorClaro, colorOscuro],
      );

  /// Color del texto sobre el degradado accesible (UX-03).
  Color get textoSobreColor => Colors.white;

  /// Degradado interior oscurecido: blanco ≥4,5:1 en ambos extremos
  /// (AA). La portada conserva su degradado de diseño intacto.
  LinearGradient get degradadoAccesible => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(colorClaro, Colors.black, 0.52)!,
          Color.lerp(colorOscuro, Colors.black, 0.30)!,
        ],
      );

  /// Nombre en la portada y en la barra inferior (como en el diseño).
  String get tituloPortada => switch (this) {
        inicio => 'INICIO',
        perfil => 'PERFIL\nNUTRICIONAL',
        informes => 'INFORMES\nCLÍNICOS\nPERSONALES',
        dietaActual => 'DIETA\nACTUAL',
        misDietas => 'MIS\nDIETAS',
        suplementacion => 'SUPLEMENTACIÓN',
        evolucion => 'EVOLUCIÓN\nY PROGRESO',
        compra => 'LISTA DE\nLA COMPRA',
      };

  /// Etiqueta de dos líneas en la barra inferior.
  String get etiquetaBarra => switch (this) {
        perfil => 'PERFIL\nNUTRICIONAL',
        informes => 'INFORMES\nCLÍNICOS',
        suplementacion => 'SUPLEMENTACIÓN',
        dietaActual => 'DIETA\nACTUAL',
        misDietas => 'MIS\nDIETAS',
        compra => 'LISTA\nCOMPRA',
        evolucion => 'EVOLUCIÓN\nPROGRESO',
        _ => titulo,
      };

  /// Carpetas de la zona inferior de la portada (gestión y seguimiento).
  static const List<Carpeta> gestion = [
    misDietas,
    suplementacion,
    evolucion,
    compra,
  ];

  /// Accesos de la barra inferior a izquierda y derecha del botón central:
  /// los siete apartados de la portada.
  static const List<Carpeta> barraIzquierda = [
    perfil,
    informes,
    suplementacion,
  ];

  /// UX-06: los siete apartados están en la barra (compra faltaba y
  /// nunca marcaba estado activo).
  static const List<Carpeta> barraDerecha = [
    dietaActual,
    misDietas,
    compra,
    evolucion,
  ];

  /// Fondo suave del interior de cada apartado, acorde con su tema.
  Color get fondoInterior =>
      Color.lerp(const Color(0xFFF2F8FF), colorClaro, 0.14)!;

  /// Ilustración 3D realista del apartado (render propio con Blender, ver
  /// herramientas/iconos3d).
  /// Imagen de la carpeta (las mismas imágenes IA de la portada).
  String get imagen => this == Carpeta.inicio
      ? 'assets/iconos/inicio.png'
      : 'assets/portada/esc_$name.jpg';

  /// UX-27: punto focal de la miniatura de cabecera. La ilustración de
  /// Dieta actual es muy vertical (864×1408) con el plato en el tercio
  /// superior; el recorte centrado lo dejaba fuera y mostraba el fondo
  /// vacío. Se recorta desde arriba para centrar el plato.
  Alignment get alineacionImagenCabecera =>
      this == Carpeta.dietaActual ? Alignment.topCenter : Alignment.center;

  /// Degradado de tres tonos para los recuadros (más vivo y con brillo).
  LinearGradient get degradadoVivo => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(colorClaro, Colors.white, 0.18)!,
          colorClaro,
          colorOscuro,
        ],
        stops: const [0.0, 0.35, 1.0],
      );
}

/// Razón de contraste WCAG entre dos colores (UX-03, verificable en test).
double contrasteWcag(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final mayor = la > lb ? la : lb;
  final menor = la > lb ? lb : la;
  return (mayor + 0.05) / (menor + 0.05);
}

class ColoresApp {
  static const Color fondo = Color(0xFFF5F9F0);
  static const Color texto = Color(0xFF16261C);
  static const Color textoSecundario = Color(0xFF4A5A50);
  static const Color dietaFondo1 = Color(0xFF1D4A38);
  static const Color dietaFondo2 = Color(0xFF0F2C22);
  static const Color naranjaBoton1 = Color(0xFFFFBE6B);
  static const Color naranjaBoton2 = Color(0xFFFF7A1A);
}

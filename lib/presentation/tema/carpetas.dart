import 'package:material_ui/material_ui.dart';

/// Inicio + las 8 carpetas, con colores inspirados en el nombre de cada una.
/// Portada, barra inferior y cabeceras usan siempre esta misma fuente.
enum Carpeta {
  inicio('INICIO', 'Inicio', 'Tu resumen nutricional', Icons.home_rounded,
      Color(0xFF6FD08C), Color(0xFF2E7D4F)),
  // Verde hoja: identidad y salud personal.
  perfil('PERFIL NUTRICIONAL', 'Perfil', 'Datos, objetivos y preferencias',
      Icons.person_rounded, Color(0xFF00B9EF), Color(0xFF00558D)),
  // Azul clínico: analíticas e informes.
  informes('INFORMES CLÍNICOS PERSONALES', 'Informes',
      'Analíticas, estudios y documentos', Icons.biotech_rounded,
      Color(0xFFB56CFF), Color(0xFF6423A9)),
  // Naranja mandarina: el plato del mes.
  dietaActual('DIETA ACTUAL', 'Dieta', 'Tu plan del mes en curso',
      Icons.restaurant_menu_rounded, Color(0xFF79D51B), Color(0xFF246800)),
  // Ámbar trigo: archivo de planes mensuales.
  misDietas('MIS DIETAS', 'Mis dietas', 'Archivo mensual de planes',
      Icons.menu_book_rounded, Color(0xFFF34C9B), Color(0xFF9A145D)),
  // Violeta arándano: cápsulas y suplementos.
  suplementacion('SUPLEMENTACIÓN', 'Suplementos',
      'Evaluación mensual con evidencia', Icons.medication_rounded,
      Color(0xFFFFB52B), Color(0xFF965000)),
  // Turquesa agua: progreso y composición corporal.
  evolucion('EVOLUCIÓN Y PROGRESO', 'Evolución',
      'Mediciones, tendencias y proyecciones', Icons.monitor_heart_rounded,
      Color(0xFF8191FF), Color(0xFF4146A0)),
  // Frambuesa: escáner de etiquetas.
  escaner('ESCÁNER DE ALIMENTOS', 'Escáner',
      'Etiquetas, ingredientes y aditivos', Icons.document_scanner_rounded,
      Color(0xFF00C9BD), Color(0xFF00665F)),
  // Limón: cesta de la compra.
  compra('LISTA DE LA COMPRA', 'Compra', 'Cantidades del plan vigente',
      Icons.shopping_basket_rounded, Color(0xFF2588F5), Color(0xFF064D9E));

  const Carpeta(this.titulo, this.etiquetaCorta, this.descripcion, this.icono,
      this.colorClaro, this.colorOscuro);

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

  /// Color del texto sobre el degradado de la carpeta (contraste accesible).
  Color get textoSobreColor =>
      Colors.white;

  /// Carpetas de la zona inferior de la portada (gestión y seguimiento).
  static const List<Carpeta> gestion = [
    misDietas,
    suplementacion,
    evolucion,
    escaner,
    compra,
  ];

  /// Accesos de la barra inferior a izquierda y derecha del botón central.
  /// Compra y Escáner no van en la barra: se abren desde la portada.
  static const List<Carpeta> barraIzquierda = [perfil, informes];
  static const List<Carpeta> barraDerecha = [dietaActual, misDietas];

  /// Fondo suave del interior de cada apartado, acorde con su tema.
  Color get fondoInterior => Color.lerp(const Color(0xFFF4FAFF), colorClaro, 0.10)!;

  /// Ilustración 3D realista del apartado (render propio con Blender, ver
  /// herramientas/iconos3d).
  String get imagen => 'assets/iconos/$name.png';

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

class ColoresApp {
  static const Color fondo = Color(0xFFF5F9F0);
  static const Color texto = Color(0xFF16261C);
  static const Color textoSecundario = Color(0xFF4A5A50);
  static const Color dietaFondo1 = Color(0xFF1D4A38);
  static const Color dietaFondo2 = Color(0xFF0F2C22);
  static const Color naranjaBoton1 = Color(0xFFFFBE6B);
  static const Color naranjaBoton2 = Color(0xFFFF7A1A);
}

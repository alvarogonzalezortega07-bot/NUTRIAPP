import 'package:material_ui/material_ui.dart';

/// Inicio + las 8 carpetas, con colores inspirados en el nombre de cada una.
/// Portada, barra inferior y cabeceras usan siempre esta misma fuente.
enum Carpeta {
  inicio('INICIO', 'Inicio', 'Tu resumen nutricional', Icons.home_rounded,
      Color(0xFF6FBF73), Color(0xFF2E7D4F)),
  // Verde hoja: identidad y salud personal.
  perfil('PERFIL NUTRICIONAL', 'Perfil', 'Datos, objetivos y preferencias',
      Icons.person_rounded, Color(0xFF5ED38A), Color(0xFF178A4C)),
  // Azul clínico: analíticas e informes.
  informes('INFORMES CLÍNICOS PERSONALES', 'Informes',
      'Analíticas, estudios y documentos', Icons.biotech_rounded,
      Color(0xFF6AA8FF), Color(0xFF1F55C4)),
  // Naranja mandarina: el plato del mes.
  dietaActual('DIETA ACTUAL', 'Dieta', 'Tu plan del mes en curso',
      Icons.restaurant_menu_rounded, Color(0xFFFFB45C), Color(0xFFE2580B)),
  // Ámbar trigo: archivo de planes mensuales.
  misDietas('MIS DIETAS', 'Mis dietas', 'Archivo mensual de planes',
      Icons.menu_book_rounded, Color(0xFFF2C46B), Color(0xFFB97412)),
  // Violeta arándano: cápsulas y suplementos.
  suplementacion('SUPLEMENTACIÓN', 'Suplementos',
      'Evaluación mensual con evidencia', Icons.medication_rounded,
      Color(0xFFB792FF), Color(0xFF6A3FC8)),
  // Turquesa agua: progreso y composición corporal.
  evolucion('EVOLUCIÓN Y PROGRESO', 'Evolución',
      'Mediciones, tendencias y proyecciones', Icons.monitor_heart_rounded,
      Color(0xFF4FD8D0), Color(0xFF0B8582)),
  // Frambuesa: escáner de etiquetas.
  escaner('ESCÁNER DE ALIMENTOS', 'Escáner',
      'Etiquetas, ingredientes y aditivos', Icons.document_scanner_rounded,
      Color(0xFFFF7FA8), Color(0xFFC2185B)),
  // Limón: cesta de la compra.
  compra('LISTA DE LA COMPRA', 'Compra', 'Cantidades del plan vigente',
      Icons.shopping_basket_rounded, Color(0xFFFFE066), Color(0xFFD99A00));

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
      this == Carpeta.compra ? const Color(0xFF2A1E00) : Colors.white;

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
  static const List<Carpeta> barraDerecha = [misDietas];

  /// Fondo suave del interior de cada apartado, acorde con su tema.
  Color get fondoInterior => Color.lerp(const Color(0xFFFAFAF7), colorClaro, 0.14)!;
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

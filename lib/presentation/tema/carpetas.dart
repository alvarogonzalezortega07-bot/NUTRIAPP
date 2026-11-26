import 'package:material_ui/material_ui.dart';

/// Las 8 carpetas principales + Inicio, con los colores e iconos del diseño
/// aprobado. Portada y barra inferior usan siempre esta misma fuente.
enum Carpeta {
  inicio('INICIO', 'Inicio', Icons.home_rounded, Color(0xFF5B6B63),
      Color(0xFF2F3B35)),
  perfil('PERFIL NUTRICIONAL', 'Perfil', Icons.person_rounded,
      Color(0xFF3CC27A), Color(0xFF1E8A4E)),
  informes('INFORMES CLÍNICOS PERSONALES', 'Informes',
      Icons.description_rounded, Color(0xFF4F8DF5), Color(0xFF1F55C4)),
  dietaActual('DIETA ACTUAL', 'Dieta actual', Icons.restaurant_rounded,
      Color(0xFFFF9A3D), Color(0xFFD9560B)),
  misDietas('MIS DIETAS', 'Mis dietas', Icons.folder_rounded,
      Color(0xFFF7A85A), Color(0xFFC8641A)),
  suplementacion('SUPLEMENTACIÓN', 'Suplementos', Icons.medication_rounded,
      Color(0xFF9C74F0), Color(0xFF5E36B8)),
  evolucion('EVOLUCIÓN Y PROGRESO', 'Evolución', Icons.trending_up_rounded,
      Color(0xFF2CC6C2), Color(0xFF0B8582)),
  escaner('ESCÁNER DE ALIMENTOS', 'Escáner', Icons.qr_code_scanner_rounded,
      Color(0xFFF06B9A), Color(0xFFC02B60)),
  compra('LISTA DE LA COMPRA', 'Compra', Icons.shopping_cart_rounded,
      Color(0xFFFFCB3D), Color(0xFFC98F00));

  const Carpeta(
      this.titulo, this.etiquetaCorta, this.icono, this.colorClaro, this.colorOscuro);

  final String titulo;
  final String etiquetaCorta;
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
}

class ColoresApp {
  static const Color fondo = Color(0xFFF3F7F1);
  static const Color texto = Color(0xFF14231B);
  static const Color textoSecundario = Color(0xFF4A5650);
  static const Color dietaFondo1 = Color(0xFF173F31);
  static const Color dietaFondo2 = Color(0xFF0E2A21);
  static const Color naranjaBoton1 = Color(0xFFFFB25E);
  static const Color naranjaBoton2 = Color(0xFFFF7A1A);
}

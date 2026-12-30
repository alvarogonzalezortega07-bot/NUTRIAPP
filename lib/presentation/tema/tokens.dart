import 'package:material_ui/material_ui.dart';

/// UX-17: tokens de diseño interiores. La portada cerrada conserva sus
/// valores; todo interior nuevo o tocado usa estos tokens en vez de
/// literales sueltos. Guía de textos: docs/GUIA_TEXTOS.md.
abstract final class Tokens {
  static const espacioXs = 4.0;
  static const espacioS = 8.0;
  static const espacioM = 12.0;
  static const espacioL = 16.0;
  static const espacioXl = 24.0;
  static const radioS = 12.0;
  static const radioM = 16.0;
  static const radioL = 22.0;
  static const objetivoTactil = 48.0;
  static const textoPequeno = 12.0;
  static const textoCuerpo = 14.0;
  static const textoTitulo = 17.0;

  /// UX-18: breakpoints únicos del interior.
  static const anchoTableta = 760.0;
  static const anchoAncho = 1100.0;

  /// UX-18: ancho máximo legible del contenido interior.
  static const anchoMaximoContenido = 1100.0;

  static const colorError = Color(0xFFB3261E);
  static const colorOk = Color(0xFF0C7F39); // UX2-07: AA como texto
  static const colorAviso = Color(0xFFB45F00);
}

/// UX-17: decimal español único (coma) para toda la interfaz.
String formatoDecimalEs(double v, [int decimales = 1]) =>
    v.toStringAsFixed(decimales).replaceAll('.', ',');

/// UX-17: fecha corta única dd/mm/aaaa.
String formatoFechaEs(DateTime f) => '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

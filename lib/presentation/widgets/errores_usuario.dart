/// UX-05/IA-47: mensajes de error humanos en español para la interfaz.
///
/// Mapa cerrado: nunca se interpola el error bruto (`$e`) en pantalla.
/// El detalle técnico queda para el diagnóstico de Ajustes, no para los
/// flujos de salud, copias o IA.
library;

import 'package:material_ui/material_ui.dart';

final _jerga = RegExp(
  r'Exception|Error:|StackTrace|Argon2|Keystore|llave_auto|appDataFolder|'
  r'JobScheduler|SHA-?256|\bAES\b|firebase|firestore|Socket|Http|'
  r'PlatformException|MissingPlugin|FormatException|RangeError|'
  r'NoSuchMethod|Null check|type .* is not a subtype',
  caseSensitive: false,
);

/// Verdadero si [texto] filtraría jerga técnica a la interfaz.
bool contieneJergaTecnica(String texto) => _jerga.hasMatch(texto);

/// Mensaje seguro: [accion] describe qué no se pudo hacer, en español y
/// con siguiente paso. Si el error ya trae un mensaje propio en español
/// sin jerga (excepciones de dominio pensadas para el usuario), se
/// conserva; en cualquier otro caso se devuelve el mensaje genérico.
String mensajeErrorUsuario(Object error, String accion) {
  final bruto = error.toString().trim();
  final limpio = bruto
      .replaceFirst(RegExp(r'^(Exception|StateError|Error|Bad state):\s*'), '')
      .trim();
  // UX2-04/RA-33: mapa cerrado de verdad. Un mensaje propio solo se
  // conserva si es español inequívoco (acentos o ≥2 marcadores) y no
  // filtra rutas, correos, URLs ni identificadores. «No space left on
  // device» o «Your plan has expired» ya no pasan por tener «no»/«plan».
  final marcadores = RegExp(
    r'\b(tu|tus|puedes|vuelve|inténtalo|contraseña|cuenta|copia|documento|perfil|plan|dieta|informe|sesión|datos|archivo|versión|actualización|espacio|dispositivo|guardar|guardado)\b',
    caseSensitive: false,
  ).allMatches(limpio).length;
  final espanolInequivoco =
      RegExp(r'[áéíóúñ¿¡]').hasMatch(limpio) || marcadores >= 2;
  final filtra = RegExp(
    r'(/|\\|@|https?://|\b[0-9a-f]{16,}\b)',
    caseSensitive: false,
  ).hasMatch(limpio);
  final ingles = RegExp(
    r'\b(the|failed|unable|invalid|permission|denied|not found|space|device|expired|error occurred|please)\b',
    caseSensitive: false,
  ).hasMatch(limpio);
  if (limpio.isNotEmpty &&
      limpio.length <= 220 &&
      espanolInequivoco &&
      !filtra &&
      !ingles &&
      !contieneJergaTecnica(limpio)) {
    return limpio;
  }
  // Sin presuponer la causa (antes siempre culpaba a la conexión).
  return '$accion. Vuelve a intentarlo; si sigue fallando, '
      'revisa el diagnóstico en Ajustes.';
}

/// UX2-10: SnackBar de error recuperable: dura lo bastante para
/// leerlo y ofrece Reintentar cuando la acción puede repetirse.
SnackBar snackErrorUsuario(
  Object error,
  String accion, {
  VoidCallback? alReintentar,
}) =>
    SnackBar(
      content: Text(mensajeErrorUsuario(error, accion)),
      duration: const Duration(seconds: 8),
      action: alReintentar == null
          ? null
          : SnackBarAction(label: 'Reintentar', onPressed: alReintentar),
    );

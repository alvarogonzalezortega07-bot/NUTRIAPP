/// UX-05/IA-47: mensajes de error humanos en español para la interfaz.
///
/// Mapa cerrado: nunca se interpola el error bruto (`$e`) en pantalla.
/// El detalle técnico queda para el diagnóstico de Ajustes, no para los
/// flujos de salud, copias o IA.
library;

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
  final esPropioEnEspanol = limpio.isNotEmpty &&
      limpio.length <= 220 &&
      !contieneJergaTecnica(limpio) &&
      RegExp(r'[áéíóúñ¿¡]|\b(no|tu|tus|puedes|vuelve|inténtalo|contraseña|cuenta|copia|documento|perfil|plan)\b',
              caseSensitive: false)
          .hasMatch(limpio) &&
      !RegExp(r'\b(the|failed|unable|invalid|permission denied|not found)\b',
              caseSensitive: false)
          .hasMatch(limpio);
  if (esPropioEnEspanol) return limpio;
  return '$accion. Comprueba tu conexión y vuelve a intentarlo; '
      'si sigue fallando, revisa el diagnóstico en Ajustes.';
}

/// Errores de Gemma mapeados a español. Nunca se muestra al usuario el
/// texto nativo (`ContextLimitException`, `RESOURCE_EXHAUSTED`, etc.).
library;

/// La consulta no cabe en la ventana de 4 096 tokens. El pipeline parte
/// el texto y reintenta; la interfaz solo ve el mensaje en español.
class LimiteContextoIa implements Exception {
  const LimiteContextoIa();

  @override
  String toString() =>
      'El texto de este folio es demasiado denso para una sola consulta. '
      'Se parte y se reintenta sin perder datos.';
}

final _nativoIngles = RegExp(
  r'ContextLimitException|RESOURCE_EXHAUSTED|Native token counts|'
  r'Stream error|Exception:|Input token ids are too long|'
  r'context window space left|maximum number of tokens allowed',
  caseSensitive: false,
);

/// Verdadero si el fallo es un desbordamiento de la ventana de contexto.
bool esLimiteContexto(Object error) {
  if (error is LimiteContextoIa) return true;
  final t = error.toString();
  return t.contains('ContextLimitException') ||
      t.contains('RESOURCE_EXHAUSTED') ||
      t.contains('Input token ids are too long') ||
      t.contains('context window space left') ||
      t.contains('maximum number of tokens allowed');
}

/// Mensaje apto para la interfaz (IA-47): mapa cerrado a español.
/// Solo pasan mensajes propios en español sin jerga; todo lo demás
/// (inglés nativo, excepciones, códigos) se sustituye por el genérico.
String mensajeIaParaUsuario(Object error) {
  if (error is LimiteContextoIa) return error.toString();
  if (esLimiteContexto(error)) return const LimiteContextoIa().toString();
  final bruto = error.toString().trim();
  final limpio = bruto.replaceFirst(
      RegExp(r'^(Exception|StateError|Error|Bad state):\s*'), '');
  final propio = limpio.isNotEmpty &&
      limpio.length <= 220 &&
      !_nativoIngles.hasMatch(limpio) &&
      !RegExp(
        r'Exception|StackTrace|RESOURCE|token|inference|model|download|'
        r'failed|unable|invalid|permission|not found|timeout',
        caseSensitive: false,
      ).hasMatch(limpio) &&
      RegExp(
        r'[áéíóúñ¿¡]|\b(la|el|no|tu|puedes|vuelve|inténtalo|preparando|'
        r'consulta|documento|folio|red|conexión)\b',
        caseSensitive: false,
      ).hasMatch(limpio);
  if (propio) return limpio;
  return 'La IA local no pudo completar esta consulta. Puedes reintentarlo.';
}

/// Verdadero si [texto] filtraría jerga nativa a la interfaz.
bool contieneJergaNativaIa(String texto) => _nativoIngles.hasMatch(texto);

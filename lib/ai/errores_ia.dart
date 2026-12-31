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

/// RA3-IA-07: recursos del dispositivo agotados (RAM/GPU), NO un
/// desbordamiento de contexto. Partir el texto no lo resuelve y solo
/// multiplica inferencias sobre un dispositivo sin recursos: se trata
/// como pausa recuperable por recursos.
class RecursosAgotadosIa implements Exception {
  const RecursosAgotadosIa();

  @override
  String toString() => 'El dispositivo se quedó sin recursos para la IA local. '
      'El análisis se reanudará cuando Android libere memoria.';
}

/// Verdadero si el fallo es un desbordamiento de la ventana de contexto.
/// RA3-IA-07: `RESOURCE_EXHAUSTED` a secas es el código genérico de
/// LiteRT-LM para falta de recursos; solo es contexto si el mensaje
/// habla de tokens/ventana o trae la comparación numérica de la
/// ventana («RESOURCE_EXHAUSTED: 6292 >= 4096»).
bool esLimiteContexto(Object error) {
  if (error is LimiteContextoIa) return true;
  if (error is RecursosAgotadosIa) return false;
  final t = error.toString();
  if (t.contains('ContextLimitException') ||
      t.contains('Input token ids are too long') ||
      t.contains('context window space left') ||
      t.contains('maximum number of tokens allowed')) {
    return true;
  }
  if (!t.contains('RESOURCE_EXHAUSTED')) return false;
  return RegExp(r'RESOURCE_EXHAUSTED:?\s*\d+\s*>=?\s*\d+').hasMatch(t) ||
      t.toLowerCase().contains('token');
}

/// RA3-IA-07: verdadero si el fallo es agotamiento de recursos del
/// dispositivo (no de contexto): pausa, nunca partición.
bool esRecursosAgotados(Object error) {
  if (error is RecursosAgotadosIa) return true;
  if (esLimiteContexto(error)) return false;
  final t = error.toString();
  return t.contains('RESOURCE_EXHAUSTED') ||
      t.contains('OutOfMemory') ||
      t.contains('out of memory') ||
      t.contains('Failed to allocate');
}

/// Mensaje apto para la interfaz (IA-47): mapa cerrado a español.
/// Solo pasan mensajes propios en español sin jerga; todo lo demás
/// (inglés nativo, excepciones, códigos) se sustituye por el genérico.
String mensajeIaParaUsuario(Object error) {
  if (error is LimiteContextoIa) return error.toString();
  if (error is RecursosAgotadosIa) return error.toString();
  if (esLimiteContexto(error)) return const LimiteContextoIa().toString();
  if (esRecursosAgotados(error)) {
    return const RecursosAgotadosIa().toString();
  }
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

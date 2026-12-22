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

/// Mensaje apto para la interfaz: español, sin jerga nativa en inglés.
String mensajeIaParaUsuario(Object error) {
  if (error is LimiteContextoIa) return error.toString();
  if (esLimiteContexto(error)) return const LimiteContextoIa().toString();
  final bruto = error.toString().trim();
  if (bruto.isEmpty) {
    return 'La IA local no pudo completar esta consulta. Puedes reintentarlo.';
  }
  if (_nativoIngles.hasMatch(bruto)) {
    return 'La IA local no pudo completar esta consulta. Puedes reintentarlo.';
  }
  return bruto;
}

/// Verdadero si [texto] filtraría jerga nativa a la interfaz.
bool contieneJergaNativaIa(String texto) => _nativoIngles.hasMatch(texto);

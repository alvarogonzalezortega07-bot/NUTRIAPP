/// Normalización de texto compartida (ARQ-34). Antes había tres
/// normalizadores distintos (buscador, analitos y servicio de dietas)
/// que ya divergían en tildes y signos. Dart puro.
library;

const _conAcento = 'áàäâéèëêíìïîóòöôúùüûñç';
const _sinAcento = 'aaaaeeeeiiiioooouuuunc';

/// Minúsculas sin tildes ni diéresis (ñ→n, ç→c). Conserva el resto de
/// caracteres (espacios y signos) tal cual.
String sinAcentosMinusculas(String texto) {
  final b = StringBuffer();
  for (final r in texto.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = _conAcento.indexOf(c);
    b.write(i >= 0 ? _sinAcento[i] : c);
  }
  return b.toString();
}

/// Normalización para comparar frases: sin acentos, cualquier signo que
/// no sea letra/número/`%`/`/`/`µ` se convierte en espacio y los
/// espacios se colapsan. Es la semántica histórica de
/// `normalizarTexto` (analitos), ahora única.
String normalizarFrase(String texto) => sinAcentosMinusculas(texto)
    .replaceAll(RegExp(r'[^a-z0-9%/µ]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Recorta [texto] a [maximo] caracteres sin partir un par surrogado
/// (ARQ-36): un emoji o carácter astral nunca queda roto a la mitad.
String recortarSinRomper(String texto, int maximo) {
  if (maximo <= 0) return '';
  if (texto.length <= maximo) return texto;
  var fin = maximo;
  final unidad = texto.codeUnitAt(fin - 1);
  // Sustituto alto (0xD800–0xDBFF) al final: su pareja quedaría fuera.
  if (unidad >= 0xD800 && unidad <= 0xDBFF) fin--;
  return texto.substring(0, fin);
}

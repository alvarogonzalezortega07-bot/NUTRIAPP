/// RA-01: catálogo único de sinónimos de los 14 alérgenos UE.
///
/// Antes había dos mapas divergentes: el de extracción clínica (corto:
/// «pistacho» no resolvía a nada y «marisco» solo a crustáceos) y el de
/// restricciones del perfil en el servicio de dietas (completo). Una
/// alergia textual a un alimento concreto podía no excluir nada sin
/// pedir revisión. Este catálogo lo reutilizan extracción, evaluación
/// clínica y servicio de dietas: una sola fuente de verdad.
library;

import '../alimentos/alimento.dart';
import '../texto.dart';

/// Sinónimos (raíz singular, sin acentos) de los 14 alérgenos UE.
/// «Marisco» cubre crustáceos Y moluscos; las frases («frutos secos»,
/// «proteína de vaca»…) se resuelven aparte en [alergenosEnTexto].
const _sinonimosAlergenos = <String, Set<Alergeno>>{
  'gluten': {Alergeno.gluten},
  'trigo': {Alergeno.gluten},
  'cebada': {Alergeno.gluten},
  'centeno': {Alergeno.gluten},
  'espelta': {Alergeno.gluten},
  'kamut': {Alergeno.gluten},
  'celiaco': {Alergeno.gluten},
  'celiaca': {Alergeno.gluten},
  'celiaquia': {Alergeno.gluten},
  'crustaceo': {Alergeno.crustaceos},
  'gamba': {Alergeno.crustaceos},
  'langostino': {Alergeno.crustaceos},
  'camaron': {Alergeno.crustaceos},
  'cangrejo': {Alergeno.crustaceos},
  'langosta': {Alergeno.crustaceos},
  'bogavante': {Alergeno.crustaceos},
  'cigala': {Alergeno.crustaceos},
  'carabinero': {Alergeno.crustaceos},
  'huevo': {Alergeno.huevo},
  'yema': {Alergeno.huevo},
  'mayonesa': {Alergeno.huevo},
  'merengue': {Alergeno.huevo},
  'ovoalbumina': {Alergeno.huevo},
  'lisozima': {Alergeno.huevo},
  'pescado': {Alergeno.pescado},
  'anisakis': {Alergeno.pescado},
  'atun': {Alergeno.pescado},
  'salmon': {Alergeno.pescado},
  'sardina': {Alergeno.pescado},
  'merluza': {Alergeno.pescado},
  'bacalao': {Alergeno.pescado},
  'anchoa': {Alergeno.pescado},
  'boqueron': {Alergeno.pescado},
  'trucha': {Alergeno.pescado},
  'lubina': {Alergeno.pescado},
  'dorada': {Alergeno.pescado},
  'rape': {Alergeno.pescado},
  'lenguado': {Alergeno.pescado},
  'caballa': {Alergeno.pescado},
  'bonito': {Alergeno.pescado},
  'cacahuete': {Alergeno.cacahuete},
  'mani': {Alergeno.cacahuete},
  'soja': {Alergeno.soja},
  'soya': {Alergeno.soja},
  'tofu': {Alergeno.soja},
  'edamame': {Alergeno.soja},
  'tempeh': {Alergeno.soja},
  'miso': {Alergeno.soja},
  'leche': {Alergeno.leche},
  'lactosa': {Alergeno.leche},
  'lacteo': {Alergeno.leche},
  'queso': {Alergeno.leche},
  'yogur': {Alergeno.leche},
  'mantequilla': {Alergeno.leche},
  'nata': {Alergeno.leche},
  'caseina': {Alergeno.leche},
  'kefir': {Alergeno.leche},
  'cuajada': {Alergeno.leche},
  'nuez': {Alergeno.frutosDeCascara},
  'almendra': {Alergeno.frutosDeCascara},
  'avellana': {Alergeno.frutosDeCascara},
  'castana': {Alergeno.frutosDeCascara},
  'pistacho': {Alergeno.frutosDeCascara},
  'anacardo': {Alergeno.frutosDeCascara},
  'macadamia': {Alergeno.frutosDeCascara},
  'pecana': {Alergeno.frutosDeCascara},
  'pinon': {Alergeno.frutosDeCascara},
  'apio': {Alergeno.apio},
  'mostaza': {Alergeno.mostaza},
  'sesamo': {Alergeno.sesamo},
  'tahini': {Alergeno.sesamo},
  'ajonjoli': {Alergeno.sesamo},
  'sulfito': {Alergeno.sulfitos},
  'sulfuroso': {Alergeno.sulfitos},
  'metabisulfito': {Alergeno.sulfitos},
  'altramuz': {Alergeno.altramuces},
  'lupino': {Alergeno.altramuces},
  'molusco': {Alergeno.moluscos},
  'mejillon': {Alergeno.moluscos},
  'almeja': {Alergeno.moluscos},
  'ostra': {Alergeno.moluscos},
  'calamar': {Alergeno.moluscos},
  'pulpo': {Alergeno.moluscos},
  'sepia': {Alergeno.moluscos},
  'chipiron': {Alergeno.moluscos},
  'berberecho': {Alergeno.moluscos},
  'vieira': {Alergeno.moluscos},
  'caracol': {Alergeno.moluscos},
  // RA-01: «marisco» no es solo crustáceos.
  'marisco': {Alergeno.crustaceos, Alergeno.moluscos},
};

/// Raíz singular aproximada: nueces→nuez, boquerones→boqueron,
/// sardinas→sardina, altramuces→altramuz, sulfitos→sulfito.
String _raiz(String palabra) {
  if (palabra.endsWith('ces') && palabra.length > 4) {
    return '${palabra.substring(0, palabra.length - 3)}z';
  }
  if (palabra.endsWith('es') && palabra.length > 5) {
    return palabra.substring(0, palabra.length - 2);
  }
  if (palabra.endsWith('s') && palabra.length > 4) {
    return palabra.substring(0, palabra.length - 1);
  }
  return palabra;
}

/// Palabras de relleno en una mención de alergia: no identifican el
/// alimento («alergia alimentaria grave a la leche» → leche).
const _rellenoAlergia = {
  'alergia',
  'alergias',
  'alergico',
  'alergica',
  'alergicos',
  'alergicas',
  'intolerancia',
  'intolerancias',
  'intolerante',
  'alimentaria',
  'alimentario',
  'a',
  'al',
  'la',
  'el',
  'los',
  'las',
  'de',
  'del',
  'por',
  'con',
  'sin',
  'no',
  'grave',
  'severa',
  'severo',
  'leve',
  'moderada',
  'moderado',
  'confirmada',
  'confirmado',
  'conocida',
  'conocido',
  'diagnosticada',
  'diagnosticado',
  'evitar',
  'evita',
  'excluir',
  'prohibido',
  'prohibida',
  // Palabras de las frases compuestas ya resueltas por
  // [alergenosEnTexto] («frutos secos», «proteína de vaca»…).
  'fruto',
  'frutos',
  'seco',
  'secos',
  'cascara',
  'proteina',
  'proteinas',
  'vaca',
  'dioxido',
  'azufre',
  'clara',
};

/// RA3-ARQ-01: componentes de una alergia/intolerancia textual que
/// NO se resuelven a ningún alérgeno UE. Antes bastaba que UNA parte
/// resolviera: «alergia a la fresa y al pistacho» solo excluía
/// frutos de cáscara y la fresa se perdía sin bloqueo. Cada
/// componente (separado por coma/«y»/«e»/«ni») con contenido propio
/// debe resolver a un alérgeno; si no, se devuelve para bloquear
/// generar/sustituir hasta que el usuario lo resuelva en PERFIL o
/// descarte el dato. Un texto sin contenido («alergia») no devuelve
/// nada: lo resuelve el campo alérgeno guardado, si existe.
List<String> componentesAlergiaSinResolver(String texto) {
  final n = sinAcentosMinusculas(texto);
  final componentes = n
      .split(RegExp(r'[,;/]|\b(?:y|e|ni)\b'))
      .map((c) => c.trim())
      .where((c) => c.isNotEmpty);
  final sinResolver = <String>[];
  for (final componente in componentes) {
    if (alergenosEnTexto(componente).isNotEmpty) continue;
    final contenido = componente
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 3 && !_rellenoAlergia.contains(_raiz(t)))
        .where((t) => !_sinonimosAlergenos.containsKey(_raiz(t)))
        .toList();
    if (contenido.isNotEmpty) sinResolver.add(componente);
  }
  return sinResolver;
}

/// Alérgenos UE reconocidos en un texto libre. Coincidencia por
/// palabra completa (raíz singular), nunca por subcadena: «repollo»
/// no es «pollo» y «manifestaciones» no contiene ningún alérgeno.
Set<Alergeno> alergenosEnTexto(String texto) {
  final n = sinAcentosMinusculas(texto);
  final resultado = <Alergeno>{};
  for (final token in n.split(RegExp(r'[^a-z0-9]+'))) {
    if (token.isEmpty) continue;
    resultado.addAll(_sinonimosAlergenos[_raiz(token)] ?? const {});
  }
  if (RegExp(r'\bfrutos? (secos?|de cascara)\b').hasMatch(n)) {
    resultado.add(Alergeno.frutosDeCascara);
  }
  if (n.contains('dioxido de azufre')) resultado.add(Alergeno.sulfitos);
  if (RegExp(r'\bproteinas? de (la )?(leche|vaca)\b').hasMatch(n) ||
      n.contains('suero de leche')) {
    resultado.add(Alergeno.leche);
  }
  if (n.contains('clara de huevo')) resultado.add(Alergeno.huevo);
  return resultado;
}

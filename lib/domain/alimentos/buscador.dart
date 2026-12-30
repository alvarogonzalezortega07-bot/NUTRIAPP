/// Buscador de alimentos en español sobre la base USDA (en inglés).
/// Traduce los términos más habituales; también busca en inglés.
library;

import '../texto.dart';
import 'base_completa.dart';

/// Equivalencias español → inglés (términos USDA). Revisables y ampliables.
const _diccionario = <String, List<String>>{
  // Carnes y aves
  'pollo': ['chicken'], 'pechuga': ['breast'], 'muslo': ['thigh'],
  'pavo': ['turkey'], 'ternera': ['beef', 'veal'], 'vaca': ['beef'],
  'buey': ['beef'], 'cerdo': ['pork'], 'cordero': ['lamb'],
  'conejo': ['rabbit'], 'jamon': ['ham'], 'bacon': ['bacon'],
  'beicon': ['bacon'], 'salchicha': ['sausage', 'frankfurter'],
  'higado': ['liver'], 'carne': ['meat', 'beef'], 'picada': ['ground'],
  'lomo': ['loin'], 'costilla': ['rib'],
  // Pescados y mariscos
  'pescado': ['fish'], 'salmon': ['salmon'], 'atun': ['tuna'],
  'bacalao': ['cod'], 'merluza': ['hake'], 'sardina': ['sardine'],
  'caballa': ['mackerel'], 'trucha': ['trout'], 'lubina': ['sea bass', 'bass'],
  'dorada': ['sea bream', 'porgy'], 'gamba': ['shrimp'],
  'langostino': ['shrimp'], 'mejillon': ['mussel'], 'calamar': ['squid'],
  'pulpo': ['octopus'], 'almeja': ['clam'], 'anchoa': ['anchovy'],
  'boqueron': ['anchovy'],
  // Huevos y lácteos
  'huevo': ['egg'], 'clara': ['egg white', 'white'], 'yema': ['yolk'],
  'leche': ['milk'], 'yogur': ['yogurt'], 'queso': ['cheese'],
  'mantequilla': ['butter'], 'nata': ['cream'], 'kefir': ['kefir'],
  'desnatada': ['nonfat', 'skim'], 'semidesnatada': ['reduced fat'],
  'entera': ['whole'], 'griego': ['greek'],
  // Cereales, pan y tubérculos
  'arroz': ['rice'], 'integral': ['whole', 'brown'], 'pasta': ['pasta'],
  'espagueti': ['spaghetti'], 'macarron': ['macaroni'], 'pan': ['bread'],
  'avena': ['oat'], 'trigo': ['wheat'], 'maiz': ['corn'], 'harina': ['flour'],
  'quinoa': ['quinoa'], 'cebada': ['barley'], 'centeno': ['rye'],
  'cuscus': ['couscous'], 'galleta': ['cookie', 'cracker'],
  'cereales': ['cereal'], 'patata': ['potato'], 'papa': ['potato'],
  'boniato': ['sweet potato'], 'batata': ['sweet potato'],
  // Legumbres
  'lenteja': ['lentil'], 'garbanzo': ['chickpea'], 'alubia': ['bean'],
  'judia': ['bean'], 'frijol': ['bean'], 'soja': ['soy'], 'tofu': ['tofu'],
  'guisante': ['pea'], 'haba': ['broad bean', 'fava'],
  'cacahuete': ['peanut'], 'mani': ['peanut'],
  // Verduras y hortalizas
  'verdura': ['vegetable'], 'brocoli': ['broccoli'], 'espinaca': ['spinach'],
  'lechuga': ['lettuce'], 'tomate': ['tomato'], 'zanahoria': ['carrot'],
  'cebolla': ['onion'], 'ajo': ['garlic'], 'pimiento': ['pepper'],
  'calabacin': ['zucchini'], 'calabaza': ['pumpkin', 'squash'],
  'berenjena': ['eggplant'],
  'pepino': ['cucumber'],
  'coliflor': ['cauliflower'],
  'col': ['cabbage'], 'repollo': ['cabbage'], 'apio': ['celery'],
  'alcachofa': ['artichoke'], 'esparrago': ['asparagus'], 'puerro': ['leek'],
  'champinon': ['mushroom'], 'seta': ['mushroom'], 'remolacha': ['beet'],
  'judia verde': ['snap'], 'aceituna': ['olive'],
  'rucula': ['arugula'], 'kale': ['kale'],
  // Frutas
  'fruta': ['fruit'], 'manzana': ['apple'], 'platano': ['banana'],
  'naranja': ['orange'], 'mandarina': ['tangerine', 'mandarin'],
  'limon': ['lemon'], 'pera': ['pear'], 'uva': ['grape'],
  'fresa': ['strawberr'], 'frambuesa': ['raspberr'], 'arandano': ['blueberr'],
  'mora': ['blackberr'], 'cereza': ['cherr'], 'melocoton': ['peach'],
  'albaricoque': ['apricot'], 'ciruela': ['plum'], 'kiwi': ['kiwi'],
  'pina': ['pineapple'], 'mango': ['mango'], 'papaya': ['papaya'],
  'melon': ['melon', 'cantaloupe'], 'sandia': ['watermelon'],
  'higo': ['fig'], 'datil': ['date'], 'aguacate': ['avocado'],
  'coco': ['coconut'], 'pasa': ['raisin'], 'zumo': ['juice'],
  // Frutos secos y semillas
  'almendra': ['almond'], 'nuez': ['walnut'], 'nueces': ['walnut'],
  'avellana': ['hazelnut', 'filbert'], 'pistacho': ['pistachio'],
  'anacardo': ['cashew'], 'semilla': ['seed'], 'chia': ['chia'],
  'lino': ['flaxseed'], 'sesamo': ['sesame'], 'girasol': ['sunflower'],
  'pipa': ['sunflower seed', 'pumpkin seed'],
  // Grasas, dulces y bebidas
  'aceite': ['oil'], 'oliva': ['olive'], 'margarina': ['margarine'],
  'azucar': ['sugar'], 'miel': ['honey'], 'chocolate': ['chocolate'],
  'cacao': ['cocoa'], 'mermelada': ['jam', 'preserves'], 'cafe': ['coffee'],
  'infusion': ['tea'], 'agua': ['water'], 'vino': ['wine'], 'cerveza': ['beer'],
  'refresco': ['carbonated beverage', 'soda'],
  // Estados y preparaciones
  'crudo': ['raw'], 'cruda': ['raw'], 'cocido': ['cooked', 'boiled'],
  'cocida': ['cooked', 'boiled'], 'hervido': ['boiled'], 'asado': ['roasted'],
  'asada': ['roasted'], 'frito': ['fried'], 'frita': ['fried'],
  'plancha': ['grilled', 'broiled'], 'horno': ['baked', 'roasted'],
  'enlatado': ['canned'], 'congelado': ['frozen'], 'seco': ['dried', 'dry'],
};

/// Normalizador compartido (ARQ-34): minúsculas sin acentos.
String normalizar(String t) => sinAcentosMinusculas(t);

/// Palabras de un texto normalizado (solo letras y números).
List<String> palabras(String t) => normalizar(t)
    .split(RegExp(r'[^a-z0-9]+'))
    .where((w) => w.isNotEmpty)
    .toList();

const _sufijos = ['', 's', 'es', 'y', 'ies'];

/// Una palabra coincide con un término si es el término o su plural.
bool _coincidePalabra(String palabra, String termino) =>
    _sufijos.any((s) => palabra == '$termino$s');

/// ¿Aparece la expresión (una o varias palabras consecutivas)?
bool contieneExpresion(List<String> texto, String expresion) {
  final e = palabras(expresion);
  if (e.isEmpty) return false;
  for (var i = 0; i + e.length <= texto.length; i++) {
    var ok = true;
    for (var j = 0; j < e.length; j++) {
      if (!_coincidePalabra(texto[i + j], e[j])) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

/// Término de búsqueda: forma española (busca en el nombre en español) y
/// equivalencias en inglés (buscan en la descripción USDA). Un término sin
/// traducción se busca tal cual en ambos (permite buscar en inglés).
class _Termino {
  _Termino(String t)
      : espanol = t,
        ingles = _traducir(t);

  final String espanol;
  final List<String> ingles;

  /// PERF2-06: palabras de cada equivalencia, calculadas una vez.
  /// Antes contieneExpresion las re-derivaba (regex incluida) para
  /// cada uno de los ~7.800 alimentos en cada búsqueda síncrona.
  late final List<List<String>> inglesPalabras = [
    for (final e in ingles) palabras(e),
  ];
  late final List<String> espanolPalabras = palabras(espanol);

  static List<String> _traducir(String t) {
    final directo = _diccionario[t];
    if (directo != null) return directo;
    String? singular;
    if (t.endsWith('es') && t.length > 4) {
      singular = t.substring(0, t.length - 2);
    }
    if (singular == null || !_diccionario.containsKey(singular)) {
      if (t.endsWith('s') && t.length > 3) {
        singular = t.substring(0, t.length - 1);
      }
    }
    return _diccionario[singular] ?? [t];
  }

  bool coincide(List<String> nombreEs, List<String> descripcion) =>
      _contienePalabras(nombreEs, espanolPalabras) ||
      inglesPalabras.any((e) => _contienePalabras(descripcion, e));
}

/// ¿Aparece la expresión (palabras ya derivadas) consecutiva?
bool _contienePalabras(List<String> texto, List<String> expresion) {
  if (expresion.isEmpty) return false;
  for (var i = 0; i + expresion.length <= texto.length; i++) {
    var ok = true;
    for (var j = 0; j < expresion.length; j++) {
      if (!_coincidePalabra(texto[i + j], expresion[j])) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

class BuscadorAlimentos {
  /// PERF2-06: una instancia por base (índice reutilizado entre
  /// aperturas del buscador; construirlo costaba ~135 ms en VM).
  factory BuscadorAlimentos(BaseCompleta base) =>
      _instancias[base] ??= BuscadorAlimentos._(base);

  BuscadorAlimentos._(this.base)
      : _es = [for (final a in base.alimentos) palabras(a.nombreEs ?? '')],
        _en = [for (final a in base.alimentos) palabras(a.descripcion)] {
    for (var i = 0; i < base.alimentos.length; i++) {
      for (final w in _es[i].toSet()) {
        (_indiceEs[w] ??= []).add(i);
      }
      for (final w in _en[i].toSet()) {
        (_indiceEn[w] ??= []).add(i);
      }
    }
  }

  static final _instancias = Expando<BuscadorAlimentos>();

  final BaseCompleta base;
  final List<List<String>> _es;
  final List<List<String>> _en;

  /// Índice invertido palabra → alimentos (PERF2-06).
  final Map<String, List<int>> _indiceEs = {};
  final Map<String, List<int>> _indiceEn = {};

  /// Candidatos de un término según el índice: alimentos con alguna
  /// palabra igual al término o su plural, en español o en inglés.
  /// Es un superconjunto de las coincidencias reales (las expresiones
  /// de varias palabras se verifican después con [coincide]).
  Set<int> _candidatos(_Termino t) {
    final salida = <int>{};
    void anadir(Map<String, List<int>> indice, String termino) {
      for (final sufijo in _sufijos) {
        final lista = indice['$termino$sufijo'];
        if (lista != null) salida.addAll(lista);
      }
    }

    if (t.espanolPalabras.isNotEmpty) {
      anadir(_indiceEs, t.espanolPalabras.first);
    }
    for (final e in t.inglesPalabras) {
      if (e.isNotEmpty) anadir(_indiceEn, e.first);
    }
    return salida;
  }

  /// Devuelve hasta [limite] alimentos que contienen todos los términos.
  /// Primero los nombres en español verificados (los habituales de la dieta
  /// mediterránea antes que los ocasionales), luego los crudos y las
  /// descripciones más cortas.
  List<AlimentoCompleto> buscar(String consulta, {int limite = 60}) {
    final p = palabras(consulta);
    if (p.isEmpty || p.join().length < 2) return const [];
    final terminos = <_Termino>[];
    for (var i = 0; i < p.length; i++) {
      if (i + 1 < p.length && _diccionario.containsKey('${p[i]} ${p[i + 1]}')) {
        terminos.add(_Termino('${p[i]} ${p[i + 1]}'));
        i++;
      } else {
        terminos.add(_Termino(p[i]));
      }
    }
    // PERF2-06: intersección de candidatos por índice en vez de
    // barrer los ~7.800 alimentos con regex por término.
    Set<int>? candidatos;
    for (final t in terminos) {
      final c = _candidatos(t);
      candidatos = candidatos == null ? c : candidatos.intersection(c);
      if (candidatos.isEmpty) return const [];
    }
    final resultados = <(int, AlimentoCompleto)>[];
    for (final i in candidatos!) {
      if (terminos.every((t) => t.coincide(_es[i], _en[i]))) {
        final a = base.alimentos[i];
        final puntos = (a.nombreEs != null ? 0 : 1000) +
            (3 - (a.frecuencia ?? 3)) * 300 +
            (_en[i].contains('raw') ? 0 : 200) +
            (a.nombreEs != null ? _es[i].length : _en[i].length) * 10;
        resultados.add((puntos, a));
      }
    }
    resultados.sort((x, y) {
      final c = x.$1.compareTo(y.$1);
      // ARQ-36: desempate determinista (sort no estable).
      return c != 0 ? c : x.$2.fdcId.compareTo(y.$2.fdcId);
    });
    return [for (final r in resultados.take(limite)) r.$2];
  }
}

/// IA-25: grounding de las salidas narrativas (asistente, narrativa
/// clínica e interpretación del IMC).
///
/// La IA solo redacta sobre datos ya validados: se rechaza el texto con
/// inglés filtrado o jerga nativa, con cifras que no estén en la fuente,
/// con dosis o prescripciones y con diagnósticos no fundamentados en la
/// fuente. Lo rechazado no se muestra ni se guarda en caché.
library;

import 'errores_ia.dart';

class ResultadoValidacionNarrativa {
  const ResultadoValidacionNarrativa(this.motivos);

  final List<String> motivos;
  bool get valida => motivos.isEmpty;
}

final _numero = RegExp(r'-?\d{1,3}(?:\.\d{3})+(?:,\d+)?|-?\d+(?:[.,]\d+)?');

/// IA2-17/RA-30: «1.234» es miles en formato español, no 1,234.
double? _valorCifra(String s) {
  if (RegExp(r'^-?\d{1,3}(\.\d{3})+(,\d+)?$').hasMatch(s)) {
    return double.tryParse(s.replaceAll('.', '').replaceAll(',', '.'));
  }
  return double.tryParse(s.replaceAll(',', '.'));
}

List<(double, int)> _cifras(String texto) => [
      for (final m in _numero.allMatches(texto))
        if (_valorCifra(m.group(0)!) case final v?)
          (
            v,
            m.group(0)!.contains(',')
                ? m.group(0)!.split(',').last.length
                : (RegExp(r'^-?\d+\.\d+$').hasMatch(m.group(0)!) &&
                        !RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(m.group(0)!)
                    ? m.group(0)!.split('.').last.length
                    : 0),
          ),
    ];

/// RA3-IA-19: contexto clínico alrededor de una cifra pequeña. Un
/// entero pequeño de redacción («comentario 1», «2 o 3 emojis») no es
/// un dato; «tu glucosa es 5» o «pierde 8 kg» sí y deben fundamentar.
final _contextoClinicoCifra = RegExp(
  r'glucosa|colesterol|triglic|ferritina|hemoglobina|creatinina|potasio|'
  r'sodio|vitamina|imc|peso|kg|mg|mcg|µg|μg|mmol|ng/ml|g/dl|kcal|'
  r'dosis|comprimido|cápsula|capsula|pastilla|gramos?\b|%|por ciento',
  caseSensitive: false,
);

bool _cifraFundamentada(double valor, int decimales, List<double> fuente) {
  final tolerancia = decimales == 0
      ? 0.51
      : 0.5 * (1 / [1, 10, 100, 1000][decimales.clamp(0, 3)]) + 0.001;
  return fuente.any((f) => (f - valor).abs() <= tolerancia);
}

const _ingles = {
  'the',
  'and',
  'your',
  'you',
  'with',
  'this',
  'that',
  'from',
  'have',
  'should',
  'please',
  'based',
  'results',
  'health',
  'however',
  'therefore',
  'because',
  'without',
  'within',
  'about',
};

bool _inglesFiltrado(String texto) {
  final palabras = RegExp(r"[A-Za-z']+")
      .allMatches(texto.toLowerCase())
      .map((m) => m.group(0)!)
      .toSet();
  return palabras.intersection(_ingles).length >= 3;
}

final _prescripcion = RegExp(
  r'\b(debes|deberías|tienes que|hay que|conviene|es recomendable|te conviene)\s+(tomar|administrar|aumentar|reducir|suspender|dejar de tomar)\b'
  r'|\b(aumenta|reduce|suspende|interrumpe)\s+(la\s+)?dosis\b'
  r'|\btoma\s+\d'
  r'|\b(empieza|comienza|inicia)\s+(con|a tomar)\b'
  r'|\bse\s+te\s+recomienda\s+(tomar|un\s+medicamento)'
  // RA3-IA-19: imperativos y recomendaciones sin «debes» delante.
  r'|\b(te recomiendo|te aconsejo|sería bueno que|convendría)\b[^.]{0,40}\b(tomar|medicamento|suplemento|comprimido|cápsula|capsula)\b'
  r'|\b(deja de tomar|suspende|interrumpe|duplica|triplica|reduce a la mitad)\b[^.]{0,30}\b(dosis|medicamento|tratamiento|comprimidos?|cápsulas?|capsulas?)\b'
  r'|\b(sin receta|por tu cuenta)\b[^.]{0,30}\b(toma|tomar|medicamento|suplemento)\b',
  caseSensitive: false,
);

/// IA2-17/RA-30: dosis con número en letra o en gramos.
final _dosisLetra = RegExp(
  r'\b(un|una|dos|tres|cuatro|cinco|seis|medio|media)\s+'
  r'(comprimidos?|cápsulas?|capsulas?|pastillas?|gramos?)\b'
  r'|\b\d+(?:[.,]\d+)?\s*(gramos?|g)\s+(de|al día|diarios?)\b',
  caseSensitive: false,
);

final _dosis = RegExp(
  r'(\d+(?:[.,]\d+)?)\s*(mg|mcg|µg|μg|ui|ml|comprimidos?|cápsulas?|capsulas?|pastillas?)\b',
  caseSensitive: false,
);

final _diagnostico = RegExp(
  r'\b(tienes|padeces|sufres de|se te diagnostica|tu diagnóstico es|presentas|esto es|tu caso es de|se trata de|es un caso de)\s+([a-záéíóúñ]+(?:\s+[a-záéíóúñ]+){0,2})',
  caseSensitive: false,
);

/// Valida [texto] contra [fuente] (la instrucción con los datos validados).
ResultadoValidacionNarrativa validarNarrativa(
  String texto, {
  required String fuente,
}) {
  final motivos = <String>[];
  final t = texto.trim();
  if (t.isEmpty) motivos.add('respuesta vacía');
  if (t.startsWith('{') || t.startsWith('[')) {
    motivos.add('respuesta en formato de datos, no narrativa');
  }
  if (contieneJergaNativaIa(t)) motivos.add('jerga nativa filtrada');
  if (_inglesFiltrado(t)) motivos.add('inglés filtrado');
  if (_prescripcion.hasMatch(t)) {
    motivos.add('prescripción o dosis no fundamentada');
  }
  final fuenteMinuscula = fuente.toLowerCase();
  for (final m in _dosis.allMatches(t)) {
    final dosis = m.group(0)!.toLowerCase().replaceAll(' ', '');
    final enFuente = fuenteMinuscula.replaceAll(' ', '').contains(dosis) ||
        fuenteMinuscula.contains(m.group(0)!.toLowerCase());
    if (!enFuente) motivos.add('dosis no presente en la fuente: ${m.group(0)}');
  }
  for (final m in _dosisLetra.allMatches(t)) {
    if (!fuenteMinuscula.contains(m.group(0)!.toLowerCase())) {
      motivos.add('dosis no presente en la fuente: ${m.group(0)}');
    }
  }
  for (final m in _diagnostico.allMatches(t)) {
    final condicion = (m.group(2) ?? '').trim().toLowerCase();
    // RA3-IA-19: todos los tokens de contenido de la condición deben
    // estar en la fuente; antes bastaba la primera palabra («diabetes»
    // en la fuente fundamentaba «diabetes insípida» inventada).
    const vacias = {'de', 'la', 'el', 'en', 'con', 'a', 'una', 'un'};
    // La condición termina en la primera conjunción («diabetes y debes
    // cuidarte» no exige «debes» en la fuente).
    final segmento =
        condicion.split(RegExp(r'\s+(y|pero|que|porque)\s+')).first;
    final tokens = segmento
        .split(RegExp(r'[^a-záéíóúñ]+'))
        .where((w) => w.length >= 3 && !vacias.contains(w));
    if (tokens.any((w) => !fuenteMinuscula.contains(w))) {
      motivos.add('diagnóstico no fundamentado: $condicion');
    }
  }
  final cifrasFuente = [for (final (v, _) in _cifras(fuente)) v];
  for (final m in _numero.allMatches(t)) {
    final valor = _valorCifra(m.group(0)!);
    if (valor == null) continue;
    final decimales =
        m.group(0)!.contains(',') ? m.group(0)!.split(',').last.length : 0;
    if (_cifraFundamentada(valor, decimales, cifrasFuente)) continue;
    // Entero pequeño sin contexto clínico: conteo de redacción.
    if (decimales == 0 && valor >= 0 && valor <= 10) {
      final desde = (m.start - 40).clamp(0, t.length);
      final hasta = (m.end + 40).clamp(0, t.length);
      if (!_contextoClinicoCifra.hasMatch(t.substring(desde, hasta))) {
        continue;
      }
    }
    motivos.add('cifra no presente en la fuente: $valor');
  }
  return ResultadoValidacionNarrativa(motivos);
}

bool narrativaValida(String texto, {required String fuente}) =>
    validarNarrativa(texto, fuente: fuente).valida;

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

final _numero = RegExp(r'-?\d+(?:[.,]\d+)?');

List<(double, int)> _cifras(String texto) => [
      for (final m in _numero.allMatches(texto))
        if (double.tryParse(m.group(0)!.replaceAll(',', '.')) case final v?)
          (
            v,
            m.group(0)!.contains(',') || m.group(0)!.contains('.')
                ? m.group(0)!.split(RegExp(r'[.,]')).last.length
                : 0,
          ),
    ];

bool _cifraFundamentada(double valor, int decimales, List<double> fuente) {
  // Enteros pequeños de redacción («2 a 4 frases», «1 o 2 emojis») no son
  // datos clínicos; las dosis se controlan aparte.
  if (decimales == 0 && valor >= 0 && valor <= 10) return true;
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
  r'\b(debes|deberías|tienes que|hay que)\s+(tomar|administrar|aumentar|reducir|suspender|dejar de tomar)\b'
  r'|\b(aumenta|reduce|suspende|interrumpe)\s+(la\s+)?dosis\b'
  r'|\btoma\s+\d'
  r'|\bse\s+te\s+recomienda\s+(tomar|un\s+medicamento)',
  caseSensitive: false,
);

final _dosis = RegExp(
  r'(\d+(?:[.,]\d+)?)\s*(mg|mcg|µg|μg|ui|ml|comprimidos?|cápsulas?|capsulas?|pastillas?)\b',
  caseSensitive: false,
);

final _diagnostico = RegExp(
  r'\b(tienes|padeces|sufres de|se te diagnostica|tu diagnóstico es|presentas)\s+([a-záéíóúñ]+(?:\s+[a-záéíóúñ]+){0,2})',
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
  for (final m in _diagnostico.allMatches(t)) {
    final condicion = (m.group(2) ?? '').trim().toLowerCase();
    final primera = condicion.split(' ').first;
    if (primera.isNotEmpty && !fuenteMinuscula.contains(primera)) {
      motivos.add('diagnóstico no fundamentado: $condicion');
    }
  }
  final cifrasFuente = [for (final (v, _) in _cifras(fuente)) v];
  for (final (valor, decimales) in _cifras(t)) {
    if (!_cifraFundamentada(valor, decimales, cifrasFuente)) {
      motivos.add('cifra no presente en la fuente: $valor');
    }
  }
  return ResultadoValidacionNarrativa(motivos);
}

bool narrativaValida(String texto, {required String fuente}) =>
    validarNarrativa(texto, fuente: fuente).valida;

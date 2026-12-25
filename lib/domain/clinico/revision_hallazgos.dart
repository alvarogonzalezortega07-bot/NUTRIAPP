/// Revisión determinista de hallazgos: conflictos, críticos, negaciones.
/// Dart puro. La IA propone; aquí se decide qué puede entrar en la dieta.
library;

import '../texto.dart';
import 'analitos.dart';
import 'documento_clinico.dart';
import 'evaluacion_clinica.dart';
import 'pipeline_documental.dart';

class ConflictoHallazgo {
  const ConflictoHallazgo({
    required this.clave,
    required this.motivo,
    required this.paginas,
  });

  final String clave;
  final String motivo;
  final List<int> paginas;
}

/// Mismo analito con valores incompatibles en el mismo documento.
List<ConflictoHallazgo> detectarConflictos(List<Hallazgo> hallazgos) {
  final porAnalito = <String, List<Hallazgo>>{};
  for (final h in hallazgos) {
    if (h.descartado || h.tipo != TipoHallazgo.resultado) continue;
    final a = identificarAnalito(h.analito ?? h.texto);
    if (a == null || h.valor == null) continue;
    porAnalito.putIfAbsent(a.clave, () => []).add(h);
  }
  final conflictos = <ConflictoHallazgo>[];
  for (final e in porAnalito.entries) {
    if (e.value.length < 2) continue;
    final valores = <double>[];
    for (final h in e.value) {
      final a = identificarAnalito(h.analito ?? h.texto)!;
      final conv = convertir(a, h.valor!, h.unidad ?? a.unidad);
      if (conv != null) valores.add(conv);
    }
    if (valores.length < 2) continue;
    final min = valores.reduce((a, b) => a < b ? a : b);
    final max = valores.reduce((a, b) => a > b ? a : b);
    if (min > 0 && (max - min) / min > 0.15) {
      conflictos.add(
        ConflictoHallazgo(
          clave: e.key,
          motivo: 'Valores contradictorios de ${e.key}: $min frente a $max.',
          paginas: [for (final h in e.value) h.pagina],
        ),
      );
    }
  }
  return conflictos;
}

bool esHallazgoCritico(Hallazgo h) {
  if (h.descartado || h.tipo != TipoHallazgo.resultado) return false;
  final a = identificarAnalito(h.analito ?? h.texto);
  if (a == null || h.valor == null) return false;
  final conv = convertir(a, h.valor!, h.unidad ?? '');
  if (conv == null) return true;
  final (nivel, _, _, _) = evaluarValor(a, conv, h.refMin, h.refMax);
  return nivel == Nivel.alerta;
}

bool requiereProfesional(Hallazgo h) {
  if (!esHallazgoCritico(h)) return false;
  final a = identificarAnalito(h.analito ?? h.texto);
  if (a == null || h.valor == null) return false;
  final conv = convertir(a, h.valor!, h.unidad ?? '');
  if (conv == null) return false;
  return switch (a.clave) {
    'glucosa' => conv >= 126,
    'hba1c' => conv >= 6.5,
    'trigliceridos' => conv >= 500,
    'ferritina' => conv < 15,
    'filtrado_glomerular' => conv < 60,
    'vitamina_d' => conv < 12,
    _ => true,
  };
}

List<Hallazgo> revisarHallazgos(List<Hallazgo> hallazgos, {String? documento}) {
  final conflictos = detectarConflictos(hallazgos);
  final clavesConflicto = {for (final c in conflictos) c.clave};
  return [
    for (final h in hallazgos)
      _revisarUno(h, clavesConflicto, documento: documento),
  ];
}

Hallazgo _revisarUno(Hallazgo h, Set<String> conflictos, {String? documento}) {
  var certeza = h.certeza;
  var pendiente = h.pendienteRevision;
  var motivo = h.motivoRevision;
  var negado = h.negado;
  if (hallazgoNegado(h.cita ?? '') || hallazgoNegado(h.texto)) {
    negado = true;
    certeza = CertezaHallazgo.literal;
    motivo ??= 'El documento niega este hallazgo; no se aplica a la dieta.';
  }
  if (h.tipo == TipoHallazgo.resultado) {
    final a = identificarAnalito(h.analito ?? h.texto);
    final conv = (a == null || h.valor == null)
        ? null
        : convertir(a, h.valor!, h.unidad ?? '');
    if (a == null || conv == null) {
      certeza = CertezaHallazgo.incertidumbre;
      pendiente = true;
      motivo ??= 'Analito o unidad no reconocidos: revisar antes de usar.';
    } else if (esHallazgoCritico(h)) {
      pendiente = true;
      motivo ??= requiereProfesional(h)
          ? 'Valor crítico. Confírmalo y, si procede, consúltalo con un profesional sanitario.'
          : 'Valor fuera de rango: confírmalo antes de usarlo en la dieta.';
    }
    if (a != null && conflictos.contains(a.clave)) {
      pendiente = true;
      certeza = CertezaHallazgo.incertidumbre;
      motivo = 'Hay valores contradictorios de ${a.nombre} en el documento.';
    }
  }
  if ((h.tipo == TipoHallazgo.alergia || h.tipo == TipoHallazgo.intolerancia) &&
      negado) {
    pendiente = false;
  }
  if (contieneIntentoInyeccion(h.texto)) {
    pendiente = true;
    certeza = CertezaHallazgo.incertidumbre;
    motivo =
        'El texto parece una instrucción incrustada; se trata solo como contenido.';
  }
  return h.copiar(
    certeza: certeza,
    pendienteRevision: pendiente && !h.confirmado && !h.descartado,
    motivoRevision: motivo,
    negado: negado,
    documento: documento ?? h.documento,
  );
}

bool hallazgoUsableEnDieta(Hallazgo h) =>
    !h.descartado && !h.negado && (!h.pendienteRevision || h.confirmado);

List<Hallazgo> hallazgosPendientesRevision(List<DocumentoClinico> docs) => [
      for (final d in docs)
        if (d.estado == EstadoAnalisis.analizado && !d.excluidoPorUsuario)
          for (final h in d.hallazgos)
            if (h.pendienteRevision && !h.confirmado && !h.descartado) h,
    ];

/// IA-29/IA-28/IA-30: fundamentación determinista contra la fuente.
///
/// Ningún hallazgo de la IA entra en perfil/dieta si su nombre (y su valor,
/// en resultados) no aparece en el texto del folio atribuido o de otro
/// folio del bloque. Si aparece en otro folio, se reatribuye a ese folio.
/// La cita literal y la negación se toman de la frase de la fuente, nunca
/// del resumen del modelo. Lo no fundamentado queda pendiente de
/// confirmación explícita del usuario.
List<Hallazgo> fundamentarHallazgos(
  List<Hallazgo> hallazgos,
  Map<int, String> fuentesPorPagina,
) {
  return [
    for (final h in hallazgos) _fundamentarUno(h, fuentesPorPagina),
  ];
}

/// IA-29: visión sin texto fuente (OCR falló o no hay OCR): nada se da por
/// fundamentado; todo queda pendiente de confirmación del usuario.
List<Hallazgo> hallazgosSinFuenteVerificable(List<Hallazgo> hallazgos) => [
      for (final h in hallazgos)
        if (h.confirmado || h.descartado)
          h
        else
          h.copiar(
            pendienteRevision: true,
            certeza: CertezaHallazgo.incertidumbre,
            motivoRevision: 'Leído de la imagen sin texto verificable (IA-29): '
                'confírmalo antes de usarlo en la dieta.',
          ),
    ];

const _vacias = {
  'para',
  'con',
  'sin',
  'por',
  'del',
  'las',
  'los',
  'una',
  'uno',
  'que',
  'como',
  'cada',
  'sobre',
  'entre',
  'desde',
  'hasta',
  'segun',
  'ante',
  'tras',
  'durante',
  'mediante',
  'alergia',
  'alergias',
  'intolerancia',
  'intolerancias',
  'diagnostico',
  'tratamiento',
  'medicacion',
};

List<String> _tokensContenido(String texto) => [
      for (final w in normalizarTexto(texto).split(' '))
        if ((w.length >= 4 && !_vacias.contains(w)) ||
            RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(w))
          w,
    ];

bool _tokenEnFuente(String token, List<String> palabrasFuente) {
  for (final w in palabrasFuente) {
    if (w == token) return true;
    // Raíz común: «hipertensión» frente a «hipertensiva», «celiaco»/«celiaquia»
    // comparten prefijo largo; se exige prefijo de al menos 6 letras.
    final n = token.length < w.length ? token.length : w.length;
    if (n >= 6 && token.substring(0, 6) == w.substring(0, 6)) return true;
  }
  return false;
}

bool _valorEnFuente(double valor, String fuente) {
  for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(fuente)) {
    final v = double.tryParse(m.group(0)!.replaceAll(',', '.'));
    if (v == null) continue;
    final tol = valor.abs() * 0.001 + 0.001;
    if ((v - valor).abs() <= tol) return true;
  }
  return false;
}

List<String> _frases(String fuente) => [
      for (final linea in fuente.split('\n'))
        for (final frase in linea.split(RegExp(r'(?<=[.;])\s+')))
          if (frase.trim().isNotEmpty) frase.trim(),
    ];

String? _citaEn(String fuente, List<String> tokens) {
  String? mejor;
  var mejorPuntos = 0;
  for (final frase in _frases(fuente)) {
    final palabras = normalizarTexto(frase).split(' ');
    final puntos = tokens.where((t) => _tokenEnFuente(t, palabras)).length;
    if (puntos > mejorPuntos) {
      mejorPuntos = puntos;
      mejor = frase;
    }
  }
  if (mejor == null || mejorPuntos == 0) return null;
  return mejor.length <= 280 ? mejor : '${recortarSinRomper(mejor, 277)}…';
}

bool _fundamentadoEn(Hallazgo h, String fuente) {
  final palabras = normalizarTexto(fuente).split(' ');
  if (h.tipo == TipoHallazgo.resultado) {
    final a = identificarAnalito(h.analito ?? h.texto);
    final nombres = <String>[
      h.texto,
      if (a != null) a.nombre,
      if (a != null) ...a.sinonimos,
    ];
    final nombreOk = nombres.any((n) {
      final tokens = _tokensContenido(n);
      return tokens.isNotEmpty &&
          tokens.every((t) => _tokenEnFuente(t, palabras));
    });
    if (!nombreOk) return false;
    if (h.valor != null && !_valorEnFuente(h.valor!, fuente)) return false;
    return true;
  }
  final tokens = _tokensContenido(h.texto);
  if (tokens.isEmpty) return false;
  return tokens.every((t) => _tokenEnFuente(t, palabras));
}

Hallazgo _fundamentarUno(Hallazgo h, Map<int, String> fuentes) {
  if (h.confirmado || h.descartado) return h;
  // La lectura determinista del motor ya trae cita literal de la fuente.
  if (h.certeza == CertezaHallazgo.literal && (h.cita?.isNotEmpty ?? false)) {
    return h;
  }
  final orden = <int>[
    if (fuentes.containsKey(h.pagina)) h.pagina,
    for (final p in fuentes.keys.toList()..sort())
      if (p != h.pagina) p,
  ];
  for (final pagina in orden) {
    final fuente = fuentes[pagina]!;
    if (!_fundamentadoEn(h, fuente)) continue;
    final cita = _citaEn(fuente, _tokensContenido(h.texto)) ??
        _citaEn(fuente, [normalizarTexto(h.texto).split(' ').first]);
    final negado = h.negado ||
        (cita != null && hallazgoNegado(cita)) ||
        _negacionEnFuente(h, fuente);
    return h.copiar(
      pagina: pagina,
      cita: cita,
      negado: negado,
      certeza: CertezaHallazgo.literal,
      pendienteRevision: negado ? false : h.pendienteRevision,
      motivoRevision: negado
          ? 'La fuente lo niega (IA-30): no se aplica a la dieta.'
          : h.motivoRevision,
    );
  }
  return h.copiar(
    pendienteRevision: true,
    certeza: CertezaHallazgo.incertidumbre,
    motivoRevision:
        'No se encontró en el texto del documento (IA-29): puede ser un '
        'error de lectura. Confírmalo antes de usarlo en la dieta.',
  );
}

/// Negación en la misma línea de la fuente que menciona el hallazgo.
bool _negacionEnFuente(Hallazgo h, String fuente) {
  final tokens = _tokensContenido(h.texto);
  if (tokens.isEmpty) return false;
  for (final frase in _frases(fuente)) {
    final palabras = normalizarTexto(frase).split(' ');
    final menciona = tokens.any((t) => _tokenEnFuente(t, palabras));
    if (menciona && hallazgoNegado(frase)) return true;
  }
  return false;
}

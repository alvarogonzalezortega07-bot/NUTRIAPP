/// Revisión determinista de hallazgos: conflictos, críticos, negaciones.
/// Dart puro. La IA propone; aquí se decide qué puede entrar en la dieta.
library;

import '../texto.dart';
import 'alergenos_texto.dart';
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
  // RA-06: la negación de la cita solo cuenta si es local al hallazgo
  // (una negación de otro concepto en la misma línea no lo niega), y
  // «no se descarta…» no niega: deja el hallazgo pendiente, sin
  // revocar nada anterior.
  final tokens = _tokensContenido(h.texto);
  final ambigua = !negado &&
      (negacionAmbigua(h.texto) ||
          (h.cita != null &&
              negacionAmbigua(h.cita!) &&
              _tokensEnFrase(tokens, h.cita!)));
  if (!negado &&
      (hallazgoNegado(h.texto) ||
          (h.cita != null && hallazgoNegadoEnContexto(h.cita!, tokens)))) {
    negado = true;
    certeza = CertezaHallazgo.literal;
    motivo ??= 'El documento niega este hallazgo; no se aplica a la dieta.';
  }
  if (ambigua && !negado) {
    pendiente = true;
    certeza = CertezaHallazgo.incertidumbre;
    motivo ??= 'El documento no lo descarta ni lo confirma («no se descarta…», '
        'RA-06): confírmalo o descártalo antes de usarlo en la dieta.';
  }
  // RA-01: alergia/intolerancia que no se resuelve a un alérgeno UE
  // (ni por el campo guardado ni por el catálogo de sinónimos sobre
  // el texto) queda pendiente y bloquea la generación: confirmarla
  // no basta, porque sin alérgeno no hay exclusión garantizable.
  if ((h.tipo == TipoHallazgo.alergia || h.tipo == TipoHallazgo.intolerancia) &&
      !negado &&
      h.alergeno == null &&
      alergenosEnTexto(h.texto).isEmpty) {
    pendiente = true;
    certeza = CertezaHallazgo.incertidumbre;
    motivo = 'Alergia/intolerancia no resuelta a un alérgeno conocido '
        '(RA-01): no se puede garantizar su exclusión. Marca el '
        'alérgeno en PERFIL y descarta este dato, o descártalo si es '
        'un error de lectura.';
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
  final sinResolver =
      (h.tipo == TipoHallazgo.alergia || h.tipo == TipoHallazgo.intolerancia) &&
          !negado &&
          h.alergeno == null &&
          alergenosEnTexto(h.texto).isEmpty;
  return h.copiar(
    certeza: certeza,
    // RA-01: la alergia sin resolver sigue pendiente aunque el
    // usuario la confirme: confirmar el texto no crea la exclusión.
    pendienteRevision: (pendiente && !h.confirmado && !h.descartado) ||
        (sinResolver && !h.descartado),
    motivoRevision: motivo,
    negado: negado,
    documento: documento ?? h.documento,
  );
}

bool hallazgoUsableEnDieta(Hallazgo h) =>
    !h.descartado &&
    !h.negado &&
    (!h.pendienteRevision || h.confirmado) &&
    // RA-01/RA-06: ni la alergia sin resolver ni la negación ambigua
    // sin confirmar entran en la dieta aunque el resto esté en orden.
    !hallazgoBloqueaDieta(h);

/// RA-01/RA-06: además de los pendientes marcados, bloquean la
/// generación las alergias sin resolver (aunque estén confirmadas:
/// sin alérgeno no hay exclusión) y las negaciones ambiguas legadas
/// («no se descarta…») aún sin confirmar ni descartar.
bool hallazgoBloqueaDieta(Hallazgo h) {
  if (h.descartado || h.negado) return false;
  if (h.pendienteRevision && !h.confirmado) return true;
  if ((h.tipo == TipoHallazgo.alergia || h.tipo == TipoHallazgo.intolerancia) &&
      h.alergeno == null &&
      alergenosEnTexto(h.texto).isEmpty &&
      !hallazgoNegado(h.texto)) {
    return true;
  }
  if (!h.confirmado &&
      (negacionAmbigua(h.texto) ||
          (h.cita != null && negacionAmbigua(h.cita!)))) {
    return true;
  }
  return false;
}

List<Hallazgo> hallazgosPendientesRevision(List<DocumentoClinico> docs) => [
      for (final d in docs)
        if (d.estado == EstadoAnalisis.analizado && !d.excluidoPorUsuario)
          for (final h in d.hallazgos)
            if (hallazgoBloqueaDieta(h)) h,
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
  // IA2-11: las filas de cada fuente se parten y normalizan UNA vez por
  // bloque. Antes cada hallazgo re-partía y renormalizaba todas las
  // filas de todos los folios (30 hallazgos × 60 filas por bloque, en
  // el isolate de UI). El resultado es idéntico.
  final filasPorPagina = {
    for (final e in fuentesPorPagina.entries)
      e.key: [for (final fila in _filas(e.value)) _FilaFuente(fila)],
  };
  return [for (final h in hallazgos) _fundamentarUno(h, filasPorPagina)];
}

/// Fila de la fuente con todo lo que la fundamentación necesita ya
/// calculado: palabras canónicas, valores numéricos y unidad pegada.
class _FilaFuente {
  _FilaFuente(this.texto)
      : palabras = normalizarTexto(texto).split(' '),
        valores = [
          for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(texto))
            double.tryParse(m.group(0)!.replaceAll(',', '.')),
        ],
        unidadPegada = normalizarUnidad(texto.replaceAll(' ', ''));

  final String texto;
  final List<String> palabras;
  final List<double?> valores;
  final String unidadPegada;

  late final Set<String> canonicas = {
    for (final w in palabras) _canonico(w),
  };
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
        if ((w.length >= 3 && !_vacias.contains(w)) ||
            RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(w))
          w,
    ];

/// RA-05: raíces controladas (lista cerrada). Antes bastaba un
/// prefijo común de 6 letras: «proteina» fundamentaba «proteinuria»
/// y «creatinina» fundamentaba «creatina». Ahora el token debe ser
/// exacto, su plural/singular, o una variante de esta lista.
const _raicesControladas = <String, String>{
  'hipertension': 'hipertension',
  'hipertensiva': 'hipertension',
  'hipertensivo': 'hipertension',
  'celiaquia': 'celiaquia',
  'celiaco': 'celiaquia',
  'celiaca': 'celiaquia',
  'diabetes': 'diabetes',
  'diabetico': 'diabetes',
  'diabetica': 'diabetes',
  'alergia': 'alergia',
  'alergico': 'alergia',
  'alergica': 'alergia',
  'intolerancia': 'intolerancia',
  'intolerante': 'intolerancia',
  'anemia': 'anemia',
  'anemico': 'anemia',
  'anemica': 'anemia',
  'ferropenia': 'ferropenia',
  'ferropenico': 'ferropenia',
  'ferropenica': 'ferropenia',
  'dislipemia': 'dislipemia',
  'dislipidemia': 'dislipemia',
  'hipercolesterolemia': 'hipercolesterolemia',
  'hipertrigliceridemia': 'hipertrigliceridemia',
  'hipotiroidismo': 'hipotiroidismo',
  'hipertiroidismo': 'hipertiroidismo',
};

String _singular(String w) {
  if (w.endsWith('ces') && w.length > 4) {
    return '${w.substring(0, w.length - 3)}z';
  }
  if (w.endsWith('es') && w.length > 5) return w.substring(0, w.length - 2);
  if (w.endsWith('s') && w.length > 4) return w.substring(0, w.length - 1);
  return w;
}

String _canonico(String w) {
  final s = _singular(w);
  return _raicesControladas[s] ?? _raicesControladas[w] ?? s;
}

bool _tokenEnPalabras(String token, List<String> palabras) {
  final objetivo = _canonico(token);
  return palabras.any((w) => _canonico(w) == objetivo);
}

bool _tokenEnFila(String token, _FilaFuente fila) =>
    fila.canonicas.contains(_canonico(token));

bool _tokensEnFrase(List<String> tokens, String frase) {
  if (tokens.isEmpty) return false;
  final palabras = normalizarTexto(frase).split(' ');
  return tokens.every((t) => _tokenEnPalabras(t, palabras));
}

bool _valorEnLinea(double valor, _FilaFuente fila) {
  for (final v in fila.valores) {
    if (v == null) continue;
    final tol = valor.abs() * 0.001 + 0.001;
    if ((v - valor).abs() <= tol) return true;
  }
  return false;
}

/// Unidad presente en la línea (normalizada: «mg/dL» ≡ «mg/dl»).
/// Sin unidad declarada en el hallazgo no se exige nada; con unidad,
/// debe aparecer en la misma fila (RA-05): un valor con otra unidad
/// en la fila no fundamenta este emparejamiento.
bool _unidadEnLinea(String? unidad, _FilaFuente fila) {
  if (unidad == null || unidad.trim().isEmpty) return true;
  final u = normalizarUnidad(unidad);
  final n = fila.unidadPegada;
  // La línea normalizada como unidad pierde los separadores: se
  // busca la unidad pegada («112mg/dl») o suelta («112 mg/dl»).
  if (n.contains(u)) return true;
  // Equivalencias exactas de escritura (mismo valor numérico).
  const equivalencias = <String, List<String>>{
    'µui/ml': ['mui/l'],
    'mui/l': ['µui/ml'],
    'mmol/l': ['meq/l'],
    'meq/l': ['mmol/l'],
    'ng/ml': ['µg/l'],
    'µg/l': ['ng/ml'],
    'pg/ml': ['ng/l'],
    'ng/l': ['pg/ml'],
  };
  return (equivalencias[u] ?? const []).any(n.contains);
}

/// Líneas/filas de la fuente: cada línea y, dentro de ella, cada
/// frase separada por «.» o «;» es una unidad de fundamentación.
List<String> _filas(String fuente) => [
      for (final linea in fuente.split('\n'))
        for (final frase in linea.split(RegExp(r'(?<=[.;])\s+')))
          if (frase.trim().isNotEmpty) frase.trim(),
    ];

/// RA-05: fila de la fuente que fundamenta el hallazgo, o null.
///
/// Antes el grounding era por página: el nombre en cualquier parte
/// del folio y el valor en cualquier otra (de otro analito, de un
/// rango, de una fecha o de una dosis) daban el hallazgo por literal
/// sin revisión. Ahora nombre + valor + unidad deben convivir en la
/// misma línea/fila, y en diagnósticos/medicación/alergias todos los
/// tokens de contenido deben estar en la misma fila, con tokens
/// exactos o raíces controladas. Lo que no fundamenta así queda
/// pendiente de confirmación: nunca entra en silencio.
String? _filaFundamento(Hallazgo h, List<_FilaFuente> filas) {
  for (final fila in filas) {
    if (_fundamentadoEnFila(h, fila)) return fila.texto;
  }
  return null;
}

bool _fundamentadoEnFila(Hallazgo h, _FilaFuente fila) {
  final palabras = fila.palabras;
  if (h.tipo == TipoHallazgo.resultado) {
    final a = identificarAnalito(h.analito ?? h.texto);
    final nombres = <String>[
      h.texto,
      if (a != null) a.nombre,
      if (a != null) ...a.sinonimos,
    ];
    final nombreOk = nombres.any((n) {
      final tokens = _tokensContenido(n);
      // Sinónimo de una sola palabra corta («hb», «tg», «k»): el
      // token exacto en la fila también fundamenta el nombre.
      if (tokens.isEmpty) {
        final crudo = normalizarTexto(n);
        return crudo.isNotEmpty &&
            !crudo.contains(' ') &&
            palabras.contains(crudo);
      }
      return tokens.every((t) => _tokenEnFila(t, fila));
    });
    if (!nombreOk) return false;
    if (h.valor != null && !_valorEnLinea(h.valor!, fila)) return false;
    if (!_unidadEnLinea(h.unidad, fila)) return false;
    return true;
  }
  final tokens = _tokensContenido(h.texto);
  if (tokens.isEmpty) {
    final crudo = normalizarTexto(h.texto);
    return crudo.isNotEmpty && palabras.contains(crudo);
  }
  return tokens.every((t) => _tokenEnFila(t, fila));
}

Hallazgo _fundamentarUno(Hallazgo h, Map<int, List<_FilaFuente>> fuentes) {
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
    final fila = _filaFundamento(h, fuente);
    if (fila == null) continue;
    final cita = fila.length <= 280 ? fila : '${recortarSinRomper(fila, 277)}…';
    // RA-06: negación solo con ámbito local sobre la fila que
    // fundamenta; «no se descarta…» deja el hallazgo pendiente.
    final tokens = _tokensContenido(h.texto);
    final negado = h.negado || hallazgoNegadoEnContexto(fila, tokens);
    final ambigua = !negado && negacionAmbigua(fila);
    return h.copiar(
      pagina: pagina,
      cita: cita,
      negado: negado,
      certeza:
          ambigua ? CertezaHallazgo.incertidumbre : CertezaHallazgo.literal,
      pendienteRevision:
          negado ? false : (ambigua ? true : h.pendienteRevision),
      motivoRevision: negado
          ? 'La fuente lo niega (IA-30): no se aplica a la dieta.'
          : ambigua
              ? 'La fuente no lo descarta ni lo confirma («no se '
                  'descarta…», RA-06): confírmalo o descártalo antes '
                  'de usarlo en la dieta.'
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

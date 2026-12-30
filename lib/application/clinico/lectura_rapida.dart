import '../../domain/clinico/analitos.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/pipeline_documental.dart';
import 'extraccion.dart';

/// Lectura rápida (motor, sin IA) de un folio ya convertido a texto.
///
/// Extrae en milisegundos las líneas de analítica del catálogo con el
/// formato habitual «Nombre  valor  unidad  rango» y decide si el folio
/// necesita además a Gemma (diagnósticos, medicación, alergias, tablas que el
/// lector no ha podido alinear…). Es conservadora: ante cualquier duda, el
/// folio pasa a la IA; nunca adivina unidades ni valores.
class LecturaRapida {
  const LecturaRapida(this.resultados, {required this.necesitaIa});

  /// Resultados de analítica leídos con seguridad (con unidad reconocida y
  /// valor plausible).
  final List<Hallazgo> resultados;

  /// El folio contiene información que solo la IA puede interpretar.
  final bool necesitaIa;
}

String _sinTildes(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñç';
  const a = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = de.indexOf(c);
    b.write(i >= 0 ? a[i] : c);
  }
  return b.toString();
}

/// Valores fisiológicamente posibles en la unidad del motor: fuera de ellos
/// se sospecha un error de lectura y el folio pasa a la IA.
const _plausible = <String, (double, double)>{
  'glucosa': (20, 1000),
  'hba1c': (3, 20),
  'colesterol_total': (50, 600),
  'ldl': (10, 400),
  'hdl': (5, 200),
  'trigliceridos': (10, 3000),
  'ferritina': (1, 5000),
  'vitamina_d': (2, 200),
  'vitamina_b12': (50, 5000),
  'acido_urico': (0.5, 20),
  'filtrado_glomerular': (2, 200),
  'creatinina': (0.1, 20),
  'hemoglobina': (3, 25),
  'sodio': (100, 180),
  'potasio': (1.5, 9),
  'tsh': (0.001, 150),
};

/// Palabras que pueden ir entre el nombre y el valor sin cambiar de prueba.
const _relleno = {
  'suero',
  'plasma',
  'sangre',
  'en',
  'basal',
  'ayunas',
  'calculado',
  'calculada',
  'directo',
  'directa',
  's',
  'p',
  'b',
  'srm',
  'resultado',
  'de',
};

/// Indicios de información clínica que requiere a Gemma (inicio de palabra).
const _claves = [
  'diagnostic',
  'juicio clinico',
  'impresion diagnostica',
  'antecedente',
  'enfermedad',
  'sindrome',
  'insuficiencia',
  'diabetes',
  'diabetic',
  'hipertension',
  'dislipemia',
  'hipercolesterolemia',
  'hipertrigliceridemia',
  'obesidad',
  'celiac',
  'celiaquia',
  'crohn',
  'colitis',
  'gastritis',
  'reflujo',
  'anemia',
  'ferropeni',
  'gota',
  'hiperuricemia',
  'hipotiroid',
  'hipertiroid',
  'tiroiditis',
  'nefropat',
  'enfermedad renal',
  'hepatopat',
  'esteatosis',
  'cirrosis',
  'cancer',
  'neoplasia',
  'tumor',
  'tratamiento',
  'medicacion',
  'farmaco',
  'comprimido',
  'capsula',
  'posologia',
  'cada 8',
  'cada 12',
  'cada 24',
  'alergi',
  'intoleranci',
  'anafilaxia',
  'recomend',
  'dieta',
  'evitar',
  'restriccion',
  'embaraz',
  'lactancia',
  'cirugia',
  'intervencion',
  'ingreso',
  'alta hospitalaria',
  'pauta',
  'metformina',
  'insulina',
  'estatina',
  'atorvastatina',
  'simvastatina',
  'rosuvastatina',
  'levotiroxina',
  'eutirox',
  'omeprazol',
  'enalapril',
  'losartan',
  'warfarina',
  'sintrom',
  'acenocumarol',
  'litio',
  'diuretico',
  'furosemida',
  'semaglutida',
  'ozempic',
  'iecas',
  'ieca',
  'ara ii',
  'anticoagula',
  'corticoide',
  'prednisona',
  'hierro oral',
  'suplement',
  // IA-34: contenido que el catálogo no cubre nunca se cierra sin IA.
  'cultivo',
  'antibiograma',
  'microbiolog',
  'microbiota',
  'genetic',
  'variante',
  'mutacion',
  'secuenciacion',
  'biopsia',
  'anatomia patologica',
  'citologia',
  'comentario',
  'observacion',
  'conclusion',
  'hallazgo',
  'positivo para',
  'positivo',
  // IA2-10/RA-19: diagnósticos cortos frecuentes que el catálogo de
  // analitos no cubre («VIH positivo», «Hepatitis C»): nunca se cierran
  // sin IA aunque la línea sea corta o lleve cabecera administrativa.
  'vih',
  'hepatitis',
  'sifilis',
  'tuberculosis',
  'epilepsia',
  'asma',
  'artritis',
  'lupus',
  'esclerosis',
  'parkinson',
  'alzheimer',
  'depresion',
  'ansiedad',
  'se detecta',
  'aislado',
  'resistente',
  'sensible a',
];

final _numero = RegExp(
  r'(?<![a-z0-9.,])([<>≤≥]\s*)?(\d{1,3}(?:\.\d{3})+,\d+|\d+(?:[.,]\d+)?)(?![\d])',
);
final _rango = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:-|–|—|a)\s*(\d+(?:[.,]\d+)?)');
final _limite = RegExp(r'([<>≤≥])\s*(\d+(?:[.,]\d+)?)');
final _tokenUnidad = RegExp(
  r'^[\s:]*\(?\s*([a-zµμ%][a-zµμ0-9%/.^²]*(?:/[a-z0-9.²]+)*)\s*\)?',
);

double _num(String s) {
  // IA2-10/RA-40: miles español con decimales («1.234,5» = 1234.5).
  if (RegExp(r'^\d{1,3}(\.\d{3})+,\d+$').hasMatch(s)) {
    return double.parse(s.replaceAll('.', '').replaceAll(',', '.'));
  }
  return double.parse(s.replaceAll(',', '.'));
}

/// IA2-10: sinónimos precomputados una sola vez. Antes cada línea
/// renormalizaba todos los sinónimos de todos los analitos (y
/// `_lineasSinContabilizar` lo repetía): en un documento de 500 folios
/// eran millones de normalizaciones en el isolate de UI.
final _sinonimosSinTildes = <(Analito, String)>[
  for (final a in analitos)
    for (final s in a.sinonimos) (a, _sinTildes(s)),
];

final _sinonimosNormalizados = <String, List<String>>{
  for (final a in analitos)
    a.clave: [for (final s in a.sinonimos) normalizarTexto(s)],
};

/// Claves clínicas como una sola expresión (antes: ~110 `contains`
/// por línea y por folio).
final _clavesRegex = RegExp(
  r'\b(?:' + _claves.map(RegExp.escape).join('|') + r')',
);

/// Analito cuyo sinónimo aparece al inicio de la línea (el más largo).
(Analito, int)? _nombreAlInicio(String l) {
  (Analito, int)? mejor;
  for (final (a, n) in _sinonimosSinTildes) {
    if (!l.startsWith(n)) continue;
    final sig = l.length > n.length ? l[n.length] : ' ';
    final c = sig.codeUnitAt(0);
    if ((c >= 97 && c <= 122) || (c >= 48 && c <= 57)) continue; // «k»≠«kcal»
    if (mejor == null || n.length > mejor.$2) mejor = (a, n.length);
  }
  return mejor;
}

bool _contieneSinonimo(String normalizado, Analito a) {
  for (final n in _sinonimosNormalizados[a.clave]!) {
    if (n.length < 4 && !n.contains(' ')) continue; // «k», «na», «hb»…
    if (' $normalizado '.contains(' $n ')) return true;
  }
  return false;
}

LecturaRapida lecturaRapida(String texto, int pagina) {
  final resultados = <Hallazgo>[];
  var dudas = false;
  for (final bruta in texto.split('\n')) {
    final l = _sinTildes(bruta)
        .trim()
        .replaceFirst(RegExp(r'^[*•·\-–>\s]+'), '')
        .replaceFirst(RegExp(r'^[sp]\s*-\s*'), '');
    if (l.length < 3) continue;
    final m = _nombreAlInicio(l);
    if (m == null) continue;
    final (a, largo) = m;
    final resto = l.substring(largo);
    final v = _numero.firstMatch(resto);
    if (v == null) {
      // Nombre sin valor en la misma línea (tabla en columnas): IA.
      dudas = true;
      continue;
    }
    // Entre el nombre y el valor solo se admiten separadores y relleno.
    final entre = resto.substring(0, v.start);
    String? unidad;
    final palabras = entre
        .replaceAll(RegExp(r'[.:,;()\[\]_=+]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    var valido = true;
    for (final w in palabras) {
      if (_relleno.contains(w) || identificarAnalito(w) == a) {
        continue; // «(HbA1c)»
      }
      if (convertir(a, 1, w) != null && w != '') {
        unidad = w; // «Glucosa (mg/dL) 95»
        continue;
      }
      valido = false;
    }
    // Otra prueba que empieza igual («Colesterol no HDL», «Glucosa en
    // orina», «Hemoglobina corpuscular media»): no es este analito.
    if (!valido) continue;
    if (v.group(1) != null) {
      dudas = true; // «< 5»: valor no exacto, que lo valore la IA
      continue;
    }
    var valor = _num(v.group(2)!);
    var tras = resto.substring(v.end);
    final u = _tokenUnidad.firstMatch(tras);
    if (u != null &&
        convertir(a, 1, u.group(1)!.replaceAll(RegExp(r'[.]$'), '')) != null) {
      unidad = u.group(1)!.replaceAll(RegExp(r'[.]$'), '');
      tras = tras.substring(u.end);
    }
    if (unidad == null &&
        a.clave == 'hba1c' &&
        tras.trimLeft().startsWith('%')) {
      unidad = '%';
    }
    if (unidad == null) {
      dudas = true; // sin unidad no se adivina
      continue;
    }
    var base = convertir(a, valor, unidad);
    final p = _plausible[a.clave];
    // IA2-10/RA-40: «1.234» en formato español puede ser 1234 (miles) o
    // 1.234 (decimal). Si solo una lectura es fisiológicamente plausible
    // se toma esa; si ambas lo son (ferritina 1.234), no se adivina: IA.
    if (RegExp(r'^\d{1,3}\.\d{3}$').hasMatch(v.group(2)!) && p != null) {
      final miles = convertir(a, valor * 1000, unidad);
      final decimalOk = base != null && base >= p.$1 && base <= p.$2;
      final milesOk = miles != null && miles >= p.$1 && miles <= p.$2;
      if (decimalOk && milesOk) {
        dudas = true;
        continue;
      }
      if (!decimalOk && milesOk) {
        valor = valor * 1000;
        base = miles;
      }
    }
    if (base == null || (p != null && (base < p.$1 || base > p.$2))) {
      dudas = true;
      continue;
    }
    double? refMin;
    double? refMax;
    final r = _rango.firstMatch(tras);
    if (r != null) {
      refMin = _num(r.group(1)!);
      refMax = _num(r.group(2)!);
      if (refMin >= refMax) refMin = refMax = null;
    } else {
      final lim = _limite.firstMatch(tras);
      if (lim != null) {
        final x = _num(lim.group(2)!);
        if (lim.group(1) == '<' || lim.group(1) == '≤') {
          refMax = x;
        } else {
          refMin = x;
        }
      }
    }
    final previo = resultados.indexWhere((h) => h.analito == a.clave);
    if (previo >= 0) {
      // IA2-10/RA-18: duplicado con valor distinto en el mismo folio
      // (tabla histórica frente a corrección): no gana el primero en
      // silencio. Queda pendiente de revisión y el folio pasa por la IA.
      final h0 = resultados[previo];
      final base0 = convertir(a, h0.valor!, h0.unidad ?? unidad);
      if (base0 == null || (base - base0).abs() > base0.abs() * 0.01 + 0.001) {
        dudas = true;
        resultados[previo] = h0.copiar(
          pendienteRevision: true,
          certeza: CertezaHallazgo.incertidumbre,
          motivoRevision:
              'El mismo analito aparece dos veces con valores distintos '
              'en el folio (RA-18): confírmalo antes de usarlo.',
        );
      }
      continue;
    }
    resultados.add(
      Hallazgo(
        tipo: TipoHallazgo.resultado,
        texto: a.nombre,
        analito: a.clave,
        valor: valor,
        unidad: unidad,
        refMin: refMin,
        refMax: refMax,
        pagina: pagina,
        certeza: CertezaHallazgo.literal,
        cita: bruta.trim(),
      ),
    );
  }
  final n = normalizarTexto(texto);
  final relleno = ' $n ';
  final clinico =
      _clavesRegex.hasMatch(relleno) || alergenosEnTexto(texto).isNotEmpty;
  // Analitos del catálogo mencionados que no se han podido leer con seguridad.
  final leidos = {for (final h in resultados) h.analito};
  // Se quitan antes los nombres de lo ya leído («hemoglobina glicada» no
  // cuenta como «hemoglobina» pendiente).
  final sinonimosLeidos = [
    for (final clave in leidos) ..._sinonimosNormalizados[clave]!,
  ]..sort((x, y) => y.length.compareTo(x.length));
  var resto = ' $n ';
  for (final x in sinonimosLeidos) {
    resto = resto.replaceAll(' $x ', ' ');
  }
  final pendientes = analitos.any(
    (a) => !leidos.contains(a.clave) && _contieneSinonimo(resto.trim(), a),
  );
  // IA-34: cobertura demostrable. Una línea significativa que no es
  // analito leído, cabecera administrativa ni tabla reconocible obliga a
  // pasar por la IA; el atajo solo cierra folios totalmente contabilizados.
  final sinContabilizar = _lineasSinContabilizar(texto);
  return LecturaRapida(
    resultados,
    necesitaIa: clinico || dudas || pendientes || sinContabilizar > 0,
  );
}

const _administrativo = [
  'paciente',
  'fecha',
  'laboratorio',
  'informe',
  'pagina',
  'folio',
  'resultado',
  'unidad',
  'rango',
  'referencia',
  'valores',
  'nombre',
  'edad',
  'sexo',
  'centro',
  'hospital',
  'clinica',
  'consentimiento',
  'firma',
  'muestra',
  'extraccion',
  'recepcion',
  'validado',
  'facultativo',
  'colegiado',
  'telefono',
  'direccion',
  'historia',
  'analitica',
  'bioquimica',
  'hematologia',
  'perfil',
  'prueba',
  'determinacion',
  'tecnica',
  'metodo',
  'observaciones generales',
];

/// RA3-IA-10: sufijos de enfermedad no catalogada. Un diagnóstico que
/// el catálogo de claves no conoce («feocromocitoma», «amiloidosis»)
/// no puede cerrarse sin IA por ser línea corta o llevar cabecera
/// administrativa («Paciente: …», «Informe: …»).
final _sufijoClinico = RegExp(
  r'(itis|osis|emia|patia|oma|algia|penia|trofia|plasia|megalia|uria|'
  r'fagia|plejia|paresia|ectasia|estenosis|fibrosis|necrosis|sepsis|'
  r'sindrome|enfermedad|insuficiencia|deficiencia|carencia)$',
);

const _comunes = {
  'del',
  'de',
  'la',
  'el',
  'en',
  'y',
  'a',
  'con',
  'para',
  'por',
  'su',
  'al',
  'los',
  'las',
  'un',
  'una',
  'es',
  'se',
  'no',
  'informado',
  'central',
  'clinico',
  'clinica',
  'medico',
  'salud',
  'analisis',
  'lipidico',
  'hepatico',
  'tiroideo',
  'hormonal',
  'coagulacion',
  'orina',
  'suero',
  'plasma',
  'sangre',
  'vitaminas',
  'minerales',
  'metabolismo',
  'general',
  'completo',
  'completa',
  'basico',
  'basica',
  'total',
  'directo',
  'directa',
  'calculado',
  'calculada',
};

int _lineasSinContabilizar(String texto) {
  var n = 0;
  for (final bruta in texto.split('\n')) {
    final l = _sinTildes(bruta)
        .trim()
        .replaceFirst(RegExp(r'^[*•·\-–>\s]+'), '')
        .replaceFirst(RegExp(r'^[sp]\s*-\s*'), '');
    if (_nombreAlInicio(l) != null) continue;
    final normalizada = normalizarTexto(l);
    // IA2-10/RA-19: una línea con clave clínica nunca se contabiliza
    // como administrativa ni se ignora por corta («VIH positivo»,
    // «Informe: hepatitis crónica activa»).
    final palabras =
        normalizada.split(' ').where((w) => w.length >= 3).toList();
    final clinica = _clavesRegex.hasMatch(' $normalizada ') ||
        alergenosEnTexto(l).isNotEmpty ||
        palabras.any(_sufijoClinico.hasMatch);
    if (!clinica) {
      if (palabras.isEmpty) continue;
      // Etiqueta administrativa con nombre propio/valor («Paciente:
      // Juan Pérez», «Dirección: Calle Mayor 12»): contabilizada. Un
      // diagnóstico tras la etiqueta ya cayó en `clinica` por sufijo
      // o clave, así que no se cuela por aquí.
      // Sobre la línea original: el nombre propio se reconoce por las
      // mayúsculas (la línea normalizada las pierde).
      final etiqueta = RegExp(
        r'^(paciente|nombre|apellidos|doctor|doctora|facultativo|centro|'
        r'laboratorio|hospital|cl[ií]nica|direcci[oó]n|tel[eé]fono|fecha|'
        r'edad|sexo|historia|muestra|extracci[oó]n|recepci[oó]n)\s*[:.\-]\s*(.+)$',
        caseSensitive: false,
      ).firstMatch(bruta.trim());
      if (etiqueta != null) {
        final valor = etiqueta.group(2)!;
        final tokensValor = valor.split(RegExp(r'\s+'));
        final esNombrePropio = tokensValor.every(
          (t) =>
              t.isEmpty ||
              RegExp(r'^[A-ZÁÉÍÓÚÜÑ0-9]').hasMatch(t) ||
              _comunes.contains(normalizarTexto(t)),
        );
        if (esNombrePropio) continue;
      }
      final desconocidas = palabras
          .where(
            (w) =>
                !_administrativo.contains(w) &&
                !_comunes.contains(w) &&
                identificarAnalito(w) == null,
          )
          .toList();
      // RA3-IA-10: línea corta solo se ignora si todo su contenido es
      // administrativo/conocido; una palabra desconocida («Feocromo-
      // citoma») obliga a pasar por la IA.
      if (palabras.length < 4 && desconocidas.isEmpty) continue;
      // Cabecera administrativa con alguna palabra de relleno, pero no
      // una frase entera desconocida disfrazada de cabecera.
      if (_administrativo.any((k) => ' $normalizada '.contains(' $k')) &&
          desconocidas.length <= 2) {
        continue;
      }
    }
    // Línea de tabla con valor y unidad reconocibles ya contabilizada,
    // solo si no trae contenido clínico desconocido.
    if (!clinica &&
        RegExp(r'\d').hasMatch(l) &&
        analitos.any((a) => _contieneSinonimo(normalizada, a))) {
      continue;
    }
    n++;
  }
  return n;
}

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
  'se detecta',
  'aislado',
  'resistente',
  'sensible a',
];

final _numero = RegExp(r'(?<![a-z0-9.,])([<>≤≥]\s*)?(\d+(?:[.,]\d+)?)(?![\d])');
final _rango = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:-|–|—|a)\s*(\d+(?:[.,]\d+)?)');
final _limite = RegExp(r'([<>≤≥])\s*(\d+(?:[.,]\d+)?)');
final _tokenUnidad = RegExp(
  r'^[\s:]*\(?\s*([a-zµμ%][a-zµμ0-9%/.^²]*(?:/[a-z0-9.²]+)*)\s*\)?',
);

double _num(String s) => double.parse(s.replaceAll(',', '.'));

/// Analito cuyo sinónimo aparece al inicio de la línea (el más largo).
(Analito, int)? _nombreAlInicio(String l) {
  (Analito, int)? mejor;
  for (final a in analitos) {
    for (final s in a.sinonimos) {
      final n = _sinTildes(s);
      if (!l.startsWith(n)) continue;
      final sig = l.length > n.length ? l[n.length] : ' ';
      if (RegExp(r'[a-z0-9]').hasMatch(sig)) continue; // «k» ≠ «kcal»
      if (mejor == null || n.length > mejor.$2) mejor = (a, n.length);
    }
  }
  return mejor;
}

bool _contieneSinonimo(String normalizado, Analito a) {
  for (final s in a.sinonimos) {
    final n = normalizarTexto(s);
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
    final valor = _num(v.group(2)!);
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
    final base = convertir(a, valor, unidad);
    final p = _plausible[a.clave];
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
    if (resultados.any((h) => h.analito == a.clave)) {
      continue; // primera aparición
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
  final clinico = _claves.any((k) => relleno.contains(' $k')) ||
      alergenosEnTexto(texto).isNotEmpty;
  // Analitos del catálogo mencionados que no se han podido leer con seguridad.
  final leidos = {for (final h in resultados) h.analito};
  // Se quitan antes los nombres de lo ya leído («hemoglobina glicada» no
  // cuenta como «hemoglobina» pendiente).
  final sinonimosLeidos = [
    for (final a in analitos)
      if (leidos.contains(a.clave))
        for (final x in a.sinonimos) normalizarTexto(x),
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

int _lineasSinContabilizar(String texto) {
  var n = 0;
  for (final bruta in texto.split('\n')) {
    final l = _sinTildes(bruta)
        .trim()
        .replaceFirst(RegExp(r'^[*•·\-–>\s]+'), '')
        .replaceFirst(RegExp(r'^[sp]\s*-\s*'), '');
    final palabras =
        l.split(RegExp(r'[^a-z]+')).where((w) => w.length >= 3).toList();
    if (palabras.length < 4) continue;
    if (_nombreAlInicio(l) != null) continue;
    final normalizada = normalizarTexto(l);
    if (_administrativo.any((k) => ' $normalizada '.contains(' $k'))) {
      continue;
    }
    // Línea de tabla con valor y unidad reconocibles ya contabilizada.
    if (RegExp(r'\d').hasMatch(l) &&
        analitos.any((a) => _contieneSinonimo(normalizada, a))) {
      continue;
    }
    n++;
  }
  return n;
}

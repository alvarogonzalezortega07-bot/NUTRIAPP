/// Catálogo de analitos con repercusión dietética: nombre canónico,
/// sinónimos habituales en informes españoles, unidad de referencia y
/// conversiones de unidades (factores químicos estándar).
library;

class Analito {
  const Analito({
    required this.clave,
    required this.nombre,
    required this.unidad,
    required this.sinonimos,
    this.conversiones = const {},
  });

  final String clave;
  final String nombre;

  /// Unidad en la que el motor evalúa el valor.
  final String unidad;
  final List<String> sinonimos;

  /// Factor para pasar de otra unidad (normalizada) a [unidad].
  final Map<String, double> conversiones;
}

/// Normaliza texto para comparar: minúsculas, sin tildes ni signos.
String normalizarTexto(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñç';
  const a = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = de.indexOf(c);
    b.write(i >= 0 ? a[i] : c);
  }
  return b
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9%/µ]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Unidad normalizada (sin espacios, minúsculas, «ug» = «µg»).
String normalizarUnidad(String u) => u
    .toLowerCase()
    .replaceAll(' ', '')
    .replaceAll('μ', 'µ')
    .replaceAll('ug', 'µg')
    .replaceAll('mcg', 'µg')
    .replaceAll('umol', 'µmol');

const analitos = <Analito>[
  Analito(
    clave: 'glucosa',
    nombre: 'Glucosa en ayunas',
    unidad: 'mg/dl',
    sinonimos: [
      'glucosa',
      'glucemia',
      'glucosa basal',
      'glucosa en ayunas',
      'glucose',
    ],
    // 1 mmol/L = 18,016 mg/dL (masa molar 180,16 g/mol).
    conversiones: {'mmol/l': 18.016},
  ),
  Analito(
    clave: 'hba1c',
    nombre: 'Hemoglobina glicada (HbA1c)',
    unidad: '%',
    sinonimos: [
      'hba1c',
      'hemoglobina glicada',
      'hemoglobina glicosilada',
      'a1c',
      'hb a1c',
    ],
  ),
  Analito(
    clave: 'colesterol_total',
    nombre: 'Colesterol total',
    unidad: 'mg/dl',
    sinonimos: ['colesterol total', 'colesterol', 'cholesterol'],
    // 1 mmol/L = 38,67 mg/dL.
    conversiones: {'mmol/l': 38.67},
  ),
  Analito(
    clave: 'ldl',
    nombre: 'Colesterol LDL',
    unidad: 'mg/dl',
    sinonimos: ['ldl', 'colesterol ldl', 'ldl colesterol', 'c ldl', 'ldl c'],
    conversiones: {'mmol/l': 38.67},
  ),
  Analito(
    clave: 'hdl',
    nombre: 'Colesterol HDL',
    unidad: 'mg/dl',
    sinonimos: ['hdl', 'colesterol hdl', 'hdl colesterol', 'c hdl', 'hdl c'],
    conversiones: {'mmol/l': 38.67},
  ),
  Analito(
    clave: 'trigliceridos',
    nombre: 'Triglicéridos',
    unidad: 'mg/dl',
    sinonimos: ['trigliceridos', 'triglicéridos', 'tg', 'triglycerides'],
    // 1 mmol/L = 88,57 mg/dL.
    conversiones: {'mmol/l': 88.57},
  ),
  Analito(
    clave: 'ferritina',
    nombre: 'Ferritina',
    unidad: 'µg/l',
    sinonimos: ['ferritina', 'ferritin'],
    conversiones: {'ng/ml': 1.0},
  ),
  Analito(
    clave: 'vitamina_d',
    nombre: 'Vitamina D (25-OH)',
    unidad: 'ng/ml',
    sinonimos: [
      'vitamina d',
      '25 oh vitamina d',
      '25 hidroxivitamina d',
      '25 oh d',
      'calcidiol',
      'vitamina d3',
    ],
    // 1 ng/mL = 2,496 nmol/L.
    conversiones: {'nmol/l': 1 / 2.496},
  ),
  Analito(
    clave: 'vitamina_b12',
    nombre: 'Vitamina B12',
    unidad: 'pg/ml',
    sinonimos: ['vitamina b12', 'b12', 'cobalamina', 'cianocobalamina'],
    // 1 pmol/L = 1,355 pg/mL (masa molar 1.355 g/mol).
    conversiones: {'pmol/l': 1.355, 'ng/l': 1.0},
  ),
  Analito(
    clave: 'acido_urico',
    nombre: 'Ácido úrico',
    unidad: 'mg/dl',
    sinonimos: ['acido urico', 'urato', 'uric acid'],
    // 1 mg/dL = 59,48 µmol/L.
    conversiones: {'µmol/l': 1 / 59.48},
  ),
  Analito(
    clave: 'filtrado_glomerular',
    nombre: 'Filtrado glomerular estimado (FGe)',
    unidad: 'ml/min/1.73m2',
    sinonimos: [
      'filtrado glomerular',
      'fge',
      'egfr',
      'tfg',
      'ckd epi',
      'filtrado glomerular estimado',
    ],
  ),
  Analito(
    clave: 'creatinina',
    nombre: 'Creatinina',
    unidad: 'mg/dl',
    sinonimos: ['creatinina', 'creatinine'],
    // 1 mg/dL = 88,4 µmol/L.
    conversiones: {'µmol/l': 1 / 88.4},
  ),
  Analito(
    clave: 'hemoglobina',
    nombre: 'Hemoglobina',
    unidad: 'g/dl',
    sinonimos: ['hemoglobina', 'hb', 'hgb'],
    conversiones: {'g/l': 0.1},
  ),
  Analito(
    clave: 'sodio',
    nombre: 'Sodio en sangre',
    unidad: 'mmol/l',
    sinonimos: ['sodio', 'na'],
    conversiones: {'meq/l': 1.0},
  ),
  Analito(
    clave: 'potasio',
    nombre: 'Potasio en sangre',
    unidad: 'mmol/l',
    sinonimos: ['potasio', 'k'],
    conversiones: {'meq/l': 1.0},
  ),
  Analito(
    clave: 'tsh',
    nombre: 'TSH (tirotropina)',
    unidad: 'µui/ml',
    sinonimos: ['tsh', 'tirotropina'],
    conversiones: {'mui/l': 1.0, 'mu/l': 1.0},
  ),
];

/// Identifica el analito por su nombre en el informe (exacto o sinónimo).
Analito? identificarAnalito(String nombre) {
  final n = normalizarTexto(nombre);
  for (final a in analitos) {
    if (a.clave == n) return a;
    for (final s in a.sinonimos) {
      if (normalizarTexto(s) == n) return a;
    }
  }
  // Coincidencia por inclusión de un sinónimo de varias palabras.
  for (final a in analitos) {
    for (final s in a.sinonimos) {
      final ns = normalizarTexto(s);
      if (ns.contains(' ') && n.contains(ns)) return a;
    }
  }
  return null;
}

/// Convierte [valor] de [unidad] a la unidad del analito. null si la
/// unidad no se reconoce (nunca se adivina).
double? convertir(Analito a, double valor, String unidad) {
  final u = normalizarUnidad(unidad);
  final base = normalizarUnidad(a.unidad);
  if (u == base || u.isEmpty && a.unidad == '%') return valor;
  if (a.clave == 'hba1c' && u == 'mmol/mol') {
    // Ecuación maestra IFCC–NGSP: NGSP (%) = 0,0915 × IFCC + 2,15.
    return 0.0915 * valor + 2.15;
  }
  for (final e in a.conversiones.entries) {
    if (normalizarUnidad(e.key) == u) return valor * e.value;
  }
  if (a.clave == 'filtrado_glomerular' && u.startsWith('ml/min')) return valor;
  return null;
}

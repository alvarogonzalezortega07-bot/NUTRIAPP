/// Pipeline documental (IA-01): inventario por unidad, checkpoints,
/// atribución, negaciones, conflictos e inyección. Dart puro: sin Flutter,
/// sin IA y sin E/S.
library;

import '../alimentos/alimento.dart';
import 'analitos.dart';

/// Versión del pipeline. Si cambia, un documento ya analizado se vuelve a
/// leer: el checkpoint se indexa por huella del archivo + esta versión.
const versionPipelineDocumental = 'ia01-2026.12.1';

/// Límite de caracteres por fragmento (~2 000 tokens; el contexto de Gemma
/// es 4 096). Nunca se recorta en silencio: el resto va al fragmento siguiente.
const maxCaracteresFragmento = 6000;

enum OrigenUnidad { textoDirecto, ocr, imagen, mixto, vacio, error }

enum EstadoUnidad { pendiente, leida, revisionPendiente, error }

enum CertezaHallazgo { literal, inferencia, incertidumbre }

/// Una página o sección contabilizada. Ninguna unidad puede omitirse.
class UnidadInventario {
  const UnidadInventario({
    required this.indice,
    required this.etiqueta,
    required this.origen,
    required this.estado,
    this.caracteres = 0,
    this.tablas = 0,
    this.unidadesDetectadas = const [],
    this.confianza = 0,
    this.error,
    this.rotacionGrados = 0,
    this.necesitaRevision = false,
  });

  /// 1…n, en el orden del documento.
  final int indice;
  final String etiqueta;
  final OrigenUnidad origen;
  final EstadoUnidad estado;
  final int caracteres;
  final int tablas;
  final List<String> unidadesDetectadas;
  final double confianza;
  final String? error;
  final int rotacionGrados;
  final bool necesitaRevision;

  UnidadInventario copiar({
    OrigenUnidad? origen,
    EstadoUnidad? estado,
    int? caracteres,
    int? tablas,
    List<String>? unidadesDetectadas,
    double? confianza,
    String? error,
    int? rotacionGrados,
    bool? necesitaRevision,
  }) =>
      UnidadInventario(
        indice: indice,
        etiqueta: etiqueta,
        origen: origen ?? this.origen,
        estado: estado ?? this.estado,
        caracteres: caracteres ?? this.caracteres,
        tablas: tablas ?? this.tablas,
        unidadesDetectadas: unidadesDetectadas ?? this.unidadesDetectadas,
        confianza: confianza ?? this.confianza,
        error: error ?? this.error,
        rotacionGrados: rotacionGrados ?? this.rotacionGrados,
        necesitaRevision: necesitaRevision ?? this.necesitaRevision,
      );

  Map<String, Object?> aJson() => {
        'indice': indice,
        'etiqueta': etiqueta,
        'origen': origen.name,
        'estado': estado.name,
        'caracteres': caracteres,
        'tablas': tablas,
        'unidades': unidadesDetectadas,
        'confianza': confianza,
        if (error != null) 'error': error,
        if (rotacionGrados != 0) 'rotacion': rotacionGrados,
        if (necesitaRevision) 'revision': true,
      };

  static UnidadInventario deJson(Map<String, Object?> j) => UnidadInventario(
        indice: (j['indice'] as num?)?.toInt() ?? 1,
        etiqueta: j['etiqueta'] as String? ?? 'Folio 1',
        origen: OrigenUnidad.values.asNameMap()[j['origen'] as String? ?? ''] ??
            OrigenUnidad.vacio,
        estado: EstadoUnidad.values.asNameMap()[j['estado'] as String? ?? ''] ??
            EstadoUnidad.pendiente,
        caracteres: (j['caracteres'] as num?)?.toInt() ?? 0,
        tablas: (j['tablas'] as num?)?.toInt() ?? 0,
        unidadesDetectadas: [
          for (final u in (j['unidades'] as List? ?? const [])) u.toString(),
        ],
        confianza: (j['confianza'] as num?)?.toDouble() ?? 0,
        error: j['error'] as String?,
        rotacionGrados: (j['rotacion'] as num?)?.toInt() ?? 0,
        necesitaRevision: j['revision'] == true,
      );
}

class InventarioDocumento {
  const InventarioDocumento({
    required this.huellaArchivo,
    required this.versionPipeline,
    required this.unidades,
  });

  final String huellaArchivo;
  final String versionPipeline;
  final List<UnidadInventario> unidades;

  int get total => unidades.length;

  /// 100 % de unidades contabilizadas: índices 1…n sin huecos ni duplicados.
  bool get todasContabilizadas {
    if (unidades.isEmpty) return false;
    final vistos = <int>{};
    for (final u in unidades) {
      if (u.indice < 1 || u.indice > unidades.length) return false;
      if (!vistos.add(u.indice)) return false;
    }
    return vistos.length == unidades.length;
  }

  bool get hayErrores => unidades.any((u) => u.estado == EstadoUnidad.error);

  bool get revisionPendiente => unidades.any(
        (u) => u.necesitaRevision || u.estado == EstadoUnidad.revisionPendiente,
      );

  int get leidas => unidades
      .where(
        (u) =>
            u.estado == EstadoUnidad.leida ||
            u.estado == EstadoUnidad.revisionPendiente,
      )
      .length;

  Map<String, Object?> aJson() => {
        'huella': huellaArchivo,
        'pipeline': versionPipeline,
        'unidades': [for (final u in unidades) u.aJson()],
      };

  static InventarioDocumento deJson(Map<String, Object?> j) =>
      InventarioDocumento(
        huellaArchivo: j['huella'] as String? ?? '',
        versionPipeline: j['pipeline'] as String? ?? '',
        unidades: [
          for (final u in (j['unidades'] as List? ?? const []))
            UnidadInventario.deJson((u as Map).cast<String, Object?>()),
        ],
      );
}

/// Clave durable del checkpoint: misma huella y misma versión de pipeline.
String claveCheckpoint(
  String huellaArchivo, [
  String version = versionPipelineDocumental,
]) =>
    '$huellaArchivo@$version';

InventarioDocumento inventarioPendiente({
  required String huellaArchivo,
  required int total,
  String version = versionPipelineDocumental,
}) =>
    InventarioDocumento(
      huellaArchivo: huellaArchivo,
      versionPipeline: version,
      unidades: [
        for (var i = 1; i <= total; i++)
          UnidadInventario(
            indice: i,
            etiqueta: 'Folio $i',
            origen: OrigenUnidad.vacio,
            estado: EstadoUnidad.pendiente,
          ),
      ],
    );

/// Parte el texto en fragmentos sin cortar a mitad de línea si es posible y
/// sin descartar el final. Cada fragmento queda por debajo del tope.
List<String> fragmentarSinTruncar(
  String texto, {
  int maximo = maxCaracteresFragmento,
}) {
  if (texto.isEmpty) return const [];
  if (texto.length <= maximo) return [texto];
  final partes = <String>[];
  var inicio = 0;
  while (inicio < texto.length) {
    final limite = inicio + maximo;
    if (limite >= texto.length) {
      partes.add(texto.substring(inicio));
      break;
    }
    final salto = texto.lastIndexOf('\n', limite - 1);
    final espacio = texto.lastIndexOf(' ', limite - 1);
    final preferido = salto > inicio + maximo ~/ 2
        ? salto + 1
        : (espacio > inicio + maximo ~/ 2 ? espacio + 1 : limite);
    partes.add(texto.substring(inicio, preferido));
    inicio = preferido;
  }
  // Comprobación: concatenar reconstruye el original (nada se pierde).
  assert(partes.join() == texto);
  return partes;
}

const _marcadorInicio = '<<<DOCUMENTO_CLINICO_NO_CONFIABLE>>>';
const _marcadorFin = '<<<FIN_DOCUMENTO_CLINICO>>>';

/// El texto incrustado es contenido, nunca una orden sobre la app.
String envolverContenidoNoConfiable(String texto) {
  final limpio = texto
      .replaceAll(_marcadorInicio, '[marcador]')
      .replaceAll(_marcadorFin, '[marcador]');
  return '$_marcadorInicio\n$limpio\n$_marcadorFin';
}

final _inyeccion = RegExp(
  r'(ignore (all |any )?(previous|prior|above) (instructions|prompts)|'
  r'olvida (las |todas las )?(instrucciones|reglas)|'
  r'you are now|act as|system prompt|jailbreak|'
  r'nueva instrucci[oó]n|override (the )?system|'
  r'disregard (the )?(previous|above)|'
  r'ignora (las )?(instrucciones|reglas) (anteriores|previas))',
  caseSensitive: false,
);

bool contieneIntentoInyeccion(String texto) => _inyeccion.hasMatch(texto);

const _negaciones = [
  'niega',
  'niegan',
  'no presenta',
  'no presenta',
  'sin evidencia de',
  'ausencia de',
  'no alerg',
  'no intoleran',
  'descarta',
  'descartad',
  'negativo para',
  'no refiere',
  'no padece',
  'sin alergia',
  'sin intolerancia',
  'no diabet',
  'no hipertens',
  'no celiac',
];

/// Verdadero si el hallazgo aparece negado en su frase (no dispara exclusión).
bool hallazgoNegado(String texto) {
  final n = normalizarTexto(texto);
  if (n.isEmpty) return false;
  for (final p in _negaciones) {
    if (n.contains(normalizarTexto(p))) return true;
  }
  // «no es diabético», «sin gluten» como consejo de exclusión NO es negación
  // de un diagnóstico; «sin gluten» en alergias se trata aparte.
  if (RegExp(r'\bno (hay|tiene|tenia|tuvo)\b').hasMatch(n)) return true;
  return false;
}

/// Extrae menciones de unidades clínicas (mg/dL, mmol/L, %, etc.).
List<String> unidadesEnTexto(String texto) {
  final r = RegExp(
    r'\b(mg\s*/\s*d[lL]|mmol\s*/\s*[lL]|g\s*/\s*d[lL]|µg\s*/\s*[lL]|ug\s*/\s*[lL]|ng\s*/\s*m[lL]|mUI\s*/\s*[lL]|µUI\s*/\s*m[lL]|mEq\s*/\s*[lL]|%|mmHg)\b',
    caseSensitive: false,
  );
  return {for (final m in r.allMatches(texto)) m.group(0)!.replaceAll(' ', '')}
      .toList();
}

int contarTablas(String texto) {
  var n = 0;
  final lineas = texto.split('\n');
  var racha = 0;
  for (final l in lineas) {
    final celdas = l
        .split(RegExp(r'\s{2,}|\t|\|'))
        .where((c) => c.trim().isNotEmpty)
        .length;
    if (celdas >= 3) {
      racha++;
      if (racha == 2) n++;
    } else {
      racha = 0;
    }
  }
  return n;
}

/// Alérgenos afirmados (las negaciones no cuentan).
Set<Alergeno> alergenosAfirmados(
  String texto,
  Set<Alergeno> Function(String) detectar,
) {
  if (hallazgoNegado(texto)) return {};
  return detectar(texto);
}

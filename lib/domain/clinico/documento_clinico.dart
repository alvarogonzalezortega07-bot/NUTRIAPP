/// Documentos clínicos aportados por el usuario y lo que la IA ha extraído
/// de ellos. La IA propone (texto, valores, clasificación); el motor
/// valida unidades y rangos antes de que nada influya en la dieta.
library;

import '../alimentos/alimento.dart';

/// Clasificación automática del documento (la hace la IA; no hay carpetas
/// visibles para el usuario).
enum TipoDocumento {
  analitica('Analítica'),
  informeMedico('Informe médico'),
  prescripcion('Tratamiento y medicación'),
  alergologia('Alergias e intolerancias'),
  pruebaImagen('Prueba de imagen'),
  composicionCorporal('Composición corporal'),
  otro('Otro documento');

  const TipoDocumento(this.etiqueta);
  final String etiqueta;

  static TipoDocumento deClave(String? c) =>
      TipoDocumento.values.where((t) => t.name == c).firstOrNull ?? TipoDocumento.otro;
}

enum TipoHallazgo { resultado, diagnostico, medicacion, alergia, intolerancia, recomendacion }

/// Un dato extraído de una página concreta del documento.
class Hallazgo {
  const Hallazgo({
    required this.tipo,
    required this.texto,
    required this.pagina,
    this.analito,
    this.valor,
    this.unidad,
    this.refMin,
    this.refMax,
    this.alergeno,
    this.descartado = false,
  });

  final TipoHallazgo tipo;

  /// El usuario lo marcó como mal leído: se conserva (historial y opción de
  /// restaurarlo), pero no cuenta en la evaluación ni en la dieta.
  final bool descartado;

  /// Texto tal como aparece (nombre del analito, diagnóstico, fármaco…).
  final String texto;

  /// Página (1…n) de la que procede: trazabilidad.
  final int pagina;
  final String? analito;
  final double? valor;
  final String? unidad;
  final double? refMin;
  final double? refMax;
  final Alergeno? alergeno;

  Map<String, Object?> aJson() => {
        'tipo': tipo.name,
        'texto': texto,
        'pagina': pagina,
        if (analito != null) 'analito': analito,
        if (valor != null) 'valor': valor,
        if (unidad != null) 'unidad': unidad,
        if (refMin != null) 'ref_min': refMin,
        if (refMax != null) 'ref_max': refMax,
        if (alergeno != null) 'alergeno': alergeno!.name,
        if (descartado) 'descartado': true,
      };

  Hallazgo conDescartado(bool d) => Hallazgo(
        tipo: tipo,
        texto: texto,
        pagina: pagina,
        analito: analito,
        valor: valor,
        unidad: unidad,
        refMin: refMin,
        refMax: refMax,
        alergeno: alergeno,
        descartado: d,
      );

  static Hallazgo deJson(Map<String, Object?> j) => Hallazgo(
        tipo: TipoHallazgo.values.byName(j['tipo']! as String),
        texto: j['texto']! as String,
        pagina: (j['pagina'] as num?)?.toInt() ?? 1,
        analito: j['analito'] as String?,
        valor: (j['valor'] as num?)?.toDouble(),
        unidad: j['unidad'] as String?,
        refMin: (j['ref_min'] as num?)?.toDouble(),
        refMax: (j['ref_max'] as num?)?.toDouble(),
        alergeno: j['alergeno'] == null
            ? null
            : Alergeno.values.byName(j['alergeno']! as String),
        descartado: j['descartado'] == true,
      );
}

enum EstadoAnalisis { pendiente, analizado, sinIa, error }

class DocumentoClinico {
  const DocumentoClinico({
    required this.id,
    required this.nombre,
    required this.subido,
    required this.paginas,
    required this.estado,
    this.tipo = TipoDocumento.otro,
    this.fecha,
    this.resumen = '',
    this.hallazgos = const [],
    this.paginasAnalizadas = 0,
    this.motor,
  });

  final String id;
  final String nombre;
  final DateTime subido;

  /// Fecha del propio informe, si la IA la encuentra.
  final DateTime? fecha;
  final int paginas;
  final int paginasAnalizadas;
  final EstadoAnalisis estado;
  final TipoDocumento tipo;
  final String resumen;
  final List<Hallazgo> hallazgos;

  /// Modelo que lo analizó (p. ej. «Gemma 4 E4B»).
  final String? motor;

  bool get completo => estado == EstadoAnalisis.analizado && paginasAnalizadas == paginas;

  DocumentoClinico copiar({
    EstadoAnalisis? estado,
    TipoDocumento? tipo,
    DateTime? fecha,
    String? resumen,
    List<Hallazgo>? hallazgos,
    int? paginasAnalizadas,
    String? motor,
  }) =>
      DocumentoClinico(
        id: id,
        nombre: nombre,
        subido: subido,
        paginas: paginas,
        estado: estado ?? this.estado,
        tipo: tipo ?? this.tipo,
        fecha: fecha ?? this.fecha,
        resumen: resumen ?? this.resumen,
        hallazgos: hallazgos ?? this.hallazgos,
        paginasAnalizadas: paginasAnalizadas ?? this.paginasAnalizadas,
        motor: motor ?? this.motor,
      );

  Map<String, Object?> aJson() => {
        'id': id,
        'nombre': nombre,
        'subido': subido.toIso8601String(),
        if (fecha != null) 'fecha': fecha!.toIso8601String(),
        'paginas': paginas,
        'paginas_analizadas': paginasAnalizadas,
        'estado': estado.name,
        'tipo': tipo.name,
        'resumen': resumen,
        'hallazgos': [for (final h in hallazgos) h.aJson()],
        if (motor != null) 'motor': motor,
      };

  static DocumentoClinico deJson(Map<String, Object?> j) => DocumentoClinico(
        id: j['id']! as String,
        nombre: j['nombre']! as String,
        subido: DateTime.parse(j['subido']! as String),
        fecha: j['fecha'] == null ? null : DateTime.tryParse(j['fecha']! as String),
        paginas: (j['paginas'] as num?)?.toInt() ?? 1,
        paginasAnalizadas: (j['paginas_analizadas'] as num?)?.toInt() ?? 0,
        estado: EstadoAnalisis.values.byName(j['estado']! as String),
        tipo: TipoDocumento.deClave(j['tipo'] as String?),
        resumen: j['resumen'] as String? ?? '',
        hallazgos: [
          for (final h in (j['hallazgos'] as List? ?? const []))
            Hallazgo.deJson((h as Map).cast<String, Object?>()),
        ],
        motor: j['motor'] as String?,
      );
}

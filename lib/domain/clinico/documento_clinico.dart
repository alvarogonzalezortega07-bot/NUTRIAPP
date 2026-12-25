/// Documentos clínicos aportados por el usuario y lo que la IA ha extraído
/// de ellos. La IA propone (texto, valores, clasificación); el motor
/// valida unidades y rangos antes de que nada influya en la dieta.
library;

import '../alimentos/alimento.dart';
import 'pipeline_documental.dart';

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
      TipoDocumento.values.where((t) => t.name == c).firstOrNull ??
      TipoDocumento.otro;
}

enum TipoHallazgo {
  resultado,
  diagnostico,
  medicacion,
  alergia,
  intolerancia,
  recomendacion,
}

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
    this.certeza = CertezaHallazgo.literal,
    this.pendienteRevision = false,
    this.confirmado = false,
    this.negado = false,
    this.motivoRevision,
    this.documento,
    this.seccion,
    this.cita,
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

  /// Lectura literal, inferencia de la IA o incertidumbre.
  final CertezaHallazgo certeza;

  /// Duda, conflicto o valor crítico: no entra en la dieta hasta confirmar.
  final bool pendienteRevision;
  final bool confirmado;
  final bool negado;
  final String? motivoRevision;

  /// Archivo de origen (nombre) para atribuir el hallazgo.
  final String? documento;
  final String? seccion;

  /// Fragmento literal de la fuente que fundamenta el hallazgo (IA-29).
  /// Sin cita verificable ni confirmación, no entra en perfil ni dieta.
  final String? cita;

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
        if (certeza != CertezaHallazgo.literal) 'certeza': certeza.name,
        if (pendienteRevision) 'pendiente_revision': true,
        if (confirmado) 'confirmado': true,
        if (negado) 'negado': true,
        if (motivoRevision != null) 'motivo_revision': motivoRevision,
        if (documento != null) 'documento': documento,
        if (seccion != null) 'seccion': seccion,
        if (cita != null) 'cita': cita,
      };

  Hallazgo copiar({
    int? pagina,
    String? cita,
    bool? descartado,
    CertezaHallazgo? certeza,
    bool? pendienteRevision,
    bool? confirmado,
    bool? negado,
    String? motivoRevision,
    String? documento,
    String? seccion,
  }) =>
      Hallazgo(
        tipo: tipo,
        texto: texto,
        pagina: pagina ?? this.pagina,
        analito: analito,
        valor: valor,
        unidad: unidad,
        refMin: refMin,
        refMax: refMax,
        alergeno: alergeno,
        descartado: descartado ?? this.descartado,
        certeza: certeza ?? this.certeza,
        pendienteRevision: pendienteRevision ?? this.pendienteRevision,
        confirmado: confirmado ?? this.confirmado,
        negado: negado ?? this.negado,
        motivoRevision: motivoRevision ?? this.motivoRevision,
        documento: documento ?? this.documento,
        seccion: seccion ?? this.seccion,
        cita: cita ?? this.cita,
      );

  Hallazgo conDescartado(bool d) =>
      copiar(descartado: d, pendienteRevision: d ? false : pendienteRevision);

  Hallazgo conConfirmado(bool c) =>
      copiar(confirmado: c, pendienteRevision: c ? false : pendienteRevision);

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
        certeza:
            CertezaHallazgo.values.asNameMap()[j['certeza'] as String? ?? ''] ??
                CertezaHallazgo.literal,
        pendienteRevision: j['pendiente_revision'] == true,
        confirmado: j['confirmado'] == true,
        negado: j['negado'] == true,
        motivoRevision: j['motivo_revision'] as String?,
        documento: j['documento'] as String?,
        seccion: j['seccion'] as String?,
        cita: j['cita'] as String?,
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
    this.huellaArchivo,
    this.versionPipeline,
    this.inventario,
    this.excluidoPorUsuario = false,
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

  /// SHA-256 del archivo original. El checkpoint se indexa con [versionPipeline].
  final String? huellaArchivo;
  final String? versionPipeline;
  final InventarioDocumento? inventario;

  /// ARQ-20: el usuario excluyó este documento (p. ej. quedó en error
  /// o es de otra persona). No cuenta en la evaluación, no bloquea
  /// la dieta y no se analiza; se conserva para poder reincluirlo.
  final bool excluidoPorUsuario;

  bool get completo =>
      estado == EstadoAnalisis.analizado && paginasAnalizadas == paginas;

  bool get mismaVersionPipeline =>
      versionPipeline == null || versionPipeline == versionPipelineDocumental;

  DocumentoClinico copiar({
    EstadoAnalisis? estado,
    TipoDocumento? tipo,
    DateTime? fecha,
    String? resumen,
    List<Hallazgo>? hallazgos,
    int? paginasAnalizadas,
    String? motor,
    String? huellaArchivo,
    String? versionPipeline,
    InventarioDocumento? inventario,
    int? paginas,
    bool? excluidoPorUsuario,
  }) =>
      DocumentoClinico(
        id: id,
        nombre: nombre,
        subido: subido,
        paginas: paginas ?? this.paginas,
        estado: estado ?? this.estado,
        tipo: tipo ?? this.tipo,
        fecha: fecha ?? this.fecha,
        resumen: resumen ?? this.resumen,
        hallazgos: hallazgos ?? this.hallazgos,
        paginasAnalizadas: paginasAnalizadas ?? this.paginasAnalizadas,
        motor: motor ?? this.motor,
        huellaArchivo: huellaArchivo ?? this.huellaArchivo,
        versionPipeline: versionPipeline ?? this.versionPipeline,
        inventario: inventario ?? this.inventario,
        excluidoPorUsuario: excluidoPorUsuario ?? this.excluidoPorUsuario,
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
        if (huellaArchivo != null) 'huella': huellaArchivo,
        if (versionPipeline != null) 'pipeline': versionPipeline,
        if (inventario != null) 'inventario': inventario!.aJson(),
        if (excluidoPorUsuario) 'excluido_usuario': true,
      };

  static DocumentoClinico deJson(Map<String, Object?> j) => DocumentoClinico(
        id: j['id']! as String,
        nombre: j['nombre']! as String,
        subido: DateTime.parse(j['subido']! as String),
        fecha: j['fecha'] == null
            ? null
            : DateTime.tryParse(j['fecha']! as String),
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
        huellaArchivo: j['huella'] as String?,
        versionPipeline: j['pipeline'] as String?,
        excluidoPorUsuario: j['excluido_usuario'] == true,
        inventario: j['inventario'] is Map
            ? InventarioDocumento.deJson(
                (j['inventario']! as Map).cast<String, Object?>(),
              )
            : null,
      );
}

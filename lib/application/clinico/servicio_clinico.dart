import 'dart:async';
import 'dart:typed_data';

import '../../ai/motor_analisis.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import 'extraccion.dart';

/// Página lista para la IA: imagen (PDF rasterizado, foto) o texto.
class PaginaDocumento {
  const PaginaDocumento.imagen(Uint8List this.imagen) : texto = null;
  const PaginaDocumento.texto(String this.texto) : imagen = null;

  final Uint8List? imagen;
  final String? texto;
}

class FormatoNoCompatible implements Exception {
  const FormatoNoCompatible(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Convierte cualquier documento admitido en páginas (todas sus hojas).
abstract interface class ConversorDocumentos {
  Future<List<PaginaDocumento>> paginas(String nombre, Uint8List bytes);
}

/// Archivo elegido por el usuario.
class ArchivoAdjunto {
  const ArchivoAdjunto(this.nombre, this.bytes);
  final String nombre;
  final Uint8List bytes;
}

abstract interface class SelectorDocumentos {
  Future<List<ArchivoAdjunto>> elegir();
}

/// Documentos clínicos (cifrados en el dispositivo) y su archivo original.
abstract interface class RepositorioClinico {
  Future<List<DocumentoClinico>> listar();
  Future<void> guardar(DocumentoClinico d);
  Future<void> borrar(String id);
  Future<void> guardarOriginal(String id, String nombre, Uint8List bytes);
  Future<Uint8List?> original(String id);
  Future<(String, DateTime)?> narrativa();
  Future<void> guardarNarrativa(String texto, DateTime fecha);
}

class RepositorioClinicoMemoria implements RepositorioClinico {
  final Map<String, DocumentoClinico> docs = {};
  final Map<String, Uint8List> originales = {};
  (String, DateTime)? _narrativa;

  @override
  Future<List<DocumentoClinico>> listar() async =>
      docs.values.toList()..sort((a, b) => b.subido.compareTo(a.subido));

  @override
  Future<void> guardar(DocumentoClinico d) async => docs[d.id] = d;

  @override
  Future<void> borrar(String id) async {
    docs.remove(id);
    originales.remove(id);
  }

  @override
  Future<void> guardarOriginal(String id, String nombre, Uint8List bytes) async =>
      originales[id] = bytes;

  @override
  Future<Uint8List?> original(String id) async => originales[id];

  @override
  Future<(String, DateTime)?> narrativa() async => _narrativa;

  @override
  Future<void> guardarNarrativa(String texto, DateTime fecha) async =>
      _narrativa = (texto, fecha);
}

/// Progreso del análisis de un documento.
class ProgresoAnalisis {
  const ProgresoAnalisis(this.documento, this.pagina, this.total, {this.fin = false, this.error});
  final String documento;
  final int pagina;
  final int total;
  final bool fin;
  final String? error;
}

/// INFORMES CLÍNICOS: el usuario solo adjunta. La IA lee TODAS las páginas
/// de cada documento, lo clasifica y extrae los datos; el motor clínico los
/// valida y alimenta el resumen, el perfil y la dieta.
class ServicioClinico {
  ServicioClinico({
    required this.repositorio,
    required this.conversor,
    required this.ia,
    required this.reloj,
    this.selector,
  });

  final RepositorioClinico repositorio;
  final ConversorDocumentos conversor;
  final MotorAnalisis ia;
  final SelectorDocumentos? selector;
  final DateTime Function() reloj;

  final _cambios = StreamController<void>.broadcast();

  /// Avisa cuando cambian los documentos o el resumen.
  Stream<void> get cambios => _cambios.stream;

  Future<List<DocumentoClinico>> documentos() => repositorio.listar();

  Future<PerfilClinico> perfil() async => evaluarClinica(await repositorio.listar());

  Future<InfoIa> infoIa() => ia.info();

  Stream<int> instalarIa() => ia.instalar();

  int _secuencia = 0;

  /// Guarda el original cifrado y analiza todas sus páginas.
  Stream<ProgresoAnalisis> adjuntar(ArchivoAdjunto a) async* {
    final ahora = reloj();
    final id = '${ahora.microsecondsSinceEpoch}_${_secuencia++}';
    List<PaginaDocumento> paginas;
    try {
      paginas = await conversor.paginas(a.nombre, a.bytes);
    } on FormatoNoCompatible catch (e) {
      yield ProgresoAnalisis(a.nombre, 0, 0, fin: true, error: e.mensaje);
      return;
    }
    if (paginas.isEmpty) {
      yield ProgresoAnalisis(a.nombre, 0, 0, fin: true, error: 'El documento no tiene páginas legibles.');
      return;
    }
    await repositorio.guardarOriginal(id, a.nombre, a.bytes);
    var doc = DocumentoClinico(
        id: id,
        nombre: a.nombre,
        subido: ahora,
        paginas: paginas.length,
        estado: EstadoAnalisis.pendiente);
    await repositorio.guardar(doc);
    _cambios.add(null);
    yield* _analizar(doc, paginas);
  }

  /// Vuelve a analizar un documento (p. ej. guardado sin IA o con error).
  Stream<ProgresoAnalisis> reanalizar(String id) async* {
    final doc = (await repositorio.listar()).where((d) => d.id == id).firstOrNull;
    final bytes = await repositorio.original(id);
    if (doc == null || bytes == null) return;
    yield* _analizar(doc, await conversor.paginas(doc.nombre, bytes));
  }

  /// Analiza los pendientes cuando la IA ya está lista.
  Stream<ProgresoAnalisis> analizarPendientes() async* {
    for (final d in await repositorio.listar()) {
      if (d.estado != EstadoAnalisis.analizado) yield* reanalizar(d.id);
    }
  }

  Stream<ProgresoAnalisis> _analizar(DocumentoClinico doc, List<PaginaDocumento> paginas) async* {
    final info = await ia.info();
    if (info.estado != EstadoIa.lista) {
      await repositorio.guardar(doc.copiar(estado: EstadoAnalisis.sinIa));
      _cambios.add(null);
      yield ProgresoAnalisis(doc.nombre, 0, paginas.length, fin: true);
      return;
    }
    final tipos = <TipoDocumento>[];
    final resumenes = <String>[];
    final hallazgos = <Hallazgo>[];
    DateTime? fecha;
    final total = paginas.length;
    try {
      for (var i = 0; i < total; i++) {
        yield ProgresoAnalisis(doc.nombre, i + 1, total);
        final p = paginas[i];
        final respuesta = p.imagen != null
            ? await ia.leerImagen(p.imagen!, instruccionParaPagina(i + 1, total))
            : await ia.redactar(instruccionTexto(p.texto!, i + 1, total));
        final r = interpretarPagina(respuesta, i + 1);
        if (r != null) {
          tipos.add(r.tipo);
          if (r.resumen.isNotEmpty) resumenes.add('Folio ${i + 1}: ${r.resumen}');
          hallazgos.addAll(r.hallazgos);
          fecha ??= r.fecha;
        }
        // Se guarda tras cada folio: si la app se cierra, no se pierde nada.
        doc = doc.copiar(
            paginasAnalizadas: i + 1,
            tipo: tipoDominante(tipos),
            fecha: fecha,
            resumen: resumenes.join('\n'),
            hallazgos: List.of(hallazgos),
            motor: info.modelo,
            estado: i + 1 == total ? EstadoAnalisis.analizado : EstadoAnalisis.pendiente);
        await repositorio.guardar(doc);
      }
      _cambios.add(null);
      unawaited(_actualizarNarrativa());
      yield ProgresoAnalisis(doc.nombre, total, total, fin: true);
    } on Object catch (e) {
      await repositorio.guardar(doc.copiar(estado: EstadoAnalisis.error));
      _cambios.add(null);
      yield ProgresoAnalisis(doc.nombre, doc.paginasAnalizadas, total, fin: true, error: '$e');
    }
  }

  Future<void> borrar(String id) async {
    await repositorio.borrar(id);
    _cambios.add(null);
    unawaited(_actualizarNarrativa());
  }

  /// Resumen redactado por la IA a partir de los datos ya validados por el
  /// motor (nunca de datos sin validar).
  Future<(String, DateTime)?> narrativa() => repositorio.narrativa();

  Future<void> _actualizarNarrativa() async {
    try {
      final p = await perfil();
      if (p.vacio || (await ia.info()).estado != EstadoIa.lista) return;
      final texto = await ia.redactar(instruccionNarrativa(p));
      final limpio = texto.trim();
      if (limpio.isNotEmpty) {
        await repositorio.guardarNarrativa(limpio, reloj());
        _cambios.add(null);
      }
    } on Object {
      // La narrativa es opcional: el resumen visual del motor no depende de ella.
    }
  }
}

/// Pide a la IA un resumen cercano y motivador SOLO con datos validados.
String instruccionNarrativa(PerfilClinico p) {
  final b = StringBuffer()
    ..writeln('Redacta en español, en 4–6 frases, un resumen claro, cercano y '
        'motivador de estos datos clínicos YA VALIDADOS. No diagnostiques, no '
        'añadas datos, no des dosis de medicamentos y termina recordando que '
        'lo revise su médico. Puedes usar 2 o 3 emojis.')
    ..writeln('Resultados:');
  for (final r in p.resultados) {
    b.writeln('- ${r.analito.nombre}: ${r.mensaje} (${r.nivel.etiqueta})');
  }
  if (p.diagnosticos.isNotEmpty) b.writeln('Diagnósticos: ${p.diagnosticos.join('; ')}');
  if (p.medicaciones.isNotEmpty) b.writeln('Medicación: ${p.medicaciones.join('; ')}');
  if (p.alergenos.isNotEmpty) {
    b.writeln('Alergias/intolerancias: ${p.alergenos.map((a) => a.etiqueta).join(', ')}');
  }
  if (p.ajustes.isNotEmpty) {
    b.writeln('Ajustes de la dieta: ${p.ajustes.keys.map((a) => a.etiqueta).join(', ')}');
  }
  return b.toString();
}

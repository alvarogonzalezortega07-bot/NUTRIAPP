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

/// Documento abierto: sabe cuántas páginas tiene y prepara cada una solo
/// cuando la IA la va a leer (no carga todos los folios en memoria).
abstract interface class DocumentoAbierto {
  int get total;
  Future<PaginaDocumento> pagina(int indice);
}

class DocumentoEnMemoria implements DocumentoAbierto {
  const DocumentoEnMemoria(this.paginas);
  final List<PaginaDocumento> paginas;
  @override
  int get total => paginas.length;
  @override
  Future<PaginaDocumento> pagina(int indice) async => paginas[indice];
}

/// Abre cualquier documento admitido (todas sus hojas).
abstract interface class ConversorDocumentos {
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes);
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

/// Progreso del análisis del documento en curso.
class ProgresoAnalisis {
  const ProgresoAnalisis(this.documento, this.pagina, this.total);
  final String documento;
  final int pagina;
  final int total;
}

/// INFORMES CLÍNICOS: el usuario solo adjunta. La IA se prepara sola y lee
/// TODAS las páginas de cada documento en segundo plano (aunque el usuario
/// cambie de pantalla), lo clasifica y extrae los datos; el motor clínico
/// los valida y alimenta el resumen, el perfil y la dieta.
class ServicioClinico {
  ServicioClinico({
    required this.repositorio,
    required this.conversor,
    required this.ia,
    required this.reloj,
    this.selector,
    this.esperaReintento = const Duration(seconds: 45),
  });

  final RepositorioClinico repositorio;
  final ConversorDocumentos conversor;
  final MotorAnalisis ia;
  final SelectorDocumentos? selector;
  final DateTime Function() reloj;
  final Duration esperaReintento;

  final _cambios = StreamController<void>.broadcast();

  /// Avisa cuando cambian los documentos, el progreso o el estado de la IA.
  Stream<void> get cambios => _cambios.stream;

  ProgresoAnalisis? _progreso;
  int? _preparacionIa;
  bool _procesando = false;
  bool _iniciado = false;
  int _secuencia = 0;
  final List<String> _avisos = [];

  /// Documento que se está analizando ahora mismo (null si ninguno).
  ProgresoAnalisis? get progreso => _progreso;

  /// Porcentaje de preparación de la IA (null si no se está preparando).
  int? get preparacionIa => _preparacionIa;

  /// Incidencias recientes para mostrar al usuario.
  List<String> get avisos => List.unmodifiable(_avisos);

  bool get procesando => _procesando;

  void _avisar() => _cambios.add(null);

  Future<List<DocumentoClinico>> documentos() => repositorio.listar();

  Future<PerfilClinico> perfil() async => evaluarClinica(await repositorio.listar());

  Future<InfoIa> infoIa() => ia.info();

  /// Arranque automático (al abrir la app): prepara la IA sin que el
  /// usuario tenga que hacer nada y analiza lo que quedase pendiente.
  Future<void> iniciar() async {
    if (_iniciado) return;
    _iniciado = true;
    // Los análisis interrumpidos se reanudan solos desde el folio en que iban.
    for (final d in await repositorio.listar()) {
      if (d.estado == EstadoAnalisis.error) {
        await repositorio.guardar(d.copiar(estado: EstadoAnalisis.pendiente));
      }
    }
    await _prepararIa();
  }

  Future<void> _prepararIa() async {
    final info = await ia.info();
    if (info.estado == EstadoIa.noDisponible) return;
    if (info.estado != EstadoIa.lista) {
      try {
        await for (final p in ia.instalar()) {
          _preparacionIa = p;
          _avisar();
        }
      } on Object {
        _preparacionIa = null;
        _avisar();
        // Reintento automático: la descarga se reanuda donde se quedó.
        Timer(esperaReintento, () => unawaited(_prepararIa()));
        return;
      }
      _preparacionIa = null;
      _avisar();
    }
    await _procesar();
  }

  /// Guarda cada archivo cifrado y pone su análisis en cola. Devuelve los
  /// errores (formato no compatible, documento vacío…) por archivo.
  Future<List<String>> adjuntar(List<ArchivoAdjunto> archivos) async {
    final errores = <String>[];
    for (final a in archivos) {
      try {
        final abierto = await conversor.abrir(a.nombre, a.bytes);
        if (abierto.total == 0) {
          errores.add('«${a.nombre}»: no tiene páginas legibles.');
          continue;
        }
        final ahora = reloj();
        final id = '${ahora.microsecondsSinceEpoch}_${_secuencia++}';
        await repositorio.guardarOriginal(id, a.nombre, a.bytes);
        await repositorio.guardar(DocumentoClinico(
            id: id,
            nombre: a.nombre,
            subido: ahora,
            paginas: abierto.total,
            estado: EstadoAnalisis.pendiente));
      } on FormatoNoCompatible catch (e) {
        errores.add('«${a.nombre}»: ${e.mensaje}');
      } on Object catch (e) {
        errores.add('«${a.nombre}»: no se pudo guardar ($e).');
      }
    }
    _avisar();
    unawaited(_procesar());
    return errores;
  }

  /// Vuelve a analizar un documento desde el primer folio.
  Future<void> reanalizar(String id) async {
    final d = (await repositorio.listar()).where((x) => x.id == id).firstOrNull;
    if (d == null) return;
    await repositorio.guardar(DocumentoClinico(
        id: d.id,
        nombre: d.nombre,
        subido: d.subido,
        paginas: d.paginas,
        estado: EstadoAnalisis.pendiente));
    _avisar();
    await _procesar();
  }

  /// Espera a que termine la cola (para pruebas y para el arranque).
  Future<void> esperar() async {
    while (_procesando) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  /// Cola de análisis: un documento tras otro, folio a folio, guardando
  /// después de cada folio (si la app se cierra, continúa donde iba).
  Future<void> _procesar() async {
    if (_procesando) return;
    _procesando = true;
    var hubo = false;
    try {
      while (true) {
        final pendientes = (await repositorio.listar())
            .where((d) => d.estado != EstadoAnalisis.analizado && d.estado != EstadoAnalisis.error)
            .toList()
          ..sort((a, b) => a.subido.compareTo(b.subido));
        if (pendientes.isEmpty) break;
        final info = await ia.info();
        if (info.estado != EstadoIa.lista) {
          for (final d in pendientes) {
            if (d.estado == EstadoAnalisis.pendiente && d.paginasAnalizadas == 0) {
              await repositorio.guardar(d.copiar(estado: EstadoAnalisis.sinIa));
            }
          }
          break;
        }
        await _analizar(pendientes.first, info.modelo);
        hubo = true;
      }
    } finally {
      _procesando = false;
      _progreso = null;
      _avisar();
    }
    if (hubo) await _actualizarNarrativa();
  }

  Future<void> _analizar(DocumentoClinico doc, String modelo) async {
    try {
      final bytes = await repositorio.original(doc.id);
      if (bytes == null) throw StateError('No se encuentra el archivo original.');
      final abierto = await conversor.abrir(doc.nombre, bytes);
      final total = abierto.total;
      final hallazgos = [...doc.hallazgos];
      final resumenes = [
        if (doc.resumen.isNotEmpty) ...doc.resumen.split('\n'),
      ];
      final tipos = [if (doc.tipo != TipoDocumento.otro) doc.tipo];
      var fecha = doc.fecha;
      var d = doc.copiar(estado: EstadoAnalisis.pendiente, motor: modelo);
      for (var i = doc.paginasAnalizadas; i < total; i++) {
        _progreso = ProgresoAnalisis(doc.nombre, i + 1, total);
        _avisar();
        final r = await _leerPagina(await abierto.pagina(i), i + 1, total);
        if (r != null) {
          tipos.add(r.tipo);
          resumenes.add('Folio ${i + 1}: ${r.resumen.isEmpty ? 'sin texto relevante' : r.resumen}');
          hallazgos.addAll(r.hallazgos);
          fecha ??= r.fecha;
        } else {
          resumenes.add('Folio ${i + 1}: no se pudo leer con claridad.');
        }
        d = d.copiar(
            paginasAnalizadas: i + 1,
            tipo: tipoDominante(tipos),
            fecha: fecha,
            resumen: resumenes.join('\n'),
            hallazgos: List.of(hallazgos),
            estado: i + 1 == total ? EstadoAnalisis.analizado : EstadoAnalisis.pendiente);
        await repositorio.guardar(d);
      }
      if (d.estado != EstadoAnalisis.analizado) {
        await repositorio.guardar(d.copiar(estado: EstadoAnalisis.analizado));
      }
    } on Object catch (e) {
      final actual =
          (await repositorio.listar()).where((x) => x.id == doc.id).firstOrNull ?? doc;
      await repositorio.guardar(actual.copiar(estado: EstadoAnalisis.error));
      _avisos.add('«${doc.nombre}»: el análisis se detuvo ($e). Pulsa ↻ para reanudarlo.');
    }
  }

  /// Lee un folio; si la respuesta no es JSON válido, lo pide una vez más.
  Future<AnalisisPagina?> _leerPagina(PaginaDocumento p, int pagina, int total) async {
    for (var intento = 0; intento < 2; intento++) {
      final previo = intento == 0
          ? ''
          : 'IMPORTANTE: responde SOLO con el objeto JSON, sin texto antes ni después.\n';
      final respuesta = p.imagen != null
          ? await ia.leerImagen(p.imagen!, previo + instruccionParaPagina(pagina, total))
          : await ia.redactar(previo + instruccionTexto(p.texto!, pagina, total));
      final r = interpretarPagina(respuesta, pagina);
      if (r != null) return r;
    }
    return null;
  }

  Future<void> borrar(String id) async {
    await repositorio.borrar(id);
    _avisar();
    unawaited(_actualizarNarrativa());
  }

  /// Resumen redactado por la IA a partir de los datos ya validados por el
  /// motor (nunca de datos sin validar).
  Future<(String, DateTime)?> narrativa() => repositorio.narrativa();

  Future<void> _actualizarNarrativa() async {
    try {
      final p = await perfil();
      if (p.vacio || (await ia.info()).estado != EstadoIa.lista) return;
      final texto = (await ia.redactar(instruccionNarrativa(p))).trim();
      if (texto.isNotEmpty) {
        await repositorio.guardarNarrativa(texto, reloj());
        _avisar();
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

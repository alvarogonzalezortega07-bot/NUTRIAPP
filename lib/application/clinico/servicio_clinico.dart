import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:cryptography/dart.dart';

import 'dart:typed_data';

import '../../ai/cancelacion_ia.dart';
import '../../ai/errores_ia.dart';
import '../../ai/motor_analisis.dart';
import '../../ai/presupuesto_tokens.dart';
import '../../ai/prioridad_inferencia.dart';
import '../../ai/validacion_narrativa.dart';
import '../../domain/clinico/analitos.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/clinico/pipeline_documental.dart';
import '../../domain/clinico/revision_hallazgos.dart';
import '../../domain/motor/modelos.dart' show Sexo;
import 'extraccion.dart';
import 'extraccion_formatos.dart' show maxPaginasDocumento;
import 'huella_archivo.dart';
import 'lectura_rapida.dart';

/// Página lista para la IA: imagen (PDF rasterizado, foto) o texto.
class PaginaDocumento {
  const PaginaDocumento.imagen(Uint8List this.imagen)
      : texto = null,
        esAvisoExtraccion = false;
  const PaginaDocumento.texto(String this.texto)
      : imagen = null,
        esAvisoExtraccion = false;

  /// Folio mixto (IA-33): texto digital e imagen del mismo folio; ambos
  /// se procesan, ninguno oculta al otro.
  const PaginaDocumento.mixta(String this.texto, Uint8List this.imagen)
      : esAvisoExtraccion = false;

  /// IA2-12: aviso generado por el propio conversor (contenido no
  /// procesado declarado, IA-35). No es contenido del documento: se
  /// registra sin gastar una inferencia en «analizar» el aviso. La
  /// marca es interna y no puede falsificarse desde el texto adjunto.
  const PaginaDocumento.aviso(String this.texto)
      : imagen = null,
        esAvisoExtraccion = true;

  final Uint8List? imagen;
  final String? texto;
  final bool esAvisoExtraccion;
}

/// IA2-01: ¿aporta el OCR de la imagen contenido que el texto digital
/// del mismo folio no trae ya? Un logo o membrete reconocido por OCR
/// (tokens ya presentes en el texto, o nada) no debe forzar una
/// inferencia de visión por folio; cifras o palabras nuevas sí.
bool ocrAportaContenidoNuevo(String textoDigital, String ocr) {
  final digital = normalizarTexto(textoDigital).split(' ').toSet();
  for (final w in normalizarTexto(ocr).split(' ')) {
    if (w.isEmpty) continue;
    final esNumero = RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(w);
    if ((esNumero || w.length >= 4) && !digital.contains(w)) return true;
  }
  return false;
}

/// IA-43: el documento se borró o se reanalizó durante el análisis.
class _AnalisisObsoleto implements Exception {
  const _AnalisisObsoleto();
}

/// RA3-IA-04: presupuesto de sesión agotado DENTRO de un folio
/// fragmentado o de una consulta de visión: pausa recuperable, el
/// folio no se marca analizado y se reanuda desde el checkpoint.
class _PausaSesion implements Exception {
  const _PausaSesion();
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

/// Lee el texto de una imagen en el propio dispositivo (reconocimiento
/// óptico de caracteres, sin internet). Es cientos de veces más rápido que
/// pedir a la IA que «mire» la imagen.
/// IA-38: resultado OCR con confianza (0–1) y líneas dudosas.
class ResultadoOcr {
  const ResultadoOcr(this.texto, {this.confianza, this.lineasDudosas = 0});
  final String texto;
  final double? confianza;
  final int lineasDudosas;

  /// Valores críticos con OCR dudoso exigen verificación visual.
  bool get requiereVision =>
      (confianza != null && confianza! < 0.70) || lineasDudosas > 0;
}

abstract interface class LectorTexto {
  Future<String> leer(Uint8List imagen);
}

/// OCR que además informa confianza (IA-38).
abstract interface class LectorTextoConConfianza implements LectorTexto {
  Future<ResultadoOcr> leerConConfianza(Uint8List imagen);
}

/// PERF-IA-02: OCR con recursos nativos liberables (ML Kit).
abstract interface class LectorTextoCerrable implements LectorTexto {
  Future<void> cerrar();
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

  /// IA2-06: un documento por id sin listar/descifrar toda la colección
  /// (cada checkpoint del análisis lo necesita).
  Future<DocumentoClinico?> obtener(String id);
  Future<void> guardar(DocumentoClinico d);
  Future<void> borrar(String id);
  Future<void> guardarOriginal(String id, String nombre, Uint8List bytes);
  Future<Uint8List?> original(String id);
  Future<(String, DateTime)?> narrativa();

  /// IA-50: huella de datos+modelo+prompt con la que se redactó.
  Future<String?> huellaNarrativa() async => null;
  Future<void> guardarNarrativa(String texto, DateTime fecha, {String? huella});
}

class RepositorioClinicoMemoria implements RepositorioClinico {
  final Map<String, DocumentoClinico> docs = {};
  final Map<String, Uint8List> originales = {};
  (String, DateTime)? _narrativa;
  String? _huellaNarrativa;

  @override
  Future<List<DocumentoClinico>> listar() async =>
      docs.values.toList()..sort((a, b) => b.subido.compareTo(a.subido));

  @override
  Future<DocumentoClinico?> obtener(String id) async => docs[id];

  @override
  Future<void> guardar(DocumentoClinico d) async => docs[d.id] = d;

  @override
  Future<void> borrar(String id) async {
    docs.remove(id);
    originales.remove(id);
    _narrativa = null;
  }

  @override
  Future<void> guardarOriginal(
    String id,
    String nombre,
    Uint8List bytes,
  ) async =>
      originales[id] = bytes;

  @override
  Future<Uint8List?> original(String id) async => originales[id];

  @override
  Future<(String, DateTime)?> narrativa() async => _narrativa;

  @override
  Future<String?> huellaNarrativa() async => _huellaNarrativa;

  @override
  Future<void> guardarNarrativa(
    String texto,
    DateTime fecha, {
    String? huella,
  }) async {
    _narrativa = (texto, fecha);
    _huellaNarrativa = huella;
  }
}

/// Progreso del análisis del documento en curso.
class ProgresoAnalisis {
  const ProgresoAnalisis(this.documento, this.pagina, this.total);
  final String documento;
  final int pagina;
  final int total;
}

/// IA-45: lectura rápida en isolate sin capturar el servicio.
Future<LecturaRapida> _lecturaRapidaAislada(String texto, int pagina) {
  final args = (texto, pagina);
  return Isolate.run(() => lecturaRapida(args.$1, args.$2));
}

/// INFORMES CLÍNICOS: al adjuntar o pedir reanudar, prepara Gemma y analiza
/// todas las páginas en segundo plano. La apertura/navegación normal no
/// carga el runtime ni ejecuta inferencias.
class ServicioClinico {
  ServicioClinico({
    required this.repositorio,
    required this.conversor,
    required this.ia,
    required this.reloj,
    this.selector,
    this.ocr,
    this.sexo,
  });

  /// RA-39: sexo del perfil para umbrales dependientes (HDL): el
  /// resumen de Informes/Perfil valora igual que la dieta.
  final Future<Sexo?> Function()? sexo;

  /// Lectura rápida del texto de cada folio (null: la IA lee la imagen).
  final LectorTexto? ocr;

  /// Texto máximo por consulta a la IA y folios por bloque (IA2-03).
  /// Un bloque de varios folios puede superar el fragmento de un folio
  /// suelto: manda la estimación de tokens del bloque, no el tope de
  /// caracteres, que solo acota el peor caso.
  static const maxCaracteresBloque = 6000;
  static const maxFoliosBloque = 6; // IA2-03

  /// Tope de un adjunto: por encima, se rechaza con aviso en español y no
  /// se congela el pipeline ni se hashea un archivo enorme en la UI.
  static const maxBytesAdjunto = 80 * 1024 * 1024;

  /// PERF-IA-01/PERF3-IA-02: sesión continua máx. 3 min (el LLM local
  /// dispara throttling térmico en 60–120 s). Pasado
  /// este tiempo se pausa para enfriar y el agente reprograma con
  /// backoff; antes la cola podía inferir durante horas seguidas.
  static const presupuestoSesionAnalisis = Duration(minutes: 3);

  static List<String> _fragmentosTexto(
    String texto, {
    int maximo = maxCaracteresFragmento,
  }) =>
      fragmentarSinTruncar(texto, maximo: maximo);

  static AnalisisPagina _unirFragmentos(List<AnalisisPagina> paginas) {
    final unicos = <String, Hallazgo>{};
    for (final parte in paginas) {
      for (final h in parte.hallazgos) {
        final clave = [
          h.tipo.name,
          h.analito ?? '',
          h.texto.trim().toLowerCase(),
          h.valor ?? '',
          h.unidad ?? '',
          h.refMin ?? '',
          h.refMax ?? '',
          h.pagina,
        ].join('|');
        unicos.putIfAbsent(clave, () => h);
      }
    }
    final tipos = paginas.map((p) => p.tipo).toList();
    return AnalisisPagina(
      tipo: tipoDominante(tipos),
      fecha: paginas.map((p) => p.fecha).whereType<DateTime>().firstOrNull,
      resumen: paginas
          .map((p) => p.resumen.trim())
          .where((s) => s.isNotEmpty)
          .join(' '),
      hallazgos: unicos.values.toList(),
    );
  }

  final RepositorioClinico repositorio;
  final ConversorDocumentos conversor;
  final MotorAnalisis ia;
  final SelectorDocumentos? selector;
  final DateTime Function() reloj;

  final _cambios = StreamController<void>.broadcast();
  final _actividad = StreamController<void>.broadcast();
  DateTime? _ultimaActividad;
  Timer? _timerActividad;

  /// Avisa cuando cambian los documentos, el progreso o el estado de la IA.
  Stream<void> get cambios => _cambios.stream;
  Stream<void> get actividad => _actividad.stream;

  ProgresoAnalisis? _progreso;
  int? _preparacionIa;
  bool _procesando = false;
  bool _iniciado = false;

  /// RA3-IA-05: la última sesión terminó en pausa (presupuesto/térmica)
  /// o cancelación: no se infiere la narrativa hasta reanudar y terminar.
  bool _pausaSesionActiva = false;

  /// RA3-IA-04: límite de la sesión en curso, comprobado también dentro
  /// de folios fragmentados y antes de cada consulta de visión.
  DateTime? _limiteSesionActual;

  void _comprobarLimiteSesion() {
    final limite = _limiteSesionActual;
    if (limite != null && !reloj().isBefore(limite)) {
      throw const _PausaSesion();
    }
  }

  Completer<void>? _finProcesado;

  /// IA-21: token del análisis en curso; cancelar lo invalida y ningún
  /// reintento o fragmento posterior del mismo bloque se ejecuta.
  TokenCancelacion _tokenAnalisis = TokenCancelacion();
  bool get _cancelado => _tokenAnalisis.cancelado;
  Future<void>? _preparacionEnCurso;
  bool _preparacionSolicitada = false;
  int _secuencia = 0;
  final List<String> _avisos = [];

  /// IA-43: generación por documento. Borrar/reanalizar la incrementa y el
  /// análisis en curso aborta sin guardar; confirmar/descartar se serializa
  /// con los checkpoints y sus marcas se fusionan al guardar.
  final Map<String, int> _generaciones = {};
  final Map<String, Future<void>> _bloqueos = {};

  /// IA-44/SEG-07: época de cuenta. Al cambiar de cuenta se incrementa
  /// y se cancela el análisis: ningún checkpoint del análisis en curso
  /// puede guardarse en el espacio de la cuenta nueva.
  int _epocaCuenta = 0;

  void invalidarPorCambioCuenta() {
    _epocaCuenta++;
    _tokenAnalisis.cancelar();
    _abiertosCache.clear();
    // RA3-ARQ-04: la caché de documentos/perfil también es de la
    // cuenta anterior; antes sobrevivía al cambio y se leían datos
    // clínicos de la otra cuenta (5 s de caché + perfil por
    // identidad). La lectura en curso tampoco puede poblarla al
    // completar: documentos() comprueba la época al volver.
    _cacheDocumentos = null;
    _cachePerfil = null;
    _docsDelPerfil = null;
    _cacheSexo = null;
    _cacheEn = null;
    _documentosEnCurso = null;
    _avisos.clear();
    unawaited(ia.cancelarFondo());
  }

  /// IA2-05: documento ya abierto al adjuntar, reutilizado al analizar.
  /// Antes se extraía/decodificaba todo dos veces (al adjuntar solo para
  /// contar folios y otra vez al analizar): en imágenes, decodificar y
  /// codificar PNG de todas las teselas por duplicado. Caché acotada
  /// por coste retenido y número de documentos; la huella garantiza que
  /// es el mismo archivo.
  final Map<String, ({DocumentoAbierto abierto, String huella, int coste})>
      _abiertosCache = {};
  // RA3-IA-18: caché acotada a 48 MB reales (ver _costeAbierto).
  static const _maxCacheAbiertosBytes = 48 * 1024 * 1024;
  static const _maxCacheAbiertosDocs = 2;

  void _guardarEnCacheAbiertos(
    String id,
    DocumentoAbierto abierto,
    String huella,
    int coste,
  ) {
    if (coste > _maxCacheAbiertosBytes) return;
    _abiertosCache.remove(id);
    _abiertosCache[id] = (abierto: abierto, huella: huella, coste: coste);
    var total = _abiertosCache.values.fold<int>(0, (s, e) => s + e.coste);
    while (_abiertosCache.length > _maxCacheAbiertosDocs ||
        total > _maxCacheAbiertosBytes) {
      final primero = _abiertosCache.keys.first;
      total -= _abiertosCache.remove(primero)!.coste;
    }
  }

  static int _costeAbierto(DocumentoAbierto abierto, int bytesOriginal) {
    // RA3-IA-18: coste real retenido: original + imágenes + texto
    // (UTF-16 en memoria, 2 bytes/carácter). Antes el texto contaba
    // 1 byte/carácter y el original no sumaba si había páginas.
    var coste = bytesOriginal;
    if (abierto is DocumentoEnMemoria) {
      for (final p in abierto.paginas) {
        coste += (p.imagen?.length ?? 0) + (p.texto?.length ?? 0) * 2;
      }
    }
    return coste;
  }

  int _generacion(String id) => _generaciones[id] ?? 0;

  void _invalidar(String id) => _generaciones[id] = _generacion(id) + 1;

  Future<T> _conBloqueoDoc<T>(String id, Future<T> Function() accion) {
    final anterior = _bloqueos[id] ?? Future<void>.value();
    late final Future<T> resultado;
    resultado = anterior.then((_) => accion());
    _bloqueos[id] = resultado.then<void>((_) {}, onError: (_) {});
    return resultado;
  }

  /// Documento que se está analizando ahora mismo (null si ninguno).
  ProgresoAnalisis? get progreso => _progreso;

  /// Porcentaje de preparación de la IA (null si no se está preparando).
  int? get preparacionIa => _preparacionIa;

  /// Incidencias recientes para mostrar al usuario.
  List<String> get avisos => List.unmodifiable(_avisos);

  /// PERF2-05: avisos acotados; la lista crecía sin límite durante
  /// toda la sesión y se recorría en cada cálculo del agente.
  static const maxAvisos = 50;

  void _anotarAviso(String aviso) {
    _avisos.add(aviso);
    if (_avisos.length > maxAvisos) {
      _avisos.removeRange(0, _avisos.length - maxAvisos);
    }
  }

  bool get procesando => _procesando;

  /// RA3-ARQ-18: generación de la caché de lectura. Cada aviso la
  /// incrementa; una lectura en curso que completa después de un
  /// borrado/purga no puede repoblar la caché con el documento
  /// purgado (resurrección por caché).
  int _generacionCache = 0;

  void _avisar() {
    // PERF-ARQ-05: cualquier cambio invalida la caché de lectura.
    // PERF2-05: el perfil se invalida por identidad de documentos.
    _generacionCache++;
    _cacheDocumentos = null;
    _cachePerfil = null;
    _docsDelPerfil = null;
    if (!_cambios.isClosed) _cambios.add(null);
  }

  List<DocumentoClinico>? _cacheDocumentos;
  PerfilClinico? _cachePerfil;
  List<DocumentoClinico>? _docsDelPerfil;
  Future<List<DocumentoClinico>>? _documentosEnCurso;
  DateTime? _cacheEn;

  bool get _cacheVigente =>
      _cacheEn != null &&
      DateTime.now().difference(_cacheEn!) < const Duration(seconds: 5);

  void _avisarActividad() {
    if (_actividad.isClosed) return;
    final ahora = DateTime.now();
    final ultima = _ultimaActividad;
    if (ultima == null ||
        ahora.difference(ultima) >= const Duration(milliseconds: 250)) {
      _ultimaActividad = ahora;
      _actividad.add(null);
      return;
    }
    _timerActividad ??= Timer(const Duration(milliseconds: 250), () {
      _timerActividad = null;
      if (_actividad.isClosed) return;
      _ultimaActividad = DateTime.now();
      _actividad.add(null);
    });
  }

  /// PERF-ARQ-05: una sola lectura compartida (single-flight + caché
  /// corta invalidada al avisar); antes cada refresco relistaba y
  /// descifraba todos los documentos.
  Future<List<DocumentoClinico>> documentos() {
    final cache = _cacheDocumentos;
    if (cache != null && _cacheVigente) return Future.value(cache);
    final epoca = _epocaCuenta;
    final generacion = _generacionCache;
    final enCurso = _documentosEnCurso;
    if (enCurso != null) return enCurso;
    late final Future<List<DocumentoClinico>> lectura;
    lectura = repositorio.listar().then((docs) {
      // RA3-ARQ-04/18: si la cuenta cambió o hubo un aviso
      // (borrado/purga) mientras se leía, el resultado es de antes:
      // se devuelve a quien lo pidió pero no pobla la caché.
      if (epoca == _epocaCuenta && generacion == _generacionCache) {
        _cacheDocumentos = docs;
        _cacheEn = DateTime.now();
      }
      return docs;
    }).whenComplete(() {
      if (identical(_documentosEnCurso, lectura)) {
        _documentosEnCurso = null;
      }
    });
    _documentosEnCurso = lectura;
    return lectura;
  }

  Sexo? _cacheSexo;

  Future<PerfilClinico> perfil() async {
    final sexoActual = await sexo?.call();
    final docs = await documentos();
    // PERF2-05 + RA-39: evaluarClinica recorre todos los hallazgos;
    // el perfil cacheado solo vale si la lista de documentos es la
    // misma instancia (caché del repositorio sin cambios) Y el sexo
    // del perfil (umbrales HDL) no ha cambiado.
    final cache = _cachePerfil;
    if (cache != null &&
        identical(_docsDelPerfil, docs) &&
        _cacheSexo == sexoActual) {
      return cache;
    }
    final perfil = evaluarClinica(docs, sexo: sexoActual);
    _cachePerfil = perfil;
    _docsDelPerfil = docs;
    _cacheSexo = sexoActual;
    return perfil;
  }

  Future<InfoIa> infoIa() => ia.info();

  /// PERF-IA-02: libera modelo y reconocedor OCR (segundo plano/presión).
  Future<void> liberarRecursos() async {
    await ia.liberarMemoria();
    final o = ocr;
    if (o is LectorTextoCerrable) await o.cerrar();
  }

  /// Recuperación ligera de registros incompletos. El agente de IA inicia la
  /// descarga al entrar en la app; aquí no se infiere al abrir un apartado.
  Future<void> iniciar() {
    if (_iniciado) return Future<void>.value();
    // Los documentos aún pendientes se reanudan desde su checkpoint.
    // Los fallidos permanecen detenidos hasta una acción explícita: evita
    // ciclos de reintento infinitos y conserva el diagnóstico del error.
    _iniciado = true;
    return Future<void>.value();
  }

  /// IA-14/PERF-IA-04: precarga solo si hay trabajo procesable; los
  /// documentos en error no se reanudan solos, así que precargar por
  /// ellos cargaba 3,66 GB sin inferir nunca.
  Future<void> precargarSinInferencia() async {
    final docs = await repositorio.listar();
    final hayTrabajo = docs.any(
      (d) =>
          d.estado != EstadoAnalisis.analizado &&
          d.estado != EstadoAnalisis.error &&
          !d.excluidoPorUsuario,
    );
    if (hayTrabajo) await ia.precargar();
  }

  /// Cancela el análisis en curso y conserva checkpoints y originales.
  Future<void> cancelarAnalisis() async {
    _tokenAnalisis.cancelar();
    await ia.cancelarFondo();
    _anotarAviso('Análisis cancelado. Los folios ya guardados se conservan.');
    _avisar();
  }

  /// Reanuda documentos pendientes cuando Gemma ya está en el dispositivo.
  /// Las llamadas simultáneas comparten la misma preparación.
  Future<void> reanudarPendientes() async {
    if (_procesando) return;
    await iniciar();
    final pendientes = await repositorio.listar();
    if (!pendientes.any(
      (d) =>
          d.estado != EstadoAnalisis.analizado &&
          d.estado != EstadoAnalisis.error &&
          !d.excluidoPorUsuario,
    )) {
      return;
    }
    await _prepararIa();
  }

  Future<void> _prepararIa() {
    _preparacionSolicitada = true;
    return _preparacionEnCurso ??= _drenarPreparaciones().whenComplete(() {
      _preparacionEnCurso = null;
      if (_preparacionSolicitada) unawaited(_prepararIa());
    });
  }

  Future<void> _drenarPreparaciones() async {
    while (_preparacionSolicitada) {
      _preparacionSolicitada = false;
      try {
        await _prepararIaUnaVez();
      } on Object catch (e) {
        _preparacionIa = null;
        _anotarAviso(
          'No se pudo iniciar el análisis: ${mensajeIaParaUsuario(e)}. Puedes volver a intentarlo.',
        );
        _avisar();
      }
    }
  }

  Future<void> _prepararIaUnaVez() async {
    await iniciar();
    final info = await ia.info();
    if (info.estado == EstadoIa.noDisponible) return;
    if (!info.modeloEnDispositivo) {
      try {
        await for (final p in ia.instalar()) {
          _preparacionIa = p;
          _avisarActividad();
        }
      } on Object {
        _preparacionIa = null;
        _anotarAviso(
          'La IA local aún se está preparando: el análisis empezará solo cuando esté lista.',
        );
        _avisar();
        return;
      }
      _preparacionIa = null;
      _avisarActividad();
    }
    try {
      await ia.precalentar();
    } on Object {
      _anotarAviso(
        'Gemma está verificada; la comprobación se reintentará antes de analizar.',
      );
      _avisar();
      return;
    }
    await _procesar();
  }

  /// Guarda cada archivo cifrado y pone su análisis en cola. Devuelve los
  /// errores (formato no compatible, documento vacío…) por archivo.
  static const maxArchivosAdjuntos = 20;
  // RA3-IA-18: lote acotado a 96 MB en memoria (antes 160 MB, que
  // sumados a la caché de abiertos y al cifrado presionaban la RAM
  // junto a Gemma). El selector comprueba antes de leer bytes.
  static const maxBytesLoteAdjuntos = 96 * 1024 * 1024;

  Future<List<String>> adjuntar(List<ArchivoAdjunto> archivos) async {
    final errores = <String>[];
    if (archivos.length > maxArchivosAdjuntos) {
      return [
        'Demasiados archivos a la vez (máximo $maxArchivosAdjuntos). '
            'Adjúntalos en lotes más pequeños.',
      ];
    }
    final totalBytes = archivos.fold<int>(0, (s, a) => s + a.bytes.length);
    if (totalBytes > maxBytesLoteAdjuntos) {
      return [
        'El lote supera 96 MB en total. Adjunta menos documentos cada vez.',
      ];
    }
    // IA2-05: una sola lectura de la colección por lote (antes una por
    // archivo, descifrando todos los documentos cada vez).
    final existentes = await repositorio.listar();
    for (final a in archivos) {
      try {
        if (a.bytes.isEmpty) {
          errores.add('«${a.nombre}»: el archivo está vacío.');
          continue;
        }
        if (a.bytes.length > maxBytesAdjunto) {
          errores.add(
            '«${a.nombre}»: el archivo supera 80 MB. Reduce el tamaño o divide el documento.',
          );
          continue;
        }
        final huella = await huellaSha256Async(a.bytes);
        final duplicado = existentes.where(
          (d) =>
              d.huellaArchivo == huella &&
              (d.versionPipeline ?? versionPipelineDocumental) ==
                  versionPipelineDocumental,
        );
        if (duplicado.isNotEmpty) {
          final d = duplicado.first;
          // IA-42: duplicado en error se reanuda de verdad, no solo se
          // promete. RA-42: si estaba excluido por el usuario, volver a
          // adjuntarlo lo reincluye (la acción expresa manda).
          if (d.excluidoPorUsuario || d.estado == EstadoAnalisis.error) {
            await repositorio.guardar(
              d.copiar(
                excluidoPorUsuario: false,
                estado: d.estado == EstadoAnalisis.error
                    ? EstadoAnalisis.pendiente
                    : d.estado,
              ),
            );
          }
          _anotarAviso(
            d.excluidoPorUsuario
                ? '«${a.nombre}»: ya estaba adjunto y excluido; se vuelve a incluir.'
                : d.estado == EstadoAnalisis.analizado
                    ? '«${a.nombre}»: ya estaba adjunto y analizado. Se reutiliza el resultado.'
                    : '«${a.nombre}»: ya estaba adjunto. Se continúa su análisis.',
          );
          continue;
        }
        final abierto = await conversor.abrir(a.nombre, a.bytes);
        if (abierto.total > maxPaginasDocumento) {
          errores.add(
            '«${a.nombre}»: supera el máximo de $maxPaginasDocumento '
            'folios. Divide el documento para analizarlo.',
          );
          continue;
        }
        if (abierto.total == 0) {
          errores.add('«${a.nombre}»: no tiene páginas legibles.');
          continue;
        }
        final ahora = reloj();
        final id = '${ahora.microsecondsSinceEpoch}_${_secuencia++}';
        await repositorio.guardarOriginal(id, a.nombre, a.bytes);
        final nuevo = DocumentoClinico(
          id: id,
          nombre: a.nombre,
          subido: ahora,
          paginas: abierto.total,
          estado: EstadoAnalisis.pendiente,
          huellaArchivo: huella,
          versionPipeline: versionPipelineDocumental,
          inventario: inventarioPendiente(
            huellaArchivo: huella,
            total: abierto.total,
          ),
        );
        await repositorio.guardar(nuevo);
        existentes.add(nuevo);
        // RA3-IA-18: en lotes grandes no se retiene el documento
        // abierto; se reabre al analizar desde el original cifrado.
        if (totalBytes <= 32 * 1024 * 1024) {
          _guardarEnCacheAbiertos(
            id,
            abierto,
            huella,
            _costeAbierto(abierto, a.bytes.length),
          );
        }
      } on FormatoNoCompatible catch (e) {
        errores.add('«${a.nombre}»: ${e.mensaje}');
      } on Object catch (e) {
        errores.add(
          '«${a.nombre}»: no se pudo guardar (${mensajeIaParaUsuario(e)}).',
        );
      }
    }
    _avisar();
    if (errores.length < archivos.length) unawaited(_prepararIa());
    return errores;
  }

  /// Revisión por el usuario: marca (o restaura) como mal leído el valor de
  /// un analito en un folio concreto. El dato original se conserva en el
  /// documento; solo deja de contar en la evaluación y en la dieta.
  Future<void> descartarDato({
    required String documentoId,
    required int pagina,
    required String analitoClave,
    bool descartar = true,
  }) async {
    await _conBloqueoDoc(documentoId, () async {
      final d = await repositorio.obtener(documentoId);
      if (d == null) return;
      var cambio = false;
      final nuevos = [
        for (final h in d.hallazgos)
          if (h.tipo == TipoHallazgo.resultado &&
              h.pagina == pagina &&
              identificarAnalito(h.analito ?? h.texto)?.clave == analitoClave &&
              h.descartado != descartar)
            () {
              cambio = true;
              return h.conDescartado(descartar);
            }()
          else
            h,
      ];
      if (!cambio) return;
      await repositorio.guardar(d.copiar(hallazgos: nuevos));
      _avisar();
    });
  }

  /// El usuario confirma un dato crítico, dudoso o contradictorio. Hasta
  /// entonces no entra en la dieta.
  Future<void> confirmarDato({
    required String documentoId,
    required int pagina,
    required String texto,
  }) async {
    await _conBloqueoDoc(documentoId, () async {
      final d = await repositorio.obtener(documentoId);
      if (d == null) return;
      var cambio = false;
      final nuevos = [
        for (final h in d.hallazgos)
          if (!cambio &&
              h.pagina == pagina &&
              h.texto == texto &&
              h.pendienteRevision)
            () {
              cambio = true;
              return h.conConfirmado(true);
            }()
          else
            h,
      ];
      if (!cambio) return;
      await repositorio.guardar(d.copiar(hallazgos: nuevos));
      _avisar();
    });
  }

  /// UX-10: descarta un hallazgo pendiente de revisión (cualquier tipo),
  /// solo la primera coincidencia exacta folio+texto.
  Future<void> descartarHallazgo({
    required String documentoId,
    required int pagina,
    required String texto,
  }) async {
    await _conBloqueoDoc(documentoId, () async {
      final d = await repositorio.obtener(documentoId);
      if (d == null) return;
      var cambio = false;
      final nuevos = [
        for (final h in d.hallazgos)
          if (!cambio &&
              h.pagina == pagina &&
              h.texto == texto &&
              h.pendienteRevision)
            () {
              cambio = true;
              return h.conDescartado(true);
            }()
          else
            h,
      ];
      if (!cambio) return;
      await repositorio.guardar(d.copiar(hallazgos: nuevos));
      _avisar();
    });
  }

  /// Documentos cuyo análisis no ha terminado (la dieta no debe
  /// ignorarlos, salvo los excluidos por el usuario: ARQ-20).
  Future<List<DocumentoClinico>> documentosInacabados() async => [
        for (final d in await repositorio.listar())
          if (d.estado != EstadoAnalisis.analizado && !d.excluidoPorUsuario) d,
      ];

  /// ARQ-20: excluye (o reincluye) un documento. Excluido no cuenta
  /// en la evaluación, no bloquea la dieta y no se analiza; el
  /// original se conserva. Es la salida cuando un documento queda
  /// en error para siempre.
  Future<void> excluirDocumento(String id, {bool excluir = true}) async {
    await _conBloqueoDoc(id, () async {
      final d = await repositorio.obtener(id);
      if (d == null || d.excluidoPorUsuario == excluir) return;
      await repositorio.guardar(d.copiar(excluidoPorUsuario: excluir));
      _avisar();
    });
    if (!excluir) await reanudarPendientes();
  }

  /// Vuelve a analizar un documento desde el primer folio.
  Future<void> reanalizar(String id) async {
    // IA-43: el análisis en curso de este documento queda obsoleto.
    _invalidar(id);
    var existe = false;
    // RA-21: releer DENTRO del bloqueo; si se borró entre la lectura y
    // el guardado, no resucita.
    await _conBloqueoDoc(id, () async {
      final d = await repositorio.obtener(id);
      if (d == null) return;
      existe = true;
      await repositorio.guardar(
        DocumentoClinico(
          id: d.id,
          nombre: d.nombre,
          subido: d.subido,
          paginas: d.paginas,
          estado: EstadoAnalisis.pendiente,
          huellaArchivo: d.huellaArchivo,
          versionPipeline: versionPipelineDocumental,
          inventario: d.huellaArchivo == null
              ? null
              : inventarioPendiente(
                  huellaArchivo: d.huellaArchivo!,
                  total: d.paginas,
                ),
        ),
      );
    });
    if (!existe) return;
    _avisar();
    await _prepararIa();
  }

  /// Reintenta desde el último checkpoint guardado, manteniendo resultados
  /// parciales y hallazgos ya confirmados. Solo reanalizar() reinicia desde 0.
  Future<void> reanudarError(String id) async {
    var reanudado = false;
    // RA-21: releer dentro del bloqueo, como reanalizar/borrar.
    await _conBloqueoDoc(id, () async {
      final d = await repositorio.obtener(id);
      if (d == null || d.estado != EstadoAnalisis.error) return;
      reanudado = true;
      await repositorio.guardar(d.copiar(estado: EstadoAnalisis.pendiente));
    });
    if (!reanudado) return;
    _avisar();
    await _prepararIa();
  }

  /// Espera a que termine la cola (para pruebas y para el arranque).
  Future<void> esperar() async {
    // PERF-IA-16: sin sondeo cada 20 ms durante análisis largos.
    while (_procesando || _preparacionEnCurso != null) {
      final preparacion = _preparacionEnCurso;
      if (preparacion != null) await preparacion;
      if (_procesando) {
        await (_finProcesado ??= Completer<void>()).future;
      }
    }
  }

  /// Cola de análisis: un documento tras otro, folio a folio, guardando
  /// después de cada folio (si la app se cierra, continúa donde iba).
  Future<void> _procesar() async {
    if (_procesando) return;
    _procesando = true;
    _tokenAnalisis = TokenCancelacion();
    _pausaSesionActiva = false;
    _avisos.clear();
    var hubo = false;
    var pausado = false;
    final inicioSesion = reloj();
    try {
      while (true) {
        final pendientes = (await repositorio.listar())
            .where(
              (d) =>
                  d.estado != EstadoAnalisis.analizado &&
                  d.estado != EstadoAnalisis.error &&
                  !d.excluidoPorUsuario,
            )
            .toList()
          ..sort((a, b) => a.subido.compareTo(b.subido));
        if (pendientes.isEmpty) break;
        if (_cancelado) {
          pausado = true;
          break;
        }
        if (hubo &&
            reloj().difference(inicioSesion) >= presupuestoSesionAnalisis) {
          pausado = true;
          _anotarAviso(
            'Pausa por temperatura: el análisis continúa solo tras '
            'enfriar el dispositivo, desde el último folio guardado.',
          );
          break;
        }
        final info = await ia.info();
        if (!info.modeloEnDispositivo) {
          for (final d in pendientes) {
            if (d.estado == EstadoAnalisis.pendiente &&
                d.paginasAnalizadas == 0) {
              await repositorio.guardar(d.copiar(estado: EstadoAnalisis.sinIa));
            }
          }
          break;
        }
        final continuable = await _analizar(
          pendientes.first,
          info.modelo,
          limiteSesion: inicioSesion.add(presupuestoSesionAnalisis),
        );
        if (!continuable) {
          pausado = true;
          break;
        }
        hubo = true;
      }
    } finally {
      _procesando = false;
      _limiteSesionActual = null;
      _finProcesado?.complete();
      _finProcesado = null;
      _progreso = null;
      _avisarActividad();
      _avisar();
    }
    // RA3-IA-05: tras pausa por presupuesto/térmica o cancelación no
    // se gasta otra inferencia en la narrativa: sería calentar justo
    // cuando se pausó para enfriar, o inferir tras cancelar.
    _pausaSesionActiva = pausado || _cancelado;
    if (hubo && !_pausaSesionActiva) await _actualizarNarrativa();
  }

  Future<bool> _analizar(
    DocumentoClinico doc,
    String modelo, {
    DateTime? limiteSesion,
  }) async {
    _limiteSesionActual = limiteSesion;
    final generacion = _generacion(doc.id);
    final epoca = _epocaCuenta;
    bool obsoleto() =>
        _generacion(doc.id) != generacion || _epocaCuenta != epoca;
    try {
      final bytes = await repositorio.original(doc.id);
      if (bytes == null) {
        throw StateError('No se encuentra el archivo original.');
      }
      // IA-40: la huella se recalcula siempre; si el original cambió o se
      // corrompió, el checkpoint anterior no se mezcla con folios nuevos.
      final huella = await huellaSha256Async(bytes);
      // IA2-05: reutilizar la extracción de al adjuntar solo si la
      // huella del original descifrado coincide con la cacheada.
      final enCache = _abiertosCache[doc.id];
      final abierto = (enCache != null && enCache.huella == huella)
          ? enCache.abierto
          : await conversor.abrir(doc.nombre, bytes);
      final total = abierto.total;
      if (total > maxPaginasDocumento) {
        throw StateError(
          'El documento supera el máximo de $maxPaginasDocumento folios.',
        );
      }
      if (doc.huellaArchivo != null && doc.huellaArchivo != huella) {
        _anotarAviso(
          '«${doc.nombre}»: el archivo original no coincide con el '
          'analizado; se reinicia el análisis desde el primer folio.',
        );
        doc = DocumentoClinico(
          id: doc.id,
          nombre: doc.nombre,
          subido: doc.subido,
          paginas: total,
          estado: EstadoAnalisis.pendiente,
          huellaArchivo: huella,
          versionPipeline: versionPipelineDocumental,
          inventario: inventarioPendiente(huellaArchivo: huella, total: total),
        );
      }
      final mismaVersion = (doc.versionPipeline ?? versionPipelineDocumental) ==
          versionPipelineDocumental;
      if (!mismaVersion) {
        doc = doc.copiar(
          paginasAnalizadas: 0,
          hallazgos: const [],
          resumen: '',
          versionPipeline: versionPipelineDocumental,
          huellaArchivo: huella,
          inventario: inventarioPendiente(huellaArchivo: huella, total: total),
          paginas: total,
        );
      }
      final hallazgos = [...doc.hallazgos];
      final resumenes = [
        if (doc.resumen.isNotEmpty) ...doc.resumen.split('\n'),
      ];
      final tipos = [if (doc.tipo != TipoDocumento.otro) doc.tipo];
      var fecha = doc.fecha;
      var inventario = doc.inventario ??
          inventarioPendiente(huellaArchivo: huella, total: total);
      // IA-41: inventario que no coincide con huella/total/versión no vale
      // como checkpoint; se reconstruye y se reinicia la paginación.
      if (!inventario.coincideCon(huella: huella, total: total)) {
        final reutilizable = inventario.huellaArchivo == huella &&
            inventario.versionPipeline == versionPipelineDocumental &&
            inventario.unidades.length == total &&
            inventario.todasContabilizadas;
        inventario = reutilizable
            ? InventarioDocumento(
                huellaArchivo: huella,
                versionPipeline: versionPipelineDocumental,
                totalEsperado: total,
                unidades: inventario.unidades,
              )
            : inventarioPendiente(huellaArchivo: huella, total: total);
        if (!reutilizable && doc.paginasAnalizadas > 0) {
          doc = doc.copiar(
            paginasAnalizadas: 0,
            hallazgos: const [],
            resumen: '',
          );
          hallazgos.clear();
          resumenes.clear();
          tipos.clear();
          fecha = null;
        }
      }
      var d = doc.copiar(
        estado: EstadoAnalisis.pendiente,
        motor: modelo,
        huellaArchivo: huella,
        versionPipeline: versionPipelineDocumental,
        inventario: inventario,
        paginas: total,
      );

      Future<void> registrar(AnalisisPagina r, int desde, int hasta) async {
        if (obsoleto()) {
          throw const _AnalisisObsoleto();
        }
        final etiqueta =
            desde == hasta ? 'Folio $desde' : 'Folios $desde–$hasta';
        tipos.add(r.tipo);
        resumenes.add(
          '$etiqueta: ${r.resumen.isEmpty ? 'sin datos clínicos' : r.resumen}',
        );
        hallazgos.addAll(r.hallazgos);
        fecha ??= r.fecha;
        inventario = InventarioDocumento(
          huellaArchivo: huella,
          versionPipeline: versionPipelineDocumental,
          totalEsperado: total,
          unidades: [
            for (final u in inventario.unidades)
              if (u.indice >= desde && u.indice <= hasta)
                u.copiar(
                  estado: EstadoUnidad.leida,
                  origen: u.origen == OrigenUnidad.vacio
                      ? OrigenUnidad.textoDirecto
                      : u.origen,
                  confianza: u.confianza == 0 ? 0.8 : u.confianza,
                )
              else
                u,
          ],
        );
        d = d.copiar(
          paginasAnalizadas: hasta,
          tipo: tipoDominante(tipos),
          fecha: fecha,
          resumen: resumenes.join('\n'),
          hallazgos: List.of(hallazgos),
          inventario: inventario,
          estado: hasta == total
              ? EstadoAnalisis.analizado
              : EstadoAnalisis.pendiente,
        );
        // Se guarda tras cada bloque: si la app se cierra, sigue desde aquí.
        // IA-43: serializado con confirmar/descartar/borrar; las marcas del
        // usuario se fusionan y un documento borrado no resucita.
        await _conBloqueoDoc(doc.id, () async {
          if (obsoleto()) {
            throw const _AnalisisObsoleto();
          }
          final actual = await repositorio.obtener(doc.id);
          if (actual == null) throw const _AnalisisObsoleto();
          d = d.copiar(
            hallazgos: _fusionarMarcasUsuario(d.hallazgos, actual.hallazgos),
          );
          hallazgos
            ..clear()
            ..addAll(d.hallazgos);
          await repositorio.guardar(d);
        });
        _progreso = ProgresoAnalisis(doc.nombre, hasta, total);
        _avisarActividad();
      }

      // Folios ya convertidos a texto, pendientes de enviar juntos a la IA.
      final bloque = StringBuffer();
      var bloqueDesde = 0;
      var bloqueHasta = 0;
      var bloqueCaracteres = 0;
      var bloqueTokens = 0;
      var bloqueFilas = 0;
      // Resultados que la lectura rápida del motor ya leyó en esos folios.
      final rapidos = <Hallazgo>[];
      final bloqueFuentes = <int, String>{};
      final bloqueFuentesOcr = <int>{};

      // IA2-15: cabida estimada sin construir el prompt completo ni
      // reenvolver el texto en cada folio (antes hasta 3 construcciones
      // + estimaciones del bloque entero por folio). La instrucción y
      // los marcadores son constantes; el texto se estima una vez.
      final tokensInstruccionBloque =
          estimarTokensTextoClinico(instruccionBloque('', 999, 999, 999)) + 48;
      bool cabeBloque(
        int caracteres,
        int tokensTexto,
        int tokensYaLeidos,
        int filasConDatos,
      ) {
        return caracteres <= maxCaracteresBloque &&
            salidaCabeEnSesion(filasConDatos) &&
            tokensInstruccionBloque +
                    tokensTexto +
                    tokensYaLeidos +
                    salidaEstimadaBloque(
                      caracteres,
                      filasConDatos: filasConDatos,
                    ) <=
                presupuestoTotalTokens;
      }

      // IA2-02: lista compacta agrupada por analito («Glucosa (1,2,3)»):
      // repetir el nombre por folio inflaba el prompt y anulaba el ahorro.
      List<String> yaLeidosDe(List<Hallazgo> leidos) {
        final porNombre = <String, List<int>>{};
        for (final h in leidos) {
          final folios = porNombre.putIfAbsent(h.texto, () => []);
          if (!folios.contains(h.pagina)) folios.add(h.pagina);
        }
        return [
          for (final e in porNombre.entries) '${e.key} (${e.value.join(',')})',
        ];
      }

      int tokensYaLeidosDe(List<Hallazgo> leidos) => leidos.isEmpty
          ? 0
          : estimarTokens(yaLeidosDe(leidos).join('; ')) + 24;

      Future<void> enviarBloque() async {
        if (bloqueDesde == 0) return;
        final texto = bloque.toString();
        final desde = bloqueDesde;
        final hasta = bloqueHasta;
        final leidos = List.of(rapidos);
        final fuentes = Map<int, String>.of(bloqueFuentes);
        final fuentesOcr = Set<int>.of(bloqueFuentesOcr);
        bloque.clear();
        rapidos.clear();
        bloqueFuentes.clear();
        bloqueFuentesOcr.clear();
        bloqueDesde = 0;
        bloqueCaracteres = 0;
        bloqueTokens = 0;
        bloqueFilas = 0;
        final r = await _consultarTexto(
          texto,
          desde,
          hasta,
          total,
          yaLeidos: yaLeidosDe(leidos),
          yaLeidosResultados: leidos.length,
        );
        if (r == null) {
          throw StateError(
            'Gemma devolvió una respuesta incompleta en los folios $desde–$hasta. No se marcaron como analizados.',
          );
        }
        // IA-29/IA-28/IA-30: fundamentar contra el texto de cada folio.
        // RA3-IA-09: folios cuya fuente es OCR sin verificar.
        final fundamentado = _conHallazgos(
          _conFechaFundamentada(r, fuentes.values.join('\n')),
          fundamentarHallazgos(r.hallazgos, fuentes, paginasOcr: fuentesOcr),
        );
        await registrar(_combinar(fundamentado, leidos)!, desde, hasta);
      }

      final inicioAnalisis = d.paginasAnalizadas;
      for (var i = inicioAnalisis; i < total; i++) {
        // IA2-16: el presupuesto de sesión también corta DENTRO de un
        // documento largo (antes solo entre documentos: un PDF de 500
        // folios infería sin pausa hasta terminar o sobrecalentar).
        // Solo se corta con el bloque vacío: nada a medias se pierde.
        if (limiteSesion != null &&
            i > inicioAnalisis &&
            !reloj().isBefore(limiteSesion)) {
          // Se confirma el bloque pendiente antes de pausar: ningún
          // folio leído se pierde ni se repite.
          await enviarBloque();
          await repositorio.guardar(d.copiar(estado: EstadoAnalisis.pendiente));
          _anotarAviso(
            'Pausa por temperatura: el análisis continúa solo tras '
            'enfriar el dispositivo, desde el último folio guardado.',
          );
          _avisar();
          return false;
        }
        if (_cancelado) {
          await repositorio.guardar(d.copiar(estado: EstadoAnalisis.pendiente));
          _anotarAviso(
            '«${doc.nombre}»: análisis cancelado. Se conservan los folios ya guardados.',
          );
          _avisar();
          return false;
        }
        final n = i + 1;
        _progreso = ProgresoAnalisis(doc.nombre, n, total);
        _avisarActividad();
        final p = await abierto.pagina(i);
        if (p.esAvisoExtraccion) {
          // IA2-12: aviso del conversor, sin inferencia.
          await enviarBloque();
          await registrar(
            AnalisisPagina(
              tipo: TipoDocumento.otro,
              resumen: (p.texto ?? '').trim(),
              hallazgos: const [],
            ),
            n,
            n,
          );
          continue;
        }
        var texto = p.texto;
        final imagen = p.imagen;
        inventario = InventarioDocumento(
          huellaArchivo: huella,
          versionPipeline: versionPipelineDocumental,
          totalEsperado: total,
          unidades: [
            for (final u in inventario.unidades)
              if (u.indice == n)
                u.copiar(
                  origen: texto != null
                      ? OrigenUnidad.textoDirecto
                      : (ocr != null ? OrigenUnidad.ocr : OrigenUnidad.imagen),
                  caracteres: texto?.length ?? 0,
                  tablas: texto == null ? 0 : contarTablas(texto),
                  unidadesDetectadas:
                      texto == null ? const [] : unidadesEnTexto(texto),
                  necesitaRevision:
                      texto != null && contieneIntentoInyeccion(texto),
                )
              else
                u,
          ],
        );
        if (texto == null && imagen == null) {
          throw StateError(
            'El folio $n no contiene texto ni una imagen que se pueda analizar.',
          );
        }
        var forzarVision = false;
        var fuenteVision = texto ?? '';
        // RA3-IA-09: origen OCR del texto del folio y su confianza.
        var textoEsOcr = false;
        double? ocrConfianza;
        if (imagen != null && ocr != null) {
          String? ocrTexto;
          var ocrDudoso = false;
          try {
            final lector = ocr!;
            final rOcr = lector is LectorTextoConConfianza
                ? await lector.leerConConfianza(imagen)
                : ResultadoOcr(await lector.leer(imagen));
            ocrTexto = rOcr.texto.trim();
            ocrConfianza = rOcr.confianza;
            ocrDudoso = rOcr.requiereVision; // IA-38
          } on Object {
            ocrTexto = null; // si falla el OCR, la IA mira la imagen
          }
          if (ocrDudoso && ocrTexto != null && ocrTexto.length >= 40) {
            // Confianza baja: visión verifica los valores críticos.
            forzarVision = true;
            fuenteVision = ocrTexto;
            texto = ocrTexto;
            textoEsOcr = true;
          } else if (texto == null) {
            texto = ocrTexto;
            fuenteVision = ocrTexto ?? '';
            textoEsOcr = true;
          } else if (ocrTexto != null && ocrTexto.length >= 40) {
            // IA-33: texto digital + OCR de la imagen del mismo folio.
            texto = _combinarLineas(texto, ocrTexto);
            fuenteVision = texto;
          } else if (texto.length >= 200 &&
              (ocrTexto == null || !ocrAportaContenidoNuevo(texto, ocrTexto))) {
            // IA2-01: texto digital sustancial y el OCR de la imagen
            // (logo/membrete) no aporta contenido nuevo: no se fuerza
            // una inferencia de visión por folio.
            fuenteVision = texto;
          } else {
            // La imagen no quedó cubierta por OCR: visión obligatoria,
            // fundamentando contra texto digital + OCR parcial.
            forzarVision = true;
            fuenteVision = '$texto\n${ocrTexto ?? ''}';
          }
        } else if (texto != null && imagen != null) {
          forzarVision = true;
          fuenteVision = texto;
        }
        // OCR vacío o muy corto no demuestra que la página esté en blanco:
        // puede ser una tabla, gráfico o escaneo tenue. En ese caso se usa
        // Gemma con imagen para evitar dar por analizado contenido omitido.
        if (!forzarVision &&
            texto != null &&
            (texto.length >= 40 || imagen == null)) {
          // Lectura rápida del motor: si el folio solo trae analítica bien
          // alineada (o nada útil para la dieta), no hace falta la IA.
          // IA-45: folios grandes fuera del isolate de UI.
          final textoRapida = texto;
          var rapida = textoRapida.length > 4000
              ? await _lecturaRapidaAislada(textoRapida, n)
              : lecturaRapida(textoRapida, n);
          // RA3-IA-09: la lectura rápida sobre OCR no verificado no
          // produce certeza literal: sin confianza alta del OCR, cada
          // resultado queda pendiente de confirmación.
          final ocrSinVerificar =
              textoEsOcr && (ocrConfianza == null || ocrConfianza < 0.90);
          if (ocrSinVerificar && rapida.resultados.isNotEmpty) {
            rapida = LecturaRapida(
              [
                for (final h in rapida.resultados)
                  h.copiar(
                    pendienteRevision: true,
                    certeza: CertezaHallazgo.incertidumbre,
                    motivoRevision: 'Leído por OCR sin confianza suficiente '
                        '(RA3-IA-09): confírmalo antes de usarlo en la dieta.',
                  ),
              ],
              necesitaIa: rapida.necesitaIa,
            );
          }
          // Un folio OCR muy extenso no se descarta por no coincidir con el
          // formato de analítica rápida: puede contener narrativa o tablas;
          // Gemma debe revisar todos sus fragmentos.
          final tokensTexto = estimarTokensTextoClinico(texto) + 12;
          // Filas que la IA aún debe transcribir (las ya leídas por el
          // motor no cuentan: IA2-02).
          final filasNetas = (texto
                      .split('\n')
                      .where((l) => l.contains(RegExp(r'\d')))
                      .length -
                  rapida.resultados.length)
              .clamp(0, 100000);
          if (!rapida.necesitaIa &&
              texto.length <= maxCaracteresFragmento &&
              cabeBloque(
                bloqueCaracteres + texto.length,
                bloqueTokens + tokensTexto,
                tokensYaLeidosDe([...rapidos, ...rapida.resultados]),
                bloqueFilas + filasNetas,
              )) {
            if (bloqueDesde != 0) {
              rapidos.addAll(rapida.resultados);
              bloqueFuentes[n] = texto;
              if (textoEsOcr) bloqueFuentesOcr.add(n);
              bloqueHasta = n;
            } else {
              await registrar(
                AnalisisPagina(
                  tipo: rapida.resultados.isEmpty
                      ? TipoDocumento.otro
                      : TipoDocumento.analitica,
                  resumen: rapida.resultados.isEmpty
                      ? 'sin datos clínicos para la dieta'
                      : '${rapida.resultados.length} resultados de analítica leídos',
                  hallazgos: rapida.resultados,
                ),
                n,
                n,
              );
            }
            continue;
          }
          if (bloqueDesde != 0 &&
              (!cabeBloque(
                    bloqueCaracteres + texto.length + 24,
                    bloqueTokens + tokensTexto,
                    tokensYaLeidosDe([...rapidos, ...rapida.resultados]),
                    bloqueFilas + filasNetas,
                  ) ||
                  n - bloqueDesde >= maxFoliosBloque)) {
            await enviarBloque();
          }
          if (!cabeBloque(
            texto.length + 24,
            tokensTexto,
            tokensYaLeidosDe(rapida.resultados),
            filasNetas,
          )) {
            // Una sola página OCR puede superar el contexto útil. No truncar
            // la cola: analizar todos los fragmentos y confirmar la página
            // únicamente cuando se hayan interpretado todos.
            await enviarBloque();
            // Fragmento adaptativo: si el folio es una tabla densa, se
            // parte por filas para que la salida JSON no trunque.
            // RA3-IA-03: el suelo de 600 caracteres metía >22 filas
            // cortas por fragmento y la salida truncaba por diseño.
            final maximoFragmento = filasNetas > 20
                ? (texto.length * 20 ~/ filasNetas).clamp(200, 4200)
                : maxCaracteresFragmento;
            final partes = _fragmentosTexto(texto, maximo: maximoFragmento);
            final respuestas = <AnalisisPagina>[];
            for (var k = 0; k < partes.length; k++) {
              _tokenAnalisis.comprobar();
              final parte = partes[k];
              final resultado = await _consultarTexto(
                '=== FOLIO $n · FRAGMENTO ${k + 1}/${partes.length} ===\n$parte',
                n,
                n,
                total,
                yaLeidos: yaLeidosDe(rapida.resultados),
                yaLeidosResultados: rapida.resultados.length,
              );
              if (resultado == null) {
                throw StateError(
                  'Gemma devolvió una respuesta incompleta en el folio $n, fragmento ${k + 1}/${partes.length}.',
                );
              }
              respuestas.add(
                _conHallazgos(
                  _conFechaFundamentada(resultado, texto),
                  fundamentarHallazgos(
                    resultado.hallazgos,
                    {n: texto},
                    paginasOcr: textoEsOcr ? {n} : const {},
                  ),
                ),
              );
            }
            await registrar(
              _combinar(_unirFragmentos(respuestas), rapida.resultados)!,
              n,
              n,
            );
            continue;
          }
          rapidos.addAll(rapida.resultados);
          bloqueFuentes[n] = texto;
          if (textoEsOcr) bloqueFuentesOcr.add(n);
          if (bloqueDesde == 0) bloqueDesde = n;
          bloqueHasta = n;
          bloqueCaracteres += texto.length + 24;
          bloqueTokens += tokensTexto;
          bloqueFilas += filasNetas;
          bloque
            ..writeln('=== FOLIO $n ===')
            ..writeln(texto);
          continue;
        }
        // Poco texto reconocible (foto, gráfico): la IA mira la imagen.
        await enviarBloque();
        final r = await _consultarImagen(
          imagen!,
          n,
          total,
          fuenteOcr: fuenteVision.isNotEmpty ? fuenteVision : texto,
          fuenteEsOcr: textoEsOcr,
        );
        if (r == null) {
          throw StateError(
            'Gemma no pudo interpretar el folio $n. No se marcará como analizado.',
          );
        }
        await registrar(r, n, n);
      }
      await enviarBloque();
      final revisados = revisarHallazgos(hallazgos, documento: doc.nombre);
      inventario = InventarioDocumento(
        huellaArchivo: huella,
        versionPipeline: versionPipelineDocumental,
        totalEsperado: total,
        unidades: [
          for (final u in inventario.unidades)
            u.estado == EstadoUnidad.pendiente
                ? u.copiar(
                    estado: EstadoUnidad.error,
                    error: 'Unidad no leída',
                    necesitaRevision: true,
                  )
                : u.copiar(
                    necesitaRevision: revisados.any(
                      (h) => h.pagina == u.indice && h.pendienteRevision,
                    ),
                    estado: revisados.any(
                      (h) => h.pagina == u.indice && h.pendienteRevision,
                    )
                        ? EstadoUnidad.revisionPendiente
                        : EstadoUnidad.leida,
                  ),
        ],
      );
      if (!inventario.coincideCon(huella: huella, total: total)) {
        throw StateError(
          'El inventario no coincide con el documento analizado.',
        );
      }
      await _conBloqueoDoc(doc.id, () async {
        if (obsoleto()) {
          throw const _AnalisisObsoleto();
        }
        final actual = await repositorio.obtener(doc.id);
        if (actual == null) throw const _AnalisisObsoleto();
        await repositorio.guardar(
          d.copiar(
            estado: EstadoAnalisis.analizado,
            paginasAnalizadas: total,
            hallazgos: _fusionarMarcasUsuario(revisados, actual.hallazgos),
            inventario: inventario,
          ),
        );
      });
      return true;
    } on _PausaSesion {
      // RA3-IA-04: pausa dentro del folio; checkpoint intacto.
      if (_epocaCuenta != epoca) return false;
      final actual = await repositorio.obtener(doc.id);
      if (actual != null) {
        await repositorio.guardar(
          actual.copiar(estado: EstadoAnalisis.pendiente),
        );
      }
      _anotarAviso(
        'Pausa por temperatura: el análisis continúa solo tras '
        'enfriar el dispositivo, desde el último folio guardado.',
      );
      _avisar();
      return false;
    } on _AnalisisObsoleto {
      // IA-43: borrado/reanalizado durante el análisis; no guardar nada y
      // dejar que la cola siga con el estado actual del repositorio.
      return true;
    } on InferenciaCancelada {
      if (_epocaCuenta != epoca) return false; // IA-44: otra cuenta
      final actual = await repositorio.obtener(doc.id);
      if (actual != null) {
        await repositorio.guardar(
          actual.copiar(estado: EstadoAnalisis.pendiente),
        );
      }
      _anotarAviso(
        '«${doc.nombre}»: análisis cancelado. Se conservan los folios ya guardados.',
      );
      _avisar();
      return false;
    } on AnalisisPausadoPorTemperatura {
      if (_epocaCuenta != epoca) return false; // IA-44: otra cuenta
      final actual = await repositorio.obtener(doc.id);
      if (actual != null) {
        await repositorio.guardar(
          actual.copiar(estado: EstadoAnalisis.pendiente),
        );
      }
      _anotarAviso(
        '«${doc.nombre}»: Gemma se pausó por temperatura. El análisis se reanudará desde el último folio guardado cuando el dispositivo se enfríe.',
      );
      _avisar();
      return false;
    } on AnalisisPausadoPorRecursos catch (e) {
      if (_epocaCuenta != epoca) return false; // IA-44: otra cuenta
      final actual = await repositorio.obtener(doc.id);
      if (actual != null) {
        await repositorio.guardar(
          actual.copiar(estado: EstadoAnalisis.pendiente),
        );
      }
      _anotarAviso(
        '«${doc.nombre}»: ${e.motivo} El análisis se reanudará desde el último folio guardado.',
      );
      _avisar();
      return false;
    } on Object catch (e) {
      if (_epocaCuenta != epoca) return false; // IA-44: otra cuenta
      final actual = await repositorio.obtener(doc.id);
      if (actual != null) {
        await repositorio.guardar(actual.copiar(estado: EstadoAnalisis.error));
      }
      _anotarAviso(
        '«${doc.nombre}»: el análisis se detuvo (${mensajeIaParaUsuario(e)}). Pulsa ANALIZAR DOCUMENTOS PENDIENTES para continuar desde el último folio guardado.',
      );
      _avisar();
      // RA-20: error de ESTE documento no bloquea la cola; queda en
      // estado error (excluido de pendientes) y se sigue con el resto.
      // Solo pausa global (térmica/recursos/cancelación) detiene.
      return true;
    }
  }

  /// Une lo leído por el motor con lo que aporta la IA (sin duplicar el
  /// mismo analito del mismo folio: manda la lectura del motor).
  static AnalisisPagina? _combinar(AnalisisPagina? ia, List<Hallazgo> leidos) {
    if (leidos.isEmpty) return ia;
    final claves = {for (final h in leidos) '${h.analito}@${h.pagina}'};
    final deIa = (ia?.hallazgos ?? const <Hallazgo>[])
        .where(
          (h) => !(h.tipo == TipoHallazgo.resultado &&
              claves.contains('${h.analito}@${h.pagina}')),
        )
        .toList();
    return AnalisisPagina(
      tipo: ia?.tipo ?? TipoDocumento.analitica,
      fecha: ia?.fecha,
      resumen: ia?.resumen ?? '${leidos.length} resultados de analítica leídos',
      hallazgos: [...leidos, ...deIa],
    );
  }

  static AnalisisPagina _conHallazgos(
    AnalisisPagina r,
    List<Hallazgo> hallazgos,
  ) =>
      AnalisisPagina(
        tipo: r.tipo,
        fecha: r.fecha,
        resumen: r.resumen,
        hallazgos: hallazgos,
      );

  /// IA-43: conserva confirmado/descartado que el usuario marcó mientras
  /// el análisis guardaba checkpoints.
  static List<Hallazgo> _fusionarMarcasUsuario(
    List<Hallazgo> nuevos,
    List<Hallazgo> guardados,
  ) {
    String clave(Hallazgo h) => '${h.tipo.name}|${h.texto}|${h.pagina}';
    final marcas = {
      for (final h in guardados)
        if (h.confirmado || h.descartado) clave(h): h,
    };
    if (marcas.isEmpty) return nuevos;
    return [
      for (final h in nuevos)
        if (marcas[clave(h)] case final marca?)
          h.copiar(
            confirmado: marca.confirmado,
            descartado: marca.descartado,
            pendienteRevision: marca.confirmado || marca.descartado
                ? false
                : h.pendienteRevision,
          )
        else
          h,
    ];
  }

  /// Une texto digital y OCR sin duplicar líneas (IA-33).
  static String _combinarLineas(String digital, String ocr) {
    // IA2-14: deduplicar por forma normalizada (espacios, acentos y
    // puntuación): el OCR repite líneas digitales con otra grafía y
    // antes inflaban el bloque enviado a la IA.
    final vistas = {for (final l in digital.split('\n')) normalizarTexto(l)};
    final extra = <String>[];
    for (final l in ocr.split('\n')) {
      final clave = normalizarTexto(l);
      if (clave.isNotEmpty && vistas.add(clave)) extra.add(l);
    }
    return extra.isEmpty ? digital : '$digital\n${extra.join('\n')}';
  }

  static const _soloJson =
      'IMPORTANTE: responde SOLO con el objeto JSON, sin texto antes ni después.\n';

  /// RA3-IA-01: cobertura mínima de la respuesta frente a la fuente.
  /// Una respuesta vacía («sin datos») sobre un folio con filas de
  /// resultados o diagnósticos no marca el folio como analizado:
  /// se parte/reintenta y, si persiste, el folio queda en error.
  static bool _coberturaInsuficiente(
    String fuente,
    AnalisisPagina r, {
    int yaLeidosResultados = 0,
  }) {
    final unidad = RegExp(
      r'\d\s*(mg/dl|g/dl|mmol/l|ng/ml|µg/l|μg/l|mcg|pg/ml|meq/l|ui/l|'
      r'mui/l|ml/min|mg/l|g/l|%|x10|/µl|/μl)',
      caseSensitive: false,
    );
    var filasResultado = 0;
    var lineasClinicas = 0;
    for (final linea in fuente.split('\n')) {
      if (unidad.hasMatch(linea)) filasResultado++;
      final l = linea.toLowerCase();
      if (l.contains('diagnóst') ||
          l.contains('diagnost') ||
          l.contains('juicio clínico') ||
          l.contains('medicación') ||
          l.contains('medicacion') ||
          l.contains('tratamiento:') ||
          l.contains('alergia')) {
        lineasClinicas++;
      }
    }
    final obtenidos =
        r.hallazgos.where((h) => h.tipo == TipoHallazgo.resultado).length +
            yaLeidosResultados;
    if (filasResultado >= 3 && obtenidos == 0) return true;
    if (filasResultado >= 6 && obtenidos * 3 < filasResultado) return true;
    if (lineasClinicas > 0 && r.hallazgos.isEmpty && yaLeidosResultados == 0) {
      return true;
    }
    return false;
  }

  /// RA3-IA-08: la fecha del documento debe aparecer en la fuente;
  /// una fecha inventada no ordena la clínica.
  static AnalisisPagina _conFechaFundamentada(
    AnalisisPagina r,
    String fuente,
  ) {
    final f = r.fecha;
    if (f == null) return r;
    final dd = f.day.toString().padLeft(2, '0');
    final mm = f.month.toString().padLeft(2, '0');
    final variantes = [
      '${f.year}-$mm-$dd',
      '$dd/$mm/${f.year}',
      '$dd-$mm-${f.year}',
      '$dd.$mm.${f.year}',
      '${f.day}/$mm/${f.year}',
      '$dd/${f.month}/${f.year}',
    ];
    if (variantes.any(fuente.contains)) return r;
    return AnalisisPagina(
      tipo: r.tipo,
      resumen: r.resumen,
      hallazgos: r.hallazgos,
      descartados: r.descartados,
      truncado: r.truncado,
      fechaDescartada: true,
    );
  }

  /// Consulta de texto con un reintento si la respuesta no es JSON válido.
  /// IA-17: sin reinicio de sesión externo; cada redactar abre la suya.
  /// IA-21: el token se comprueba antes de cada reintento y tras esperar.
  Future<AnalisisPagina?> _consultar(
    String Function() instruccion,
    int desde,
    int hasta,
  ) async {
    final token = _tokenAnalisis;
    for (var intento = 0; intento < 2; intento++) {
      token.comprobar();
      final previo = intento == 0 ? '' : _soloJson;
      try {
        final respuesta = await ZonaInferencia.fondo(
          () =>
              ia.redactar(previo + instruccion(), casoUso: CasoUsoIa.documento),
        );
        token.comprobar();
        final r = interpretarPagina(
          respuesta,
          desde,
          desde: desde,
          hasta: hasta,
          subida: reloj(),
        );
        // IA-27/IA2-04 + RA3-IA-02: el truncado lo resuelve el llamador
        // (texto: partir; imagen: reintentar una vez y, si persiste,
        // no aceptar lo parcial). Aquí no hay reintento del mismo
        // bloque: truncaría igual gastando otra inferencia completa.
        if (r != null) return r;
      } on InferenciaCancelada {
        rethrow;
      } on Object {
        token.comprobar();
        rethrow;
      }
    }
    return null;
  }

  /// Envía un bloque; si desborda la ventana, parte por la mitad y fusiona.
  /// La recuperación ContextLimit de Fase 2 se conserva: cada mitad es una
  /// inferencia nueva con sesión propia (IA-17).
  Future<AnalisisPagina?> _consultarTexto(
    String texto,
    int desde,
    int hasta,
    int total, {
    int profundidad = 0,
    List<String> yaLeidos = const [],
    int yaLeidosResultados = 0,
    bool reintentadoCobertura = false,
  }) async {
    final token = _tokenAnalisis;
    token.comprobar();
    // RA3-IA-04: el presupuesto corta también dentro del folio
    // fragmentado y en cada mitad de la partición.
    _comprobarLimiteSesion();

    Future<AnalisisPagina?> partir() async {
      final (izq, der) = partirPorMitad(texto);
      if (der.trim().isEmpty) throw const LimiteContextoIa();
      token.comprobar();
      final a = await _consultarTexto(
        izq,
        desde,
        hasta,
        total,
        profundidad: profundidad + 1,
        yaLeidos: yaLeidos,
        yaLeidosResultados: yaLeidosResultados ~/ 2,
      );
      token.comprobar();
      final b = await _consultarTexto(
        der,
        desde,
        hasta,
        total,
        profundidad: profundidad + 1,
        yaLeidos: yaLeidos,
        yaLeidosResultados: yaLeidosResultados - yaLeidosResultados ~/ 2,
      );
      token.comprobar();
      if (a == null || b == null) return null;
      return _unirFragmentos([a, b]);
    }

    try {
      final r = await _consultar(
        () => instruccionBloque(
          envolverContenidoNoConfiable(texto),
          desde,
          hasta,
          total,
          yaLeidos: yaLeidos,
        ),
        desde,
        hasta,
      );
      // IA2-04 + RA3-IA-01/02: salida truncada (con o sin cuarentena)
      // o cobertura insuficiente frente a la fuente: partir el bloque
      // (cada mitad genera menos JSON) en vez de aceptar lo parcial o
      // lo vacío en silencio. Si ya no se puede partir, null: el folio
      // queda en error y NO se marca analizado.
      if (r != null &&
          (r.truncado ||
              _coberturaInsuficiente(
                texto,
                r,
                yaLeidosResultados: yaLeidosResultados,
              ))) {
        if (texto.length > minCaracteresRecuperacion * 2 && profundidad < 8) {
          return await partir();
        }
        // Folio pequeño que no se puede partir: un reintento (la
        // respuesta vacía puede ser transitoria) y después error.
        if (!reintentadoCobertura) {
          return await _consultarTexto(
            texto,
            desde,
            hasta,
            total,
            profundidad: profundidad,
            yaLeidos: yaLeidos,
            yaLeidosResultados: yaLeidosResultados,
            reintentadoCobertura: true,
          );
        }
        return null;
      }
      return r;
    } on _PausaSesion {
      rethrow;
    } on Object catch (e) {
      token.comprobar();
      // RA3-IA-07: recursos agotados no se resuelve partiendo.
      if (esRecursosAgotados(e)) {
        throw AnalisisPausadoPorRecursos(
          const RecursosAgotadosIa().toString(),
        );
      }
      if (!esLimiteContexto(e)) rethrow;
      if (texto.length <= minCaracteresRecuperacion || profundidad >= 8) {
        throw const LimiteContextoIa();
      }
      return await partir();
    }
  }

  Future<AnalisisPagina?> _consultarImagen(
    Uint8List imagen,
    int pagina,
    int total, {
    String? fuenteOcr,
    bool fuenteEsOcr = false,
  }) async {
    final token = _tokenAnalisis;
    for (var intento = 0; intento < 2; intento++) {
      token.comprobar();
      // RA3-IA-04: la visión también respeta el presupuesto de sesión.
      _comprobarLimiteSesion();
      final previo = intento == 0 ? '' : _soloJson;
      try {
        final respuesta = await ZonaInferencia.fondo(
          () => ia.leerImagen(
            imagen,
            previo + instruccionParaPagina(pagina, total),
            casoUso: CasoUsoIa.documento,
          ),
        );
        token.comprobar();
        final r = interpretarPagina(respuesta, pagina, subida: reloj());
        if (r != null) {
          final fuente = fuenteOcr?.trim() ?? '';
          // RA3-IA-02: imagen truncada no se acepta como leída. Un
          // reintento pidiendo solo JSON; si persiste el truncado o la
          // cobertura frente a la fuente es insuficiente (RA3-IA-01),
          // null: el folio queda en error, no analizado a medias.
          if (r.truncado ||
              (fuente.length >= 10 && _coberturaInsuficiente(fuente, r))) {
            if (intento == 0) continue;
            return null;
          }
          // IA-29: fundamentar contra OCR/texto digital si lo hay; si no,
          // todo queda pendiente de confirmación del usuario.
          // RA3-IA-09: si la fuente es OCR sin verificar, fundamentar
          // contra él es circular: queda pendiente.
          return _conHallazgos(
            _conFechaFundamentada(r, fuente),
            fuente.length >= 10
                ? fundamentarHallazgos(
                    r.hallazgos,
                    {pagina: fuente},
                    paginasOcr: fuenteEsOcr ? {pagina} : const {},
                  )
                : hallazgosSinFuenteVerificable(r.hallazgos),
          );
        }
      } on InferenciaCancelada {
        rethrow;
      } on _PausaSesion {
        rethrow;
      } on Object catch (e) {
        token.comprobar();
        if (esRecursosAgotados(e)) {
          throw AnalisisPausadoPorRecursos(
            const RecursosAgotadosIa().toString(),
          );
        }
        if (esLimiteContexto(e)) throw const LimiteContextoIa();
        rethrow;
      }
    }
    return null;
  }

  Future<void> borrar(String id) async {
    // IA-43: ningún checkpoint en curso puede resucitar la ficha.
    _invalidar(id);
    _abiertosCache.remove(id);
    await _conBloqueoDoc(id, () => repositorio.borrar(id));
    _avisar();
    unawaited(_actualizarNarrativa());
  }

  Future<void> dispose() async {
    _timerActividad?.cancel();
    _timerActividad = null;
    if (!_cambios.isClosed) await _cambios.close();
    if (!_actividad.isClosed) await _actividad.close();
  }

  /// Resumen redactado por la IA a partir de los datos ya validados por el
  /// motor (nunca de datos sin validar).
  /// IA-50: narrativa desactualizada (datos/modelo/prompt distintos)
  /// no se presenta como actual.
  Future<(String, DateTime)?> narrativa() async {
    final n = await repositorio.narrativa();
    if (n == null) return null;
    final huella = await repositorio.huellaNarrativa();
    if (huella == null) return null; // legado sin huella: desactualizada
    final p = await perfil();
    String modelo;
    try {
      modelo = (await ia.info()).modelo;
    } on Object {
      modelo = 'sin-modelo';
    }
    return huella == huellaNarrativaDe(p, modelo) ? n : null;
  }

  static const versionPromptNarrativa = 'ia50-2026.12.1';

  static String huellaNarrativaDe(PerfilClinico p, String modelo) {
    final partes = [
      versionPromptNarrativa,
      modelo,
      for (final r in p.resultados)
        '${r.analito.clave}:${r.valor}:${r.nivel.name}:${r.fecha?.toIso8601String()}',
      ...p.diagnosticos,
      ...p.medicaciones,
      for (final a in p.alergenos) a.name,
      for (final e in p.ajustes.entries) '${e.key.name}:${e.value.join(',')}',
      for (final d in p.documentos)
        '${d.id}:${d.paginasAnalizadas}:${d.estado.name}:${d.huellaArchivo}',
    ].join('|');
    return const DartSha256()
        .hashSync(utf8.encode(partes))
        .bytes
        .map((x) => x.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<void> _actualizarNarrativa() async {
    // RA3-IA-05: ni tras pausa/cancelación ni durante un análisis.
    if (_pausaSesionActiva || _cancelado || _procesando) return;
    final token = _tokenAnalisis;
    try {
      final p = await perfil();
      final info = await ia.info();
      if (p.vacio || !info.modeloEnDispositivo) return;
      // IA2-07: si la huella (datos+modelo+prompt) no cambió, la
      // narrativa guardada sigue vigente: no gastar otra inferencia
      // completa tras cada lote, reanudación o borrado sin cambios.
      final huella = huellaNarrativaDe(p, info.modelo);
      if (huella == await repositorio.huellaNarrativa()) return;
      final instruccion = instruccionNarrativa(p);
      final acotada = ajustarPromptAlPresupuesto(
        instruccion,
        salida: CasoUsoIa.redaccion.tokensSalida,
      );
      final texto = (await ZonaInferencia.fondo(
        () => ia.redactar(acotada, casoUso: CasoUsoIa.redaccion),
      ))
          .trim();
      if (token.cancelado || _pausaSesionActiva) return;
      // IA-25/IA2-17: grounding contra el prompt realmente enviado.
      if (texto.isNotEmpty && narrativaValida(texto, fuente: acotada)) {
        await repositorio.guardarNarrativa(texto, reloj(), huella: huella);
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
    ..writeln(
      'Redacta en español, en 4–6 frases, un resumen claro, cercano y '
      'motivador de estos datos clínicos YA VALIDADOS. No diagnostiques, no '
      'añadas datos, no des dosis de medicamentos y termina recordando que '
      'lo revise su médico. Puedes usar 2 o 3 emojis.',
    )
    ..writeln('Resultados:');
  // Compactar: el motor ya valoró cada analito; no hace falta volcar
  // cientos de filas crudas a una ventana de 4 096 tokens.
  for (final r in p.resultados.take(40)) {
    b.writeln('- ${r.analito.nombre}: ${r.mensaje} (${r.nivel.etiqueta})');
  }
  if (p.resultados.length > 40) {
    b.writeln(
      '… y ${p.resultados.length - 40} resultados más ya validados por el motor.',
    );
  }
  // IA-26: hallazgos delimitados como dato no confiable.
  if (p.diagnosticos.isNotEmpty) {
    b.writeln(envolverHallazgosNoConfiables('Diagnósticos', p.diagnosticos));
  }
  if (p.medicaciones.isNotEmpty) {
    b.writeln(envolverHallazgosNoConfiables('Medicación', p.medicaciones));
  }
  if (p.alergenos.isNotEmpty) {
    b.writeln(
      'Alergias/intolerancias: ${p.alergenos.map((a) => a.etiqueta).join(', ')}',
    );
  }
  if (p.ajustes.isNotEmpty) {
    b.writeln(
      'Ajustes de la dieta: ${p.ajustes.keys.map((a) => a.etiqueta).join(', ')}',
    );
  }
  return b.toString();
}

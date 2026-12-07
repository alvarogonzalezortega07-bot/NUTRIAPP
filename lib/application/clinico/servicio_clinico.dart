import 'dart:async';
import 'dart:typed_data';

import '../../ai/motor_analisis.dart';
import '../../domain/clinico/analitos.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import 'extraccion.dart';
import 'lectura_rapida.dart';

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

/// Lee el texto de una imagen en el propio dispositivo (reconocimiento
/// óptico de caracteres, sin internet). Es cientos de veces más rápido que
/// pedir a la IA que «mire» la imagen.
abstract interface class LectorTexto {
  Future<String> leer(Uint8List imagen);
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
  });

  /// Lectura rápida del texto de cada folio (null: la IA lee la imagen).
  final LectorTexto? ocr;

  /// Texto máximo por consulta a la IA (~2.000 tokens) y folios por bloque.
  static const maxCaracteresBloque = 6000;
  static const maxFoliosBloque = 6;

  final RepositorioClinico repositorio;
  final ConversorDocumentos conversor;
  final MotorAnalisis ia;
  final SelectorDocumentos? selector;
  final DateTime Function() reloj;

  final _cambios = StreamController<void>.broadcast();

  /// Avisa cuando cambian los documentos, el progreso o el estado de la IA.
  Stream<void> get cambios => _cambios.stream;

  ProgresoAnalisis? _progreso;
  int? _preparacionIa;
  bool _procesando = false;
  bool _iniciado = false;
  Future<void>? _preparacionEnCurso;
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

  /// Recuperación ligera de registros incompletos. No inicializa Gemma,
  /// descarga el modelo ni procesa documentos durante el arranque general.
  bool _precalentado = false;

  Future<void> iniciar() async {
    if (_iniciado) return;
    // Los análisis interrumpidos quedan disponibles para reanudarse cuando
    // el usuario lo solicite desde INFORMES CLÍNICOS.
    for (final d in await repositorio.listar()) {
      if (d.estado == EstadoAnalisis.error) {
        await repositorio.guardar(d.copiar(estado: EstadoAnalisis.pendiente));
      }
    }
    _iniciado = true;
  }

  /// Prepara el modelo solo tras una acción explícita (adjuntar, reanalizar o
  /// pulsar «Reanudar análisis»). Las llamadas simultáneas comparten la misma
  /// preparación y no inician descargas ni inferencias duplicadas.
  Future<void> reanudarPendientes() async {
    if (_procesando) return;
    await iniciar();
    final pendientes = await repositorio.listar();
    if (!pendientes.any(
        (d) => d.estado != EstadoAnalisis.analizado && d.estado != EstadoAnalisis.error)) {
      return;
    }
    await _prepararIa();
  }

  Future<void> _prepararIa() => _preparacionEnCurso ??= _prepararIaUnaVez().whenComplete(() {
        _preparacionEnCurso = null;
      });

  Future<void> _prepararIaUnaVez() async {
    await iniciar();
    final info = await ia.info();
    if (info.estado == EstadoIa.noDisponible) return;
    if (!info.modeloEnDispositivo) {
      try {
        await for (final p in ia.instalar()) {
          _preparacionIa = p;
          _avisar();
        }
      } on Object {
        _preparacionIa = null;
        _avisos.add(
            'No se pudo preparar Gemma. Corrige el problema indicado y pulsa «ANALIZAR DOCUMENTOS PENDIENTES» para reintentar.');
        _avisar();
        // Sin temporizador permanente: el usuario puede reintentar cuando
        // vuelva a tener conexión o espacio; la descarga conserva su avance.
        return;
      }
      _preparacionIa = null;
      _avisar();
    }
    // La comprobación ocurre tras la acción del usuario, no al abrir NUTRIAPP.
    if (!_precalentado) {
      try {
        await ia.precalentar();
        _precalentado = true;
      } on AnalisisPausadoPorTemperatura {
        _avisos.add('El dispositivo está caliente. Gemma se pausó y reanudará al volver a INFORMES cuando se enfríe.');
        _avisar();
        return;
      } on Object catch (e) {
        _avisos.add('Gemma no pudo prepararse: $e. Puedes reintentarlo.');
        _avisar();
        return;
      }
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
    if (errores.length < archivos.length) unawaited(_prepararIa());
    return errores;
  }

  /// Revisión por el usuario: marca (o restaura) como mal leído el valor de
  /// un analito en un folio concreto. El dato original se conserva en el
  /// documento; solo deja de contar en la evaluación y en la dieta.
  Future<void> descartarDato(
      {required String documentoId, required int pagina, required String analitoClave, bool descartar = true}) async {
    final d = (await repositorio.listar()).where((x) => x.id == documentoId).firstOrNull;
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
    await _prepararIa();
  }

  /// Espera a que termine la cola (para pruebas y para el arranque).
  Future<void> esperar() async {
    while (_procesando || _preparacionEnCurso != null) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  /// Cola de análisis: un documento tras otro, folio a folio, guardando
  /// después de cada folio (si la app se cierra, continúa donde iba).
  Future<void> _procesar() async {
    if (_procesando) return;
    _procesando = true;
    _avisos.clear();
    var hubo = false;
    try {
      while (true) {
        final pendientes = (await repositorio.listar())
            .where((d) => d.estado != EstadoAnalisis.analizado && d.estado != EstadoAnalisis.error)
            .toList()
          ..sort((a, b) => a.subido.compareTo(b.subido));
        if (pendientes.isEmpty) break;
        final info = await ia.info();
        if (!info.modeloEnDispositivo) {
          for (final d in pendientes) {
            if (d.estado == EstadoAnalisis.pendiente && d.paginasAnalizadas == 0) {
              await repositorio.guardar(d.copiar(estado: EstadoAnalisis.sinIa));
            }
          }
          break;
        }
        final continuable = await _analizar(pendientes.first, info.modelo);
        if (!continuable) break;
        hubo = true;
      }
    } finally {
      _procesando = false;
      _progreso = null;
      _avisar();
    }
    if (hubo) await _actualizarNarrativa();
  }

  Future<bool> _analizar(DocumentoClinico doc, String modelo) async {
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

      Future<void> registrar(AnalisisPagina? r, int desde, int hasta) async {
        final etiqueta = desde == hasta ? 'Folio $desde' : 'Folios $desde–$hasta';
        if (r != null) {
          tipos.add(r.tipo);
          resumenes.add('$etiqueta: ${r.resumen.isEmpty ? 'sin datos clínicos' : r.resumen}');
          hallazgos.addAll(r.hallazgos);
          fecha ??= r.fecha;
        } else {
          resumenes.add('$etiqueta: no se pudo leer con claridad.');
        }
        d = d.copiar(
            paginasAnalizadas: hasta,
            tipo: tipoDominante(tipos),
            fecha: fecha,
            resumen: resumenes.join('\n'),
            hallazgos: List.of(hallazgos),
            estado: hasta == total ? EstadoAnalisis.analizado : EstadoAnalisis.pendiente);
        // Se guarda tras cada bloque: si la app se cierra, sigue desde aquí.
        await repositorio.guardar(d);
      }

      // Folios ya convertidos a texto, pendientes de enviar juntos a la IA.
      final bloque = StringBuffer();
      var bloqueDesde = 0;
      var bloqueHasta = 0;
      // Resultados que la lectura rápida del motor ya leyó en esos folios.
      final rapidos = <Hallazgo>[];
      Future<void> enviarBloque() async {
        if (bloqueDesde == 0) return;
        final texto = bloque.toString();
        final desde = bloqueDesde;
        final hasta = bloqueHasta;
        final leidos = List.of(rapidos);
        bloque.clear();
        rapidos.clear();
        bloqueDesde = 0;
        final r = await _consultar(() => instruccionBloque(texto, desde, hasta, total), desde);
        await registrar(_combinar(r, leidos), desde, hasta);
      }

      for (var i = d.paginasAnalizadas; i < total; i++) {
        final n = i + 1;
        _progreso = ProgresoAnalisis(doc.nombre, n, total);
        _avisar();
        final p = await abierto.pagina(i);
        var texto = p.texto;
        final imagen = p.imagen;
        if (texto == null && imagen != null && ocr != null) {
          try {
            texto = (await ocr!.leer(imagen)).trim();
          } on Object {
            texto = null; // si falla la lectura rápida, la IA mira la imagen
          }
        }
        if (texto != null && texto.length < 5 && imagen != null) {
          // Folio en blanco: no hace falta consultar a la IA.
          if (bloqueDesde == 0) {
            await registrar(
                const AnalisisPagina(
                    tipo: TipoDocumento.otro, resumen: 'folio en blanco', hallazgos: []),
                n,
                n);
          } else {
            bloqueHasta = n;
          }
          continue;
        }
        if (texto != null && (texto.length >= 40 || imagen == null)) {
          // Lectura rápida del motor: si el folio solo trae analítica bien
          // alineada (o nada útil para la dieta), no hace falta la IA.
          final rapida = lecturaRapida(texto, n);
          if (!rapida.necesitaIa) {
            if (bloqueDesde != 0) {
              rapidos.addAll(rapida.resultados);
              bloqueHasta = n;
            } else {
              await registrar(
                  AnalisisPagina(
                      tipo: rapida.resultados.isEmpty ? TipoDocumento.otro : TipoDocumento.analitica,
                      resumen: rapida.resultados.isEmpty
                          ? 'sin datos clínicos para la dieta'
                          : '${rapida.resultados.length} resultados de analítica leídos',
                      hallazgos: rapida.resultados),
                  n,
                  n);
            }
            continue;
          }
          rapidos.addAll(rapida.resultados);
          if (bloqueDesde != 0 &&
              (bloque.length + texto.length > maxCaracteresBloque ||
                  n - bloqueDesde >= maxFoliosBloque)) {
            await enviarBloque();
          }
          if (bloqueDesde == 0) bloqueDesde = n;
          bloqueHasta = n;
          bloque
            ..writeln('=== FOLIO $n ===')
            ..writeln(texto.length > maxCaracteresBloque
                ? texto.substring(0, maxCaracteresBloque)
                : texto);
          continue;
        }
        // Poco texto reconocible (foto, gráfico): la IA mira la imagen.
        await enviarBloque();
        final r = await _consultarImagen(imagen!, n, total);
        await registrar(r, n, n);
      }
      await enviarBloque();
      if (d.estado != EstadoAnalisis.analizado) {
        await repositorio.guardar(
            d.copiar(estado: EstadoAnalisis.analizado, paginasAnalizadas: total));
      }
      return true;
    } on AnalisisPausadoPorTemperatura {
      final actual =
          (await repositorio.listar()).where((x) => x.id == doc.id).firstOrNull ?? doc;
      await repositorio.guardar(actual.copiar(estado: EstadoAnalisis.pendiente));
      _avisos.add('«${doc.nombre}»: Gemma se pausó por temperatura. El análisis se reanudará desde el último folio guardado cuando el dispositivo se enfríe.');
      _avisar();
      return false;
    } on Object catch (e) {
      final actual =
          (await repositorio.listar()).where((x) => x.id == doc.id).firstOrNull ?? doc;
      await repositorio.guardar(actual.copiar(estado: EstadoAnalisis.error));
      _avisos.add('«${doc.nombre}»: el análisis se detuvo ($e). Al volver a INFORMES se reanudará desde el último folio guardado.');
      _avisar();
      return false;
    }
  }

  /// Une lo leído por el motor con lo que aporta la IA (sin duplicar el
  /// mismo analito del mismo folio: manda la lectura del motor).
  static AnalisisPagina? _combinar(AnalisisPagina? ia, List<Hallazgo> leidos) {
    if (leidos.isEmpty) return ia;
    final claves = {for (final h in leidos) '${h.analito}@${h.pagina}'};
    final deIa = (ia?.hallazgos ?? const <Hallazgo>[])
        .where((h) => !(h.tipo == TipoHallazgo.resultado && claves.contains('${h.analito}@${h.pagina}')))
        .toList();
    return AnalisisPagina(
      tipo: ia?.tipo ?? TipoDocumento.analitica,
      fecha: ia?.fecha,
      resumen: ia?.resumen ?? '${leidos.length} resultados de analítica leídos',
      hallazgos: [...leidos, ...deIa],
    );
  }

  static const _soloJson =
      'IMPORTANTE: responde SOLO con el objeto JSON, sin texto antes ni después.\n';

  /// Consulta de texto con un reintento si la respuesta no es JSON válido.
  Future<AnalisisPagina?> _consultar(String Function() instruccion, int pagina) async {
    for (var intento = 0; intento < 2; intento++) {
      final previo = intento == 0 ? '' : _soloJson;
      final r = interpretarPagina(await ia.redactar(previo + instruccion()), pagina);
      if (r != null) return r;
    }
    return null;
  }

  Future<AnalisisPagina?> _consultarImagen(Uint8List imagen, int pagina, int total) async {
    for (var intento = 0; intento < 2; intento++) {
      final previo = intento == 0 ? '' : _soloJson;
      final r = interpretarPagina(
          await ia.leerImagen(imagen, previo + instruccionParaPagina(pagina, total)), pagina);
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
      if (p.vacio || !(await ia.info()).modeloEnDispositivo) return;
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

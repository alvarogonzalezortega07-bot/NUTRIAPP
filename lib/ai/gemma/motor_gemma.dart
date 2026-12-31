import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:path_provider/path_provider.dart';

import '../cola_inferencia.dart';
import '../errores_ia.dart';
import '../motor_analisis.dart';
import '../presupuesto_tokens.dart';
import '../prioridad_inferencia.dart';
import '../timeouts_ia.dart';
import '../../application/ia/politica_e2e.dart';
import '../../data/descargas/descarga_modelo_android.dart';
import '../../data/descargas/descarga_verificada.dart';
import 'modelos_gemma.dart';
import 'politica_liberacion.dart';
import 'proteccion_recursos.dart';
import 'proteccion_termica.dart';

MotorAnalisis crearMotorIa() => MotorGemma();

/// IA-16: el humo pide «OK»; se acepta solo esa palabra (con puntuación).
bool respuestaHumoValida(String r) =>
    RegExp(r'^\s*OK[.!]?\s*$', caseSensitive: false).hasMatch(r);

/// IA2-09/RA-45: una respuesta real solo confirma el runtime si es
/// utilizable. Antes cualquier texto no vacío (basura o JSON truncado)
/// marcaba «comprobada» y se saltaba el humo de IA-16 para siempre.
bool esRespuestaUtilParaComprobacion(String r) {
  final t = r.trim();
  if (t.length < 2) return false;
  if (!RegExp(r'[A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ]').hasMatch(t)) return false;
  if (t.startsWith('{')) {
    try {
      return jsonDecode(t) is Map;
    } on Object {
      return false; // JSON truncado o inválido no confirma nada
    }
  }
  return true;
}

/// IA2-08/RA-46: extracción documental determinista (temperatura 0,
/// como el humo); la redacción conserva algo de variedad.
double temperaturaPara(CasoUsoIa casoUso) =>
    casoUso == CasoUsoIa.redaccion ? 0.1 : 0;

/// Gemma 4 en el dispositivo (LiteRT-LM).
/// - Al entrar en la app se descarga sola E4B (3,66 GB) desde el repositorio
///   oficial litert-community (Apache 2.0, sin cuenta), con la revisión y la
///   huella SHA-256 fijadas en [gemma4E4b];
/// - el archivo verificado se conserva entre actualizaciones de la app y no
///   se vuelve a descargar mientras su huella siga siendo válida;
/// - «Lista» solo tras verificar tamaño + SHA-256, promoción atómica y una
///   inferencia de humo;
/// - si las mediciones demuestran que E4B no funciona en el dispositivo, pasa
///   a E2B y la variante activa se muestra siempre.
class MotorGemma implements MotorAnalisis {
  static final _e4bRuntime = LiteRtLmModels.gemma4E4bIt.generic;
  static final _e2bRuntime = LiteRtLmModels.gemma4E2bIt.generic;

  /// Tiempo máximo de una respuesta (una página o una redacción).
  static const limiteRespuesta = Duration(minutes: 5);

  /// Tiempo máximo de la inferencia de comprobación.
  static const limitePrueba = Duration(seconds: 90);

  /// Contexto total (entrada + historial + respuesta), no longitud de salida.
  /// 4.096 cubre los bloques clínicos acotados y limita la KV cache.
  static const contextoMaxTokens = 4096;

  bool _iniciado = false;
  bool _varianteElegida = false;
  bool _usarE2b = false;
  bool _registrado = false;
  String? _registradoRuta; // IA2-09/RA-45
  bool _comprobada = false;
  bool _fallaContada = false;
  int? _progreso;
  String? _error;
  EstadoIa? _estadoError;
  String? _errorCarga;
  MedicionIa? _medicion;
  String _motor = 'GPU';
  InferenceModel? _modelo;

  /// IA-17: sesión en curso con propietario. Solo su tarea puede cerrarla;
  /// cancelar el fondo solo detiene sesiones de fondo.
  _SesionPropietaria? _sesionActiva;
  int _secuenciaSesion = 0;
  bool _visionCargada = false;
  BackendIa _backendActual = BackendIa.gpu;
  int _generacionCarga = 0;
  final ColaInferencia _cola = ColaInferencia();
  Stream<int>? _preparacion;
  static const _canalRendimiento = MethodChannel('nutriapp/rendimiento');

  /// IA-18: propietario del mutex nativo (null si no lo tenemos).
  String? _mutexPropietario;
  int _secuenciaMutex = 0;
  int _generando = 0;
  _Memoria? _memoria;
  final ProteccionTermica _proteccionTermica = ProteccionTermica();
  final ProteccionRecursos _proteccionRecursos = ProteccionRecursos();
  int _inferencias = 0;
  int _bytes = 0;
  DateTime? _inicioDescarga;
  int _bytesInicio = 0;
  bool _pausada = false;
  Future<void>? _seleccionEnCurso; // IA-05
  Future<void>? _inicioEnCurso; // IA-05
  EspecModelo? _especActiva; // IA-06
  bool _liberarAlTerminar = false; // IA-15
  bool _intentoE4bRegistrado = false; // IA-11

  LiteRtLmVariant get _runtime => _usarE2b ? _e2bRuntime : _e4bRuntime;
  EspecModelo get _fijado => _usarE2b ? gemma4E2b : gemma4E4b;

  /// IA-06: especificación activa completa (candidato aceptado o fijado).
  /// Tamaño, progreso y clave de comprobación salen siempre de aquí.
  EspecModelo get _activa => _especActiva ?? _fijado;
  String get _nombre => _fijado.nombre;

  static EspecModelo _deCatalogo(LiteRtLmVariant v, String nombre) =>
      EspecModelo(
        nombre: nombre,
        repositorio: v.file.repo,
        revision: v.file.revision,
        archivo: v.file.installFilename,
        sha256: v.file.sha256,
        tamano: v.file.sizeBytes,
      );

  Future<Directory> _carpeta() async {
    final dir = await getApplicationSupportDirectory();
    return Directory('${dir.path}${Platform.pathSeparator}modelos');
  }

  // Prueba automática E2E: permite apuntar a otro archivo de modelo.
  static const _urlE2e = String.fromEnvironment('NUTRIAPP_MODELO_URL');
  static const _tamE2e = int.fromEnvironment('NUTRIAPP_MODELO_TAMANO');
  static const _shaE2e = String.fromEnvironment('NUTRIAPP_MODELO_SHA');

  void _trazaE2e(String evento) {
    if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) {
      debugPrint('NUTRIAPP_E2E_MODELO: $evento');
    }
  }

  Descarga _crear(EspecModelo m, Directory dir) {
    final destino = File('${dir.path}${Platform.pathSeparator}${m.archivo}');
    final url = _urlE2e.isEmpty ? m.url : _urlE2e;
    final tam = _tamE2e == 0 ? m.tamano : _tamE2e;
    final sha = _shaE2e.isEmpty ? m.sha256 : _shaE2e;
    // Android: la descarga la hace un servicio en primer plano (sigue con la
    // app cerrada, por Wi-Fi o datos). Misma ruta y marca «.ok» que la
    // descarga Dart, así se aprovecha lo ya descargado.
    if (Platform.isAndroid) {
      return DescargaModeloAndroid(
        url: url,
        destino: destino,
        tamano: tam,
        sha256: sha,
      );
    }
    return DescargaVerificada(
      url: url,
      destino: destino,
      tamano: tam,
      sha256: sha,
    );
  }

  /// RA3-IA-15: una sola resolución de especificación por variante y
  /// sesión (single-flight + caché). Antes cada info()/preparación
  /// re-resolvía candidatos y podía re-verificar el archivo de
  /// 3,66 GB; la especificación activa no cambia a mitad de sesión.
  final _descargaCache = <bool, (Descarga, EspecModelo)>{};
  final _descargaEnCurso = <bool, Future<Descarga>>{};

  Future<Descarga> _descarga({bool? e2b}) {
    final usar = e2b ?? _usarE2b;
    final enCache = _descargaCache[usar];
    if (enCache != null) {
      if (usar == _usarE2b) _especActiva = enCache.$2;
      return Future.value(enCache.$1);
    }
    return _descargaEnCurso[usar] ??=
        _resolverDescarga(e2b: usar).whenComplete(() {
      final _ = _descargaEnCurso.remove(usar);
    });
  }

  /// Descarga de la variante en uso: si un candidato aceptado ya está
  /// completo y verificado en el dispositivo se usa ese (no se descarga de
  /// nuevo); si no, el fijado.
  Future<Descarga> _resolverDescarga({bool? e2b}) async {
    final usar = e2b ?? _usarE2b;
    final fijado = usar ? gemma4E2b : gemma4E4b;
    _trazaE2e('ruta de descarga solicitada: ${fijado.nombre}');
    final catalogo = _deCatalogo(
      usar ? _e2bRuntime : _e4bRuntime,
      fijado.nombre,
    );
    final dir = await _carpeta();
    _trazaE2e('directorio local resuelto');
    final especs = candidatos(fijado, catalogo);
    final lista = [for (final m in especs) _crear(m, dir)];
    _trazaE2e('candidatos locales: ${lista.length}');
    for (var i = 0; i < lista.length; i++) {
      _trazaE2e('comprobando archivo candidato');
      if (await lista[i].listo()) {
        _trazaE2e('archivo candidato completo');
        _descargaCache[usar] = (lista[i], especs[i]);
        if ((e2b ?? _usarE2b) == _usarE2b) _especActiva = especs[i];
        return lista[i];
      }
    }
    _trazaE2e('ningun candidato completo');
    _descargaCache[usar] = (lista.first, fijado);
    if ((e2b ?? _usarE2b) == _usarE2b) _especActiva = fijado;
    return lista.first;
  }

  File _archivoFallos(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}.fallos_e4b');

  Future<int> _fallosE4b() async {
    try {
      final f = _archivoFallos(await _carpeta());
      return int.tryParse((await f.readAsString()).trim()) ?? 0;
    } on Object {
      return 0;
    }
  }

  Future<void> _anotarFallosE4b(int n) async {
    try {
      final dir = await _carpeta();
      await dir.create(recursive: true);
      await _archivoFallos(dir).writeAsString('$n');
    } on Object {
      // Anotación opcional.
    }
  }

  File _archivoIntento(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}.intento_e4b');

  /// IA-11: registrar el intento ANTES de cargar. Si el proceso muere
  /// cargando E4B, al reiniciar cuenta como fallo (antes no contaba nada).
  Future<void> _registrarIntentoE4b() async {
    if (_usarE2b || _intentoE4bRegistrado) return;
    _intentoE4bRegistrado = true;
    try {
      final dir = await _carpeta();
      await dir.create(recursive: true);
      await _archivoIntento(dir).writeAsString(
        '${DateTime.now().toIso8601String()}|${_activa.sha256}|${_backendActual.name}',
        flush: true,
      );
    } on Object {
      // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
    }
  }

  Future<void> _limpiarIntentoE4b() async {
    try {
      final f = _archivoIntento(await _carpeta());
      if (await f.exists()) await f.delete();
    } on Object {
      // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
    }
  }

  /// Al seleccionar variante, un intento sin limpiar = muerte del proceso
  /// durante la carga: cuenta una vez y se limpia.
  Future<void> _contarIntentoHuerfano() async {
    try {
      final f = _archivoIntento(await _carpeta());
      if (!await f.exists()) return;
      final contenido = await f.readAsString();
      await f.delete();
      // RA3-IA-14: un intento de otra especificación (modelo cambiado)
      // no cuenta como fallo de la actual.
      if (!intentoE4bCuentaComoFallo(contenido, {
        gemma4E4b.sha256,
        _deCatalogo(_e4bRuntime, gemma4E4b.nombre).sha256,
      })) {
        return;
      }
      if (!_fallaContada) {
        _fallaContada = true;
        await _anotarFallosE4b(await _fallosE4b() + 1);
      }
    } on Object {
      // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
    }
  }

  /// IA-05: single-flight de selección de variante.
  Future<void> _seleccionarVariante() => _seleccionEnCurso ??=
      _seleccionarVarianteUnaVez().whenComplete(() => _seleccionEnCurso = null);

  Future<void> _seleccionarVarianteUnaVez() async {
    if (_varianteElegida) return;
    // Si ya se pasó a E2B en otra ocasión (E4B descartado), se sigue con E2B.
    _trazaE2e('comprobando modelo E4B existente');
    await _contarIntentoHuerfano();
    final fallos = await _fallosE4b();
    _trazaE2e('contador de fallos E4B=$fallos');
    final e4bListo = await (await _descarga(e2b: false)).listo();
    _trazaE2e('modelo E4B existente=$e4bListo');
    if (fallos >= fallosParaRetroceso && !e4bListo) {
      // Solo con fallos demostrados se retrocede; un E2B residual de una
      // versión anterior no desplaza a un E4B viable (IA-11): se prepara
      // E4B y E2B queda como respaldo hasta que E4B esté listo.
      final e2bListo = await (await _descarga(e2b: true)).listo();
      _usarE2b = e2bListo;
      if (!_usarE2b) _usarE2b = true; // descargar E2B, no reintentar E4B
    } else {
      _usarE2b = false;
      // Reevaluar: si E4B ya está, el contador viejo no lo descarta.
      if (e4bListo && fallos > 0) await _anotarFallosE4b(0);
    }
    _varianteElegida = true;
  }

  /// IA-05: inicialización single-flight.
  Future<void> _iniciar() {
    if (_iniciado) return Future<void>.value();
    return _inicioEnCurso ??= () async {
      await _seleccionarVariante();
      if (_iniciado) return;
      await conTimeoutFase(
        FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]),
        fase: 'inicializar el motor de IA',
        limite: LimitesFaseIa.inicializarRuntime,
      );
      _iniciado = true;
    }()
        .whenComplete(() => _inicioEnCurso = null);
  }

  @override
  Future<InfoIa> info() async {
    try {
      // Estado y verificación del archivo no necesitan inicializar el runtime
      // de inferencia. Este se carga solo al preparar o utilizar Gemma.
      await _seleccionarVariante();
    } on Object catch (e) {
      return InfoIa(
        EstadoIa.error,
        detalle:
            'No se pudo comprobar el modelo local: ${mensajeIaParaUsuario(e)}',
      );
    }
    final gb = _activa.gb;
    if (_pausada || DescargaModeloAndroid.pausada) {
      return InfoIa(
        EstadoIa.enPausa,
        modelo: _nombre,
        progreso: _progreso,
        tamanoGb: gb,
        detalle: 'Descarga en pausa. Los bytes ya recibidos se conservan.',
        bytes: _bytes,
        bytesTotales: _activa.tamano,
        inferencias: _inferencias,
      );
    }
    if (_progreso != null) {
      final estado = DescargaModeloAndroid.verificando
          ? EstadoIa.verificando
          : switch (DescargaModeloAndroid.codigo) {
              'sin_conexion' => EstadoIa.sinConexion,
              'sin_espacio' => EstadoIa.sinEspacio,
              _ => EstadoIa.descargando,
            };
      return InfoIa(
        estado,
        modelo: _nombre,
        progreso: _progreso,
        tamanoGb: gb,
        detalle: DescargaModeloAndroid.ultimoError,
        bytes: _bytes,
        bytesTotales: _activa.tamano,
        restante: _restante(),
        inferencias: _inferencias,
      );
    }
    if (Platform.isAndroid) {
      final nativo = await DescargaModeloAndroid.estadoActual(_activa.tamano);
      if (nativo != null) {
        // IA-01: la pausa persistida se refleja en memoria al reiniciar.
        if (nativo.pausada) _pausada = true;
        _bytes = nativo.bytes;
        final estado = nativo.pausada
            ? EstadoIa.enPausa
            : nativo.verificando
                ? EstadoIa.verificando
                : switch (nativo.codigo) {
                    'sin_conexion' => EstadoIa.sinConexion,
                    'sin_espacio' => EstadoIa.sinEspacio,
                    'pausada' => EstadoIa.enPausa,
                    _ when nativo.progreso != null => EstadoIa.descargando,
                    _ => EstadoIa.error,
                  };
        return InfoIa(
          estado,
          modelo: _nombre,
          progreso: nativo.progreso,
          tamanoGb: gb,
          detalle: nativo.error,
          bytes: nativo.bytes,
          bytesTotales: nativo.tamano,
          restante: _restante() ?? nativo.restante, // IA-48 ETA persistida
          datosMoviles: nativo.datosMoviles,
          inferencias: _inferencias,
        );
      }
    }
    if (await (await _descarga()).listo()) {
      // IA-16: un error de carga invalida «Lista» aunque hubiera marca.
      if (_errorCarga != null) {
        _comprobada = false;
        return InfoIa(
          EstadoIa.error,
          modelo: _nombre,
          tamanoGb: gb,
          detalle: _errorCarga,
          medicion: _medicion,
          inferencias: _inferencias,
        );
      }
      if (_comprobada || await _comprobacionGuardada()) {
        _comprobada = true;
        return InfoIa(
          EstadoIa.lista,
          modelo: _nombre,
          tamanoGb: gb,
          medicion: _medicion,
          inferencias: _inferencias,
        );
      }
      if (_errorCarga != null) {
        return InfoIa(
          EstadoIa.error,
          modelo: _nombre,
          tamanoGb: gb,
          detalle: _errorCarga,
          medicion: _medicion,
        );
      }
      return InfoIa(
        _cargando == null ? EstadoIa.disponible : EstadoIa.cargando,
        modelo: _nombre,
        tamanoGb: gb,
        medicion: _medicion,
        inferencias: _inferencias,
      );
    }
    if (_error != null) {
      return InfoIa(
        _estadoError ?? EstadoIa.error,
        modelo: _nombre,
        tamanoGb: gb,
        detalle: _error,
      );
    }
    return InfoIa(
      EstadoIa.noInstalada,
      modelo: _nombre,
      tamanoGb: gb,
      inferencias: _inferencias,
    );
  }

  Duration? _restante() {
    final inicio = _inicioDescarga;
    if (inicio == null) return null;
    final transcurrido = DateTime.now().difference(inicio).inMilliseconds;
    final avanzado = _bytes - _bytesInicio;
    if (transcurrido < 1500 || avanzado <= 0) return null;
    final falta = (_activa.tamano - _bytes).clamp(0, _activa.tamano);
    final ms = (falta * transcurrido / avanzado).round();
    return Duration(milliseconds: ms);
  }

  /// Preparación automática (descarga reanudable + verificación). Si ya hay
  /// una en curso, devuelve la misma. Si el modelo ya está verificado en el
  /// dispositivo, termina al instante sin descargar nada.
  @override
  Stream<int> instalar() {
    // El E2E de actualización no debe iniciar la descarga real de 3,66 GB.
    if (omitirDescargaRealEnE2eActualizacion()) {
      return Stream<int>.value(0);
    }
    return _preparacion ??= _preparar().asBroadcastStream();
  }

  Stream<int> _preparar() {
    final c = StreamController<int>();
    unawaited(() async {
      try {
        // Descargar/verificar el archivo no necesita cargar LiteRT-LM.
        _trazaE2e('seleccion de variante iniciada');
        await _seleccionarVariante();
        _trazaE2e('variante seleccionada: $_nombre');
        final d = await _descarga();
        _trazaE2e('comprobacion local del archivo iniciada');
        final listo = await d.listo();
        _trazaE2e('comprobacion local del archivo finalizada; listo=$listo');
        if (!listo && (_pausada || DescargaModeloAndroid.pausada)) {
          // IA-01: instalar() idempotente no levanta la pausa del usuario.
          _pausada = true;
          throw StateError(
            'Descarga en pausa. Los bytes ya recibidos se conservan.',
          );
        }
        if (!listo) {
          _trazaE2e('lectura de bytes parciales iniciada');
          final bytesParciales = await d.descargado();
          _trazaE2e('lectura de bytes parciales finalizada: $bytesParciales');
          _bytes = bytesParciales;
          _bytesInicio = bytesParciales;
          _inicioDescarga = DateTime.now();
          _progreso = bytesParciales * 100 ~/ _activa.tamano;
          c.add(_progreso!);
          _trazaE2e('inicio del transporte Android');
          await d.ejecutar((p) {
            _progreso = p;
            _bytes = DescargaModeloAndroid.bytesActuales > 0
                ? DescargaModeloAndroid.bytesActuales
                : (_activa.tamano * p / 100).round();
            if (!c.isClosed) c.add(p);
          });
        }
        _error = null;
        _estadoError = null;
        _trazaE2e('preparacion finalizada');
        if (!c.isClosed) c.add(100);
      } on FileSystemException {
        _error =
            'Espacio insuficiente: Gemma necesita ${_activa.gb.toStringAsFixed(1)} GB libres.';
        _estadoError = EstadoIa.sinEspacio;
        _trazaE2e('error de sistema de archivos: $_error');
        if (!c.isClosed) c.addError(StateError(_error!));
      } on SocketException catch (e) {
        _error = 'Sin conexión: vuelve a intentarlo cuando haya red.';
        _estadoError = EstadoIa.sinConexion;
        _trazaE2e('error de red: $e');
        if (!c.isClosed) c.addError(e);
      } on Object catch (e) {
        _error = 'La preparación de la IA se puede reintentar.';
        _estadoError = EstadoIa.error;
        _trazaE2e('error de preparacion: $e');
        if (!c.isClosed) c.addError(e);
      } finally {
        _progreso = null;
        _preparacion = null;
        _inicioDescarga = null;
        await c.close();
      }
    }());
    return c.stream;
  }

  /// Una sola carga en memoria aunque la pidan a la vez la precarga del
  /// arranque y un análisis (evita cargar el modelo dos veces).
  Future<InferenceModel>? _cargando;

  Future<InferenceModel> _obtenerModelo({bool vision = false}) async {
    // Single-flight: una sola carga; si la carga en curso no cubre visión
    // y esta tarea la necesita, se espera y se reevalúa (no se cargan dos
    // modelos a la vez ni se devuelve uno sin visión).
    var reintentoPropio = false;
    while (true) {
      final m = _modelo;
      if (m != null && !m.isClosed && (!vision || _visionCargada)) return m;
      final enCurso = _cargando;
      if (enCurso == null) {
        return _cargando =
            _cargarModelo(vision: vision).whenComplete(() => _cargando = null);
      }
      try {
        await enCurso;
      } on Object {
        // IA2-08/RA-46: el error de la carga ajena no se propaga a quien
        // esperaba (p. ej. visión esperando una carga de texto): cada
        // tarea reintenta su propia carga una vez.
        if (reintentoPropio) rethrow;
        reintentoPropio = true;
      }
    }
  }

  Future<InferenceModel> _crearModelo(
    PreferredBackend backend, {
    required bool vision,
  }) {
    if (vision) {
      return FlutterEdgeAi.getActiveModel(
        defaults: _runtime.runtimeDefaults,
        maxTokens: contextoMaxTokens,
        preferredBackend: backend,
        supportImage: true,
        maxNumImages: 1,
      );
    }
    return FlutterEdgeAi.getActiveModel(
      defaults: _runtime.runtimeDefaults,
      maxTokens: contextoMaxTokens,
      preferredBackend: backend,
    );
  }

  Future<InferenceModel> _cargarModelo({required bool vision}) async {
    // La prueba E2E (emulador) solo comprueba la descarga, no carga 3,7 GB.
    if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) {
      throw StateError('E2E: modelo no cargado');
    }
    final generacion = ++_generacionCarga;
    // IA-12: presupuesto de RAM antes de cargar, por variante y visión.
    await _proteccionRecursos.comprobar(
      variante: _usarE2b ? VarianteGemma.e2b : VarianteGemma.e4b,
      backend: BackendIa.gpu,
      vision: vision,
    );
    await _iniciar();
    final d = await _descarga();
    // RA3-IA-14: sin modelo listo no hay intento que contar. Antes el
    // intento se registraba antes de esta comprobación y el archivo
    // huérfano contaba como fallo de E4B al reiniciar, aunque el
    // modelo ni siquiera estaba descargado.
    if (!await d.listo()) {
      throw StateError('La IA local aún se está preparando.');
    }
    await _registrarIntentoE4b(); // IA-11 antes de cargar
    final reloj = Stopwatch()..start();
    try {
      // Gemma carga el codificador visual en GPU al habilitar imágenes. La
      // mayoría de analíticas pasan por OCR y solo necesitan texto: cargar
      // visión solo cuando una página no se pueda leer reduce RAM y calor.
      final anterior = _modelo;
      if (anterior != null && !anterior.isClosed) {
        _modelo = null;
        _visionCargada = false;
        await anterior.close();
      }
      if (!_registrado || _registradoRuta != d.destino.path) {
        // IA2-09/RA-45: el registro va ligado al archivo candidato real;
        // si cambia el candidato aceptado se vuelve a registrar, en vez
        // de seguir usando el archivo anterior con otra especificación.
        // Registra el archivo ya verificado (no lo copia ni lo descarga).
        await conTimeoutFase(
          FlutterEdgeAi.installModel(
            modelType: ModelType.gemma4,
            fileType: ModelFileType.litertlm,
          ).fromFile(d.destino.path).install(),
          fase: 'registrar el modelo',
          limite: LimitesFaseIa.registrarModelo,
        );
        _registrado = true;
        _registradoRuta = d.destino.path;
      }
      // Gráfica del móvil (GPU): según la ficha oficial del modelo, el
      // primer token llega mucho antes que en el procesador. Si la GPU no
      // está disponible, se usa el procesador.
      InferenceModel m;
      try {
        m = await conTimeoutFase(
          _crearModelo(PreferredBackend.gpu, vision: vision),
          fase: 'cargar el modelo en la GPU',
          limite: LimitesFaseIa.crearMotor,
          // IA-13: un motor que llega tras el timeout se cierra, no se filtra.
          alCompletarTarde: (tardio) => unawaited(tardio.close()),
        );
        _motor = 'GPU';
        _backendActual = BackendIa.gpu;
      } on TimeoutFaseIa {
        // No se intenta CPU en paralelo con una carga GPU bloqueada.
        rethrow;
      } on Object {
        // IA-12: durante la carga, antes del retroceso a CPU (más RAM).
        await _proteccionRecursos.comprobar(
          variante: _usarE2b ? VarianteGemma.e2b : VarianteGemma.e4b,
          backend: BackendIa.cpu,
          vision: vision,
        );
        m = await conTimeoutFase(
          _crearModelo(PreferredBackend.cpu, vision: vision),
          fase: 'cargar el modelo en el procesador',
          limite: LimitesFaseIa.crearMotor,
          alCompletarTarde: (tardio) => unawaited(tardio.close()),
        );
        _motor = 'CPU';
        _backendActual = BackendIa.cpu;
      }
      if (generacion != _generacionCarga) {
        // Watchdog: otra recuperación invalidó esta carga.
        await m.close();
        throw const TimeoutFaseIa(
          'cargar el modelo',
          LimitesFaseIa.crearMotor,
        );
      }
      _cargaMs = reloj.elapsedMilliseconds;
      _modelo = m;
      _visionCargada = vision;
      _errorCarga = null;
      if (!_usarE2b) {
        await _anotarFallosE4b(0);
        await _limpiarIntentoE4b();
      }
      (_memoria ??= _Memoria(this)).escuchar();
      return m;
    } on AnalisisPausadoPorRecursos {
      // IA-11/IA-12: pausar por RAM no cuenta para E2B.
      await _limpiarIntentoE4b();
      rethrow;
    } on AnalisisPausadoPorTemperatura {
      await _limpiarIntentoE4b();
      rethrow;
    } on TimeoutFaseIa catch (e) {
      // IA-11/IA-13: timeout no es fallo demostrado de E4B.
      await _limpiarIntentoE4b();
      _modelo = null;
      _visionCargada = false;
      _errorCarga = e.toString();
      rethrow;
    } on Object catch (e) {
      // Un fallo de carga anula la comprobación guardada: «Lista» exige que
      // el modelo cargue y responda de verdad.
      _comprobada = false;
      unawaited(_borrarComprobacion());
      if (_usarE2b) {
        _errorCarga =
            'Gemma 4 E2B no se pudo cargar: ${mensajeIaParaUsuario(e)}';
        rethrow;
      }
      // E4B no carga (normalmente por memoria). Un fallo aislado no basta:
      // se pasa a E2B solo si falla en dos sesiones distintas.
      await _limpiarIntentoE4b();
      var fallos = await _fallosE4b();
      if (!_fallaContada) {
        _fallaContada = true;
        fallos++;
        await _anotarFallosE4b(fallos);
      }
      if (fallos >= fallosParaRetroceso) {
        _usarE2b = true;
        _registrado = false;
        _registradoRuta = null;
        _comprobada = false;
        _errorCarga = null;
        _error =
            'Gemma 4 E4B no cabe en la memoria disponible de este dispositivo; se prepara Gemma 4 E2B.';
        _estadoError = EstadoIa.error;
        unawaited(instalar().drain<void>().catchError((_) {}));
      } else {
        _errorCarga =
            'Gemma 4 E4B no se pudo cargar ahora (memoria ocupada). Se reintentará al volver a abrir la app.';
      }
      throw StateError(_errorCarga ?? _error!);
    }
  }

  int _cargaMs = 0;
  bool _appEnSegundoPlano = false;

  /// Carga el modelo y hace una inferencia corta de comprobación (una sola
  /// vez por huella). Solo si supera la prueba el estado pasa a «Lista».
  @override
  Future<void> precalentar() async {
    if (_comprobada) return;
    // Ya comprobado con la misma huella y versión del runtime: una nueva APK
    // no fuerza otra inferencia de comprobación. Se carga solo al usar Gemma.
    if (await _comprobacionGuardada()) {
      _comprobada = true;
      return;
    }
    if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) {
      // El fixture E2E no es un LiteRT-LM: la integridad SHA ya se comprobó.
      _comprobada = true;
      return;
    }
    await _protegerAntesDeInferir();
    final reloj = Stopwatch()..start();
    try {
      final r = await _enCola(() async {
        final modelo = await _obtenerModelo();
        await _protegerAntesDeInferir(modeloYaCargado: true);
        _inferencias++;
        final s = await _abrirSesion(
          modelo,
          maxOutputTokens: CasoUsoIa.humo.tokensSalida,
          temperature: 0,
        );
        final propietario = _registrarSesion(s);
        try {
          return await _responder(
            s,
            limitePrueba,
            () => s.addQueryChunk(
              Message.text(
                text: 'Responde únicamente con la palabra: OK',
                isUser: true,
              ),
            ),
          );
        } finally {
          await _cerrarSesionPropia(propietario, s);
        }
      });
      // IA-16: humo con salida esperada, no cualquier texto no vacío.
      if (!respuestaHumoValida(r)) {
        _comprobada = false;
        unawaited(_borrarComprobacion());
        throw StateError('respuesta de comprobación no válida');
      }
      _medicion = MedicionIa(
        cargaMs: _cargaMs,
        pruebaMs: reloj.elapsedMilliseconds,
        motor: _motor,
        medida: DateTime.now(),
      );
      _comprobada = true;
      _errorCarga = null;
      await _guardarComprobacion();
    } on AnalisisPausadoPorTemperatura {
      rethrow;
    } on Object catch (e) {
      _errorCarga =
          'La inferencia de comprobación no se superó (${mensajeIaParaUsuario(e)}). Se reintentará.';
      rethrow;
    }
    await _limpiarModelosAntiguos();
    _programarLiberacion();
  }

  /// IA-12: térmica + RAM por variante/backend/visión, antes de cargar y
  /// también antes de generar con el modelo ya cargado.
  Future<void> _protegerAntesDeInferir({
    bool vision = false,
    bool modeloYaCargado = false,
  }) async {
    await _proteccionTermica.comprobarAntesDeInferir();
    await _proteccionRecursos.comprobar(
      variante: _usarE2b ? VarianteGemma.e2b : VarianteGemma.e4b,
      backend: _backendActual,
      vision: vision,
      modeloYaCargado: modeloYaCargado,
    );
  }

  /// IA-13: apertura de sesión con timeout; la sesión tardía se cierra.
  Future<InferenceModelSession> _abrirSesion(
    InferenceModel modelo, {
    required int maxOutputTokens,
    required double temperature,
    bool vision = false,
  }) =>
      conTimeoutFase(
        modelo.openSession(
          enableVisionModality: vision,
          maxOutputTokens: maxOutputTokens,
          temperature: temperature,
        ),
        fase: 'abrir la sesión de IA',
        limite: LimitesFaseIa.abrirSesion,
        alCompletarTarde: (tardia) => unawaited(tardia.close()),
      );

  int _registrarSesion(InferenceModelSession s) {
    final id = ++_secuenciaSesion;
    _sesionActiva = _SesionPropietaria(
      id: id,
      sesion: s,
      prioridad: ZonaInferencia.actual,
    );
    return id;
  }

  /// IA-17: solo el propietario cierra su sesión.
  Future<void> _cerrarSesionPropia(
    int propietario,
    InferenceModelSession s,
  ) async {
    if (_sesionActiva?.id == propietario) _sesionActiva = null;
    try {
      await s.close().timeout(LimitesFaseIa.cerrarSesion);
    } on Object {
      // La sesión pudo cerrarse al terminar el turno o bloquearse al
      // cerrar: no debe ocupar la cola (IA-13).
    }
  }

  /// Carga el runtime sin inferir, para responder antes al entrar en INFORMES.
  @override
  Future<void> precargar() async {
    if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) return;
    if (!await (await _descarga()).listo()) return;
    if (!_comprobada && !await _comprobacionGuardada()) return;
    // IA-14: sin precarga con calor, batería crítica o poca RAM.
    try {
      await _protegerAntesDeInferir();
    } on Object {
      return;
    }
    try {
      // IA2-08/RA-46: la precarga es fondo; antes entraba como
      // interactiva, adelantaba al análisis en cola y bloqueaba las
      // peticiones del usuario durante la carga.
      await _cola.ejecutar(prioridad: PrioridadInferencia.fondo, () async {
        final propietario = await _adquirirMutexNativo();
        try {
          await _obtenerModelo();
          return '';
        } finally {
          await _liberarMutexNativo(propietario);
        }
      });
      _programarLiberacion();
    } on Object {
      // La precarga es opcional: el siguiente uso real volverá a cargar.
    }
  }

  @override
  Future<void> pausarDescarga() async {
    _pausada = true;
    if (Platform.isAndroid) await DescargaModeloAndroid.pausar();
  }

  @override
  Future<void> reanudarDescarga() async {
    _pausada = false;
    if (Platform.isAndroid) await DescargaModeloAndroid.reanudar();
    instalar();
  }

  @override
  Future<void> liberarMemoria() => _liberar();

  @override
  Future<void> cancelarFondo() => _cancelarFondo();

  /// Marca de comprobación superada: huella del modelo + versión del runtime.
  Future<File> _archivoComprobacion() async =>
      File('${(await _carpeta()).path}${Platform.pathSeparator}.comprobada');

  static const _runtimeVersion = String.fromEnvironment(
    'NUTRIAPP_RUNTIME_VERSION',
    defaultValue: 'runtime-no-especificado',
  );

  /// IA-06/IA-16/IA2-09: huella del candidato activo + runtime (sin
  /// backend: ver [claveComprobacionModelo]).
  String get _claveComprobacion => claveComprobacionModelo(
        sha256: _activa.sha256,
        tamano: _activa.tamano,
        runtime: _runtimeVersion,
      );

  Future<bool> _comprobacionGuardada() async {
    try {
      final f = await _archivoComprobacion();
      return await f.exists() &&
          claveComprobacionValida(
            await f.readAsString(),
            sha256: _activa.sha256,
            tamano: _activa.tamano,
            runtime: _runtimeVersion,
          ) &&
          await (await _descarga()).listo();
    } on Object {
      return false;
    }
  }

  Future<void> _guardarComprobacion() async {
    try {
      final f = await _archivoComprobacion();
      await f.parent.create(recursive: true);
      await f.writeAsString(_claveComprobacion, flush: true);
    } on Object {
      // Sin marca: la próxima apertura vuelve a comprobar.
    }
  }

  Future<void> _borrarComprobacion() async {
    try {
      final f = await _archivoComprobacion();
      if (await f.exists()) await f.delete();
    } on Object {
      // Nada que borrar.
    }
  }

  /// La primera respuesta real también confirma el runtime. Así el flujo de
  /// trabajo no paga una inferencia artificial antes de analizar el documento.
  Future<void> _registrarInferenciaUtil(
    String respuesta,
    Stopwatch reloj,
  ) async {
    if (!esRespuestaUtilParaComprobacion(respuesta)) return;
    _medicion = MedicionIa(
      cargaMs: _cargaMs,
      pruebaMs: reloj.elapsedMilliseconds,
      motor: _motor,
      medida: DateTime.now(),
    );
    _comprobada = true;
    _errorCarga = null;
    await _guardarComprobacion();
  }

  /// Tras [inactividad] sin generar, se libera el modelo (memoria y GPU
  /// libres para la interfaz). Se vuelve a cargar solo en el siguiente uso.
  static const inactividad = PoliticaLiberacionGemma.inactividad;
  static const _politicaLiberacion = PoliticaLiberacionGemma();
  Timer? _temporizadorInactivo;

  void _programarLiberacion() {
    if (_liberarAlTerminar && _generando == 0 && _cargando == null) {
      _liberarAlTerminar = false;
      unawaited(_liberar());
      return;
    }
    _temporizadorInactivo?.cancel();
    final espera = _politicaLiberacion.espera(segundoPlano: _appEnSegundoPlano);
    if (espera == Duration.zero) {
      unawaited(_liberar());
      return;
    }
    _temporizadorInactivo = Timer(espera, () => unawaited(_liberar()));
  }

  /// Cuando ya se usa un modelo verificado y comprobado, borra archivos de
  /// modelos anteriores (otra versión o variante) para no ocupar espacio.
  /// Nunca borra el que está en uso ni descargas a medias de este.
  Future<void> _limpiarModelosAntiguos() async {
    try {
      final actual = (await _descarga()).destino;
      final dir = actual.parent;
      if (!await dir.exists()) return;
      await for (final e in dir.list()) {
        final nombre = e.uri.pathSegments.last;
        // IA-08: solo modelos antiguos; metadatos y .ok se conservan.
        if (e is File &&
            nombre.endsWith('.litertlm') &&
            e.path != actual.path) {
          await e.delete();
        }
      }
    } on Object {
      // Limpieza opcional.
    }
  }

  Future<void> _liberar() async {
    if (_generando > 0 || _cargando != null) {
      // IA-15: presión de memoria durante uso = liberar al terminar,
      // no reprogramar a 150 s ignorando el aviso de Android.
      _liberarAlTerminar = true;
      return;
    }
    _liberarAlTerminar = false;
    _temporizadorInactivo?.cancel();
    _temporizadorInactivo = null;
    final activa = _sesionActiva;
    if (activa != null) {
      await _cerrarSesionPropia(activa.id, activa.sesion);
    }
    final m = _modelo;
    _modelo = null;
    _visionCargada = false;
    if (m != null && !m.isClosed) {
      try {
        await m.close().timeout(LimitesFaseIa.cerrarSesion);
      } on Object {
        // IA-13: cerrar no debe bloquear la liberación.
      }
    }
  }

  Future<void> _cancelarFondo() async {
    _cola.cancelarFondo();
    // IA-17/IA-21: solo se detiene la sesión si su propietario es de fondo;
    // una inferencia interactiva en curso no se toca.
    final activa = _sesionActiva;
    if (activa != null && activa.prioridad == PrioridadInferencia.fondo) {
      try {
        await activa.sesion
            .stopGeneration()
            .timeout(const Duration(seconds: 5));
      } on Object {
        // La sesión pudo terminar justo antes.
      }
    }
  }

  /// IA-18: mutex nativo fail-closed con propietario. El timeout o un
  /// fallo del canal en Android propagan el error y NO se infiere; el
  /// fail-open solo existe sin canal en plataformas no Android.
  Future<String?> _adquirirMutexNativo() async {
    if (!Platform.isAndroid) return null;
    final propietario = 'inferencia-${++_secuenciaMutex}';
    final bool? ok;
    try {
      ok = await _canalRendimiento.invokeMethod<bool>('adquirirInferencia', {
        'timeoutMs': LimitesFaseIa.adquirirMutex.inMilliseconds,
        'propietario': propietario,
      }).timeout(
        LimitesFaseIa.adquirirMutex + const Duration(seconds: 10),
      );
    } on MissingPluginException {
      throw StateError(
        'No se pudo asegurar el acceso exclusivo a Gemma en Android. '
        'No se inicia la inferencia.',
      );
    } on TimeoutException {
      throw StateError(
        'Gemma ya está ocupada con otra inferencia. Espera a que termine.',
      );
    }
    if (ok != true) {
      throw StateError(
        'Gemma ya está ocupada con otra inferencia. Espera a que termine.',
      );
    }
    _mutexPropietario = propietario;
    return propietario;
  }

  /// Libera solo si [propietario] sigue siendo el dueño registrado.
  Future<void> _liberarMutexNativo(String? propietario) async {
    if (propietario == null || _mutexPropietario != propietario) return;
    _mutexPropietario = null;
    try {
      await _canalRendimiento.invokeMethod<void>(
        'liberarInferencia',
        {'propietario': propietario},
      );
    } on Object {
      // El proceso nativo pudo reiniciarse.
    }
  }

  /// Respuesta completa con tiempo máximo: si se supera, se detiene la
  /// generación en el motor nativo y se informa del error.
  Future<String> _responder(
    InferenceModelSession s,
    Duration limite,
    Future<void> Function() enviar,
  ) async {
    var pausaTermica = false;
    Future<void> detener({bool porTemperatura = false}) async {
      if (pausaTermica) return;
      pausaTermica = porTemperatura;
      try {
        await s.stopGeneration().timeout(const Duration(seconds: 5));
      } on Object {
        // La sesión pudo terminar justo antes de recibir la señal.
      }
    }

    final vigilancia = Platform.isAndroid
        ? _proteccionTermica.vigilar(() => detener(porTemperatura: true))
        : null;
    Future<Never> detenerPorTiempo() async {
      await detener();
      throw TimeoutException(
        'La IA tardó más de ${limite.inMinutes > 0 ? '${limite.inMinutes} min' : '${limite.inSeconds} s'}',
        limite,
      );
    }

    try {
      // RA-04: al vencer se para la generación y se espera el fin REAL
      // de enviar/getResponse antes de salir: cerrar la sesión con la
      // generación nativa viva permitía sesiones concurrentes.
      final vigilada = vigilarTarea<String>(
        () async {
          await enviar();
          return s.getResponse();
        },
        fase: 'completar la respuesta',
        limite: limite,
        alVencer: detener,
        // RA3-IA-06: si stopGeneration no mata lo nativo, se cierra la
        // sesión a la fuerza tras el plazo de gracia; la cola no queda
        // colgada para siempre.
        alEscalar: () async {
          try {
            await s.close().timeout(const Duration(seconds: 5));
          } on Object {
            // Cierre de mejor esfuerzo; la cota de finReal manda.
          }
        },
        plazoGracia: const Duration(seconds: 15),
      );
      final String respuesta;
      try {
        respuesta = await vigilada.resultado;
      } on TimeoutFaseIa {
        await vigilada.finReal;
        await detenerPorTiempo();
      }
      if (pausaTermica) throw const AnalisisPausadoPorTemperatura();
      return respuesta;
    } on Object {
      // stopGeneration suele cerrar getResponse con una excepción de cancelación.
      // Si la causa fue térmica, conservar la semántica de pausa recuperable.
      if (pausaTermica) throw const AnalisisPausadoPorTemperatura();
      rethrow;
    } finally {
      vigilancia?.cancel();
    }
  }

  /// Una generación cada vez (el modelo es único en el dispositivo).
  /// Las peticiones interactivas adelantan al análisis documental en cola.
  /// IA-13: watchdog de tarea completa; la sesión del propietario se
  /// detiene al vencer. RA-04: al vencer, el llamador recibe el timeout
  /// pero la cola y el mutex NO se liberan hasta que la tarea nativa
  /// termina de verdad (el timeout de Dart no la cancela): nunca hay
  /// dos sesiones concurrentes sobre el mismo motor.
  Future<String> _enCola(
    Future<String> Function() tarea, {
    bool vision = false,
  }) {
    final resultado = Completer<String>();
    unawaited(
      _cola.ejecutar(() async {
        String? propietarioMutex;
        var contada = false;
        try {
          await _protegerAntesDeInferir(
            vision: vision,
            modeloYaCargado: _modelo != null && !_modelo!.isClosed,
          );
          propietarioMutex = await _adquirirMutexNativo();
          _generando++;
          contada = true;
          _temporizadorInactivo?.cancel();
          final vigilada = vigilarTarea<String>(
            tarea,
            fase: 'completar la inferencia',
            limite: LimitesFaseIa.tareaCompleta,
            alVencer: () async {
              _generacionCarga++;
              final activa = _sesionActiva;
              if (activa != null) {
                try {
                  await activa.sesion
                      .stopGeneration()
                      .timeout(const Duration(seconds: 5));
                } on Object {
                  // La sesión pudo terminar justo antes.
                }
              }
            },
            // RA3-IA-06: escalada final: cerrar sesión y modelo e
            // invalidar el motor; la siguiente inferencia recarga.
            alEscalar: () async {
              _generacionCarga++;
              final activa = _sesionActiva;
              _sesionActiva = null;
              if (activa != null) {
                try {
                  await activa.sesion
                      .close()
                      .timeout(const Duration(seconds: 5));
                } on Object {
                  // Mejor esfuerzo.
                }
              }
              final m = _modelo;
              _modelo = null;
              _visionCargada = false;
              if (m != null && !m.isClosed) {
                try {
                  await m.close().timeout(const Duration(seconds: 5));
                } on Object {
                  // Mejor esfuerzo.
                }
              }
            },
            plazoGracia: const Duration(seconds: 30),
          );
          try {
            resultado.complete(await vigilada.resultado);
          } on Object catch (e, st) {
            resultado.completeError(e, st);
          }
          // RA-04: fin real antes de liberar cola/mutex.
          await vigilada.finReal;
        } on Object catch (e, st) {
          if (!resultado.isCompleted) resultado.completeError(e, st);
        } finally {
          if (contada) _generando--;
          if (propietarioMutex != null) {
            await _liberarMutexNativo(propietarioMutex);
          }
          if (_generando == 0) {
            if (_liberarAlTerminar) {
              _liberarAlTerminar = false;
              unawaited(_liberar());
            } else {
              _programarLiberacion();
            }
          }
        }
      }),
    );
    return resultado.future;
  }

  Future<int> _tokensDe(InferenceModelSession s, String texto) async {
    try {
      return await s.sizeInTokens(texto).timeout(LimitesFaseIa.contarTokens);
    } on Object {
      return estimarTokens(texto);
    }
  }

  Future<void> _asegurarCabe(
    InferenceModelSession s,
    String prompt,
    int salida, {
    int tokensExtra = 0,
  }) async {
    // IA2-08: si la estimación conservadora ya deja holgura amplia, no
    // se paga la tokenización nativa en cada inferencia.
    final estimado = estimarTokens(prompt) + salida + tokensExtra;
    if (estimado <= presupuestoTotalTokens * 0.8) return;
    final tokens = await _tokensDe(s, prompt) + tokensExtra;
    if (tokens + salida > presupuestoTotalTokens ||
        tokens + salida > ventanaUsableGemma) {
      throw const LimiteContextoIa();
    }
  }

  Never _relanzarIa(Object e) {
    if (e is AnalisisPausadoPorTemperatura ||
        e is AnalisisPausadoPorRecursos ||
        e is LimiteContextoIa ||
        e is TimeoutFaseIa) {
      throw e;
    }
    if (esLimiteContexto(e)) throw const LimiteContextoIa();
    // RA3-IA-07: RESOURCE_EXHAUSTED sin contexto = pausa por recursos,
    // no partición ni error terminal del documento.
    if (esRecursosAgotados(e)) {
      throw AnalisisPausadoPorRecursos(
        const RecursosAgotadosIa().toString(),
      );
    }
    throw e;
  }

  @override
  Future<String> leerImagen(
    Uint8List imagen,
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.documento,
  }) async {
    final reloj = Stopwatch()..start();
    try {
      final respuesta = await _enCola(vision: true, () async {
        final modelo = await _obtenerModelo(vision: true);
        await _protegerAntesDeInferir(vision: true, modeloYaCargado: true);
        _inferencias++;
        // IA-17: sesión local a esta tarea; nadie más puede cerrarla.
        final s = await _abrirSesion(
          modelo,
          vision: true,
          maxOutputTokens: casoUso.tokensSalida,
          temperature: temperaturaPara(casoUso),
        );
        final propietario = _registrarSesion(s);
        try {
          // IA2-08/RA-46: los tokens de la imagen también cuentan.
          await _asegurarCabe(
            s,
            instruccion,
            casoUso.tokensSalida,
            tokensExtra: tokensReservaImagen,
          );
          return await _responder(
            s,
            limiteRespuesta,
            () => s.addQueryChunk(
              Message.withImage(
                text: instruccion,
                imageBytes: imagen,
                isUser: true,
              ),
            ),
          );
        } finally {
          await _cerrarSesionPropia(propietario, s);
        }
      });
      await _registrarInferenciaUtil(respuesta, reloj);
      return respuesta;
    } on Object catch (e) {
      _relanzarIa(e);
    }
  }

  @override
  Future<String> redactar(
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.redaccion,
  }) async {
    final reloj = Stopwatch()..start();
    try {
      final respuesta = await _enCola(() async {
        final modelo = await _obtenerModelo();
        await _protegerAntesDeInferir(modeloYaCargado: true);
        _inferencias++;
        // Cada consulta independiente abre conversación nueva sobre el
        // mismo Engine: no se recargan los 3,66 GB ni se hereda historial.
        // IA-22: la salida es la del caso de uso (redacción 512, documento
        // 1024), coherente con el presupuesto del prompt.
        final s = await _abrirSesion(
          modelo,
          maxOutputTokens: casoUso.tokensSalida,
          temperature: temperaturaPara(casoUso),
        );
        final propietario = _registrarSesion(s);
        try {
          await _asegurarCabe(s, instruccion, casoUso.tokensSalida);
          return await _responder(
            s,
            limiteRespuesta,
            () =>
                s.addQueryChunk(Message.text(text: instruccion, isUser: true)),
          );
        } finally {
          await _cerrarSesionPropia(propietario, s);
        }
      });
      await _registrarInferenciaUtil(respuesta, reloj);
      return respuesta;
    } on Object catch (e) {
      _relanzarIa(e);
    }
  }
}

class _SesionPropietaria {
  const _SesionPropietaria({
    required this.id,
    required this.sesion,
    required this.prioridad,
  });

  final int id;
  final InferenceModelSession sesion;
  final PrioridadInferencia prioridad;
}

/// Aviso de memoria baja del sistema, o la app pasa a segundo plano →
/// libera el modelo si está inactivo. Con 3,7 GB cargados mientras se usa
/// otra app, Android cerraba NUTRIAPP para recuperar memoria (al volver
/// arrancaba de cero, lenta, y se perdía lo que no estaba guardado).
class _Memoria with WidgetsBindingObserver {
  _Memoria(this.motor);

  final MotorGemma motor;
  bool _activa = false;

  void escuchar() {
    if (_activa) return;
    _activa = true;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didHaveMemoryPressure() => unawaited(motor._liberar());

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    motor._appEnSegundoPlano = estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.hidden ||
        estado == AppLifecycleState.detached;
    if (motor._appEnSegundoPlano) {
      // Segundo plano: liberar en cuanto no haya una generación en curso
      // (Android 15 congela el proceso y reclama los 3,7 GB).
      motor._programarLiberacion();
    } else if (estado == AppLifecycleState.resumed) {
      motor._programarLiberacion();
    }
  }
}

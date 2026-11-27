import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:path_provider/path_provider.dart';

import '../motor_analisis.dart';
import '../../data/descargas/descarga_modelo_android.dart';
import '../../data/descargas/descarga_verificada.dart';

MotorAnalisis crearMotorIa() => MotorGemma();

/// Gemma 4 en el dispositivo (LiteRT-LM). Se prepara sola al abrir la app,
/// sin botones: descarga única y reanudable de E4B (3,66 GB) desde el
/// repositorio oficial litert-community (Apache 2.0, sin cuenta), verificada
/// con SHA-256. Si E4B no cabe en memoria, pasa sola a E2B (2,59 GB).
class MotorGemma implements MotorAnalisis {
  static final _e4b = LiteRtLmModels.gemma4E4bIt.generic;
  static final _e2b = LiteRtLmModels.gemma4E2bIt.generic;

  bool _iniciado = false;
  bool _usarE2b = false;
  bool _registrado = false;
  int? _progreso;
  String? _error;
  InferenceModel? _modelo;
  Future<void> _cola = Future.value();
  Stream<int>? _preparacion;

  LiteRtLmVariant get _variante => _usarE2b ? _e2b : _e4b;
  String get _nombre => _usarE2b ? 'Gemma 4 E2B' : 'Gemma 4 E4B';

  /// Android: la descarga la hace un servicio en primer plano de Android
  /// (sigue con la app cerrada, por Wi-Fi o datos). Misma ruta y marca que
  /// la descarga Dart, así se aprovecha lo ya descargado.
  Future<Descarga> _descarga(LiteRtLmVariant v) async {
    final dir = await getApplicationSupportDirectory();
    final a = v.file;
    final destino = File('${dir.path}${Platform.pathSeparator}modelos'
        '${Platform.pathSeparator}${a.installFilename}');
    if (Platform.isAndroid) {
      return DescargaModeloAndroid(url: _url(a.url), destino: destino, tamano: _tam(a.sizeBytes), sha256: _sha(a.sha256));
    }
    return DescargaVerificada(url: a.url, destino: destino, tamano: a.sizeBytes, sha256: a.sha256);
  }

  // Prueba automática E2E: permite apuntar a otro archivo de modelo.
  static const _urlE2e = String.fromEnvironment('NUTRIAPP_MODELO_URL');
  static const _tamE2e = int.fromEnvironment('NUTRIAPP_MODELO_TAMANO');
  static const _shaE2e = String.fromEnvironment('NUTRIAPP_MODELO_SHA');
  String _url(String u) => _urlE2e.isEmpty ? u : _urlE2e;
  int _tam(int t) => _tamE2e == 0 ? t : _tamE2e;
  String _sha(String h) => _shaE2e.isEmpty ? h : _shaE2e;

  Future<void> _iniciar() async {
    if (_iniciado) return;
    await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
    _iniciado = true;
    // Si ya se pasó a E2B en otra ocasión, se sigue usando E2B.
    if (!await (await _descarga(_e4b)).listo() && await (await _descarga(_e2b)).listo()) {
      _usarE2b = true;
    }
  }

  @override
  Future<InfoIa> info() async {
    try {
      await _iniciar();
    } on Object catch (e) {
      return InfoIa(EstadoIa.error, detalle: 'No se pudo iniciar la IA local: $e');
    }
    final gb = _variante.file.sizeBytes / 1e9;
    if (_progreso != null) {
      return InfoIa(EstadoIa.descargando,
          modelo: _nombre, progreso: _progreso, tamanoGb: gb, detalle: DescargaModeloAndroid.ultimoError);
    }
    if (await (await _descarga(_variante)).listo()) {
      return InfoIa(EstadoIa.lista, modelo: _nombre, tamanoGb: gb);
    }
    return InfoIa(_error == null ? EstadoIa.noInstalada : EstadoIa.error,
        modelo: _nombre, tamanoGb: gb, detalle: _error);
  }

  /// Preparación automática (descarga reanudable + verificación). Si ya hay
  /// una en curso, devuelve la misma.
  @override
  Stream<int> instalar() => _preparacion ??= _preparar().asBroadcastStream();

  Stream<int> _preparar() {
    final c = StreamController<int>();
    () async {
      try {
        await _iniciar();
        final d = await _descarga(_variante);
        if (!await d.listo()) {
          _progreso = (await d.descargado()) * 100 ~/ _variante.file.sizeBytes;
          c.add(_progreso!);
          await d.ejecutar((p) {
            _progreso = p;
            if (!c.isClosed) c.add(p);
          });
        }
        _error = null;
        if (!c.isClosed) c.add(100);
      } on FileSystemException {
        _error = 'No hay espacio suficiente: Gemma necesita '
            '${(_variante.file.sizeBytes / 1e9).toStringAsFixed(1)} GB libres.';
        if (!c.isClosed) c.addError(StateError(_error!));
      } on Object catch (e) {
        _error = 'La preparación de la IA se reanudará sola ($e).';
        if (!c.isClosed) c.addError(e);
      } finally {
        _progreso = null;
        _preparacion = null;
        await c.close();
      }
    }();
    return c.stream;
  }

  /// Una sola carga en memoria aunque la pidan a la vez la precarga del
  /// arranque y un análisis (evita cargar el modelo dos veces).
  Future<InferenceModel>? _cargando;

  Future<InferenceModel> _obtenerModelo() {
    final m = _modelo;
    if (m != null && !m.isClosed) return Future.value(m);
    return _cargando ??= _cargarModelo().whenComplete(() => _cargando = null);
  }

  Future<InferenceModel> _cargarModelo() async {
    // La prueba E2E (emulador) solo comprueba la descarga, no carga 3,7 GB.
    if (const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) throw StateError('E2E: modelo no cargado');
    await _iniciar();
    final d = await _descarga(_variante);
    if (!await d.listo()) throw StateError('La IA local aún se está preparando.');
    try {
      if (!_registrado) {
        // Registra el archivo ya verificado (no copia ni vuelve a descargar).
        await FlutterEdgeAi.installModel(
          modelType: ModelType.gemma4,
          fileType: ModelFileType.litertlm,
        ).fromFile(d.destino.path).install();
        _registrado = true;
      }
      // Gráfica del móvil (GPU): según la ficha oficial del modelo, el
      // primer token llega en 0,8 s frente a 5,3 s en el procesador. Si la
      // GPU no está disponible, se usa el procesador.
      try {
        return _modelo = await FlutterEdgeAi.getActiveModel(
          defaults: _variante.runtimeDefaults,
          maxTokens: 6144,
          preferredBackend: PreferredBackend.gpu,
          supportImage: true,
          maxNumImages: 1,
        );
      } on Object {
        return _modelo = await FlutterEdgeAi.getActiveModel(
          defaults: _variante.runtimeDefaults,
          maxTokens: 6144,
          preferredBackend: PreferredBackend.cpu,
          supportImage: true,
          maxNumImages: 1,
        );
      }
    } on Object {
      if (_usarE2b) rethrow;
      // Retroceso automático: E4B no carga (memoria) → E2B.
      _usarE2b = true;
      _registrado = false;
      _error = 'Gemma 4 E4B no cabe en la memoria disponible; se prepara Gemma 4 E2B.';
      unawaited(instalar().drain<void>().catchError((_) {}));
      throw StateError(_error!);
    }
  }

  @override
  Future<void> precalentar() async {
    await _obtenerModelo();
    await _limpiarModelosAntiguos();
  }

  /// Cuando la app pasa a un modelo nuevo (más potente o actualizado), borra
  /// los archivos de modelos anteriores para no ocupar espacio.
  Future<void> _limpiarModelosAntiguos() async {
    try {
      final actual = (await _descarga(_variante)).destino;
      final dir = actual.parent;
      if (!await dir.exists()) return;
      await for (final e in dir.list()) {
        if (e is File && !e.path.startsWith(actual.path)) await e.delete();
      }
    } on Object {
      // Limpieza opcional.
    }
  }

  /// Una generación cada vez (el modelo es único en el dispositivo).
  Future<String> _enCola(Future<String> Function() tarea) {
    final r = _cola.then((_) => tarea());
    _cola = r.then((_) {}, onError: (_) {});
    return r;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion) => _enCola(() async {
        final s = await (await _obtenerModelo()).openSession(
            enableVisionModality: true, maxOutputTokens: 2048, temperature: 0.1);
        try {
          await s.addQueryChunk(
              Message.withImage(text: instruccion, imageBytes: imagen, isUser: true));
          return await s.getResponse();
        } finally {
          await s.close();
        }
      });

  @override
  Future<String> redactar(String instruccion) => _enCola(() async {
        final s = await (await _obtenerModelo())
            .openSession(maxOutputTokens: 1536, temperature: 0.1);
        try {
          await s.addQueryChunk(Message.text(text: instruccion, isUser: true));
          return await s.getResponse();
        } finally {
          await s.close();
        }
      });
}

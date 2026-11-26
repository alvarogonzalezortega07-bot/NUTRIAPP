import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import '../motor_analisis.dart';

MotorAnalisis crearMotorIa() => MotorGemma();

/// Gemma 4 en el dispositivo (LiteRT-LM). Usa E4B (3,66 GB) y, si no cabe
/// en memoria, pasa a E2B (2,59 GB). El modelo se descarga una sola vez del
/// repositorio oficial litert-community (Apache 2.0, sin token) y nunca se
/// incluye en el código ni en la APK.
class MotorGemma implements MotorAnalisis {
  static final _e4b = LiteRtLmModels.gemma4E4bIt.generic;
  static final _e2b = LiteRtLmModels.gemma4E2bIt.generic;

  bool _iniciado = false;
  bool _usarE2b = false;
  int? _progreso;
  String? _error;
  InferenceModel? _modelo;
  Future<void> _cola = Future.value();

  LiteRtLmVariant get _variante => _usarE2b ? _e2b : _e4b;
  String get _nombre => _usarE2b ? 'Gemma 4 E2B' : 'Gemma 4 E4B';
  double get _gb {
    final int? b = _variante.file.sizeBytes;
    return (b ?? 0) / 1e9;
  }

  Future<void> _iniciar() async {
    if (_iniciado) return;
    await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
    _iniciado = true;
    // Si E4B no está pero E2B sí (retroceso anterior), se usa E2B.
    if (!await _instalado(_e4b) && await _instalado(_e2b)) _usarE2b = true;
  }

  Future<bool> _instalado(LiteRtLmVariant v) async {
    final String? f = v.file.installFilename;
    return f != null && await FlutterEdgeAi.isModelInstalled(f);
  }

  @override
  Future<InfoIa> info() async {
    try {
      await _iniciar();
    } on Object catch (e) {
      return InfoIa(EstadoIa.error, detalle: 'No se pudo iniciar la IA local: $e');
    }
    if (_progreso != null) {
      return InfoIa(EstadoIa.descargando, modelo: _nombre, progreso: _progreso, tamanoGb: _gb);
    }
    if (await _instalado(_variante)) {
      return InfoIa(EstadoIa.lista, modelo: _nombre, tamanoGb: _gb);
    }
    return InfoIa(EstadoIa.noInstalada, modelo: _nombre, tamanoGb: _gb, detalle: _error);
  }

  @override
  Stream<int> instalar() {
    final c = StreamController<int>();
    () async {
      try {
        await _iniciar();
        _progreso = 0;
        await FlutterEdgeAi.installModelFromCatalog(_variante).withProgress((p) {
          _progreso = p;
          if (!c.isClosed) c.add(p);
        }).install();
        _error = null;
      } on Object catch (e) {
        _error = 'La descarga no se completó ($e). Vuelve a intentarlo con Wi-Fi.';
        if (!c.isClosed) c.addError(e);
      } finally {
        _progreso = null;
        await c.close();
      }
    }();
    return c.stream;
  }

  Future<InferenceModel> _obtenerModelo() async {
    final m = _modelo;
    if (m != null && !m.isClosed) return m;
    await _iniciar();
    try {
      // Activa el modelo ya descargado (no vuelve a descargarlo).
      await FlutterEdgeAi.installModelFromCatalog(_variante).install();
      return _modelo = await FlutterEdgeAi.getActiveModel(
        defaults: _variante.runtimeDefaults,
        maxTokens: 4096,
        supportImage: true,
        maxNumImages: 1,
      );
    } on Object {
      if (_usarE2b) rethrow;
      // Retroceso: E4B no carga (memoria) → E2B.
      _usarE2b = true;
      _error = 'Gemma 4 E4B no cabe en la memoria disponible; se usará Gemma 4 E2B.';
      throw StateError(_error!);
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
            enableVisionModality: true, maxOutputTokens: 1536, temperature: 0.2);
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
            .openSession(maxOutputTokens: 1536, temperature: 0.2);
        try {
          await s.addQueryChunk(Message.text(text: instruccion, isUser: true));
          return await s.getResponse();
        } finally {
          await s.close();
        }
      });
}

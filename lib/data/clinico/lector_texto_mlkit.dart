import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import '../../application/clinico/servicio_clinico.dart';

/// OCR ML Kit en el móvil. IA-38: la imagen clínica temporal va al
/// directorio privado de la app (no al temporal compartido), con nombre
/// aleatorio criptográfico, se sobrescribe con ceros y se borra; los
/// huérfanos de cierres anteriores se limpian al primer uso. Se devuelve
/// la confianza media y las líneas dudosas para forzar visión si hace
/// falta verificar valores críticos.
class LectorTextoMlKit implements LectorTextoConConfianza, LectorTextoCerrable {
  LectorTextoMlKit();

  TextRecognizer? _reconocedor;
  Future<Directory>? _dirEnCurso;

  /// IA2-14: directorio privado resuelto y limpiado una sola vez
  /// (antes: crear + listar en cada folio OCR).
  Future<Directory> _dirPrivado() => _dirEnCurso ??= () async {
        final base = await getApplicationSupportDirectory();
        final dir = Directory('${base.path}${Platform.pathSeparator}ocr_tmp');
        await dir.create(recursive: true);
        await for (final e in dir.list()) {
          if (e is File) await _borrarSeguro(e);
        }
        return dir;
      }();

  Future<void> _borrarSeguro(File f) async {
    try {
      final n = await f.length();
      if (n > 0) await f.writeAsBytes(Uint8List(n), flush: true);
    } on Object {
      // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
    }
    try {
      if (await f.exists()) await f.delete();
    } on Object {
      // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
    }
  }

  @override
  Future<String> leer(Uint8List imagen) async =>
      (await leerConConfianza(imagen)).texto;

  @override
  Future<ResultadoOcr> leerConConfianza(Uint8List imagen) async {
    final r = _reconocedor ??= TextRecognizer(
      script: TextRecognitionScript.latin,
    );
    final dir = await _dirPrivado();
    final aleatorio = Random.secure();
    final nombre =
        'ocr_${List.generate(16, (_) => aleatorio.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}.png';
    final f = File('${dir.path}${Platform.pathSeparator}$nombre');
    await f.writeAsBytes(imagen, flush: true);
    try {
      final t = await r.processImage(InputImage.fromFilePath(f.path));
      var suma = 0.0;
      var cuenta = 0;
      var dudosas = 0;
      for (final bloque in t.blocks) {
        for (final linea in bloque.lines) {
          final c = linea.confidence;
          if (c != null) {
            suma += c;
            cuenta++;
            // Línea con cifras y confianza baja: valor crítico dudoso.
            if (c < 0.70 && RegExp(r'\d').hasMatch(linea.text)) dudosas++;
          }
        }
      }
      return ResultadoOcr(
        t.text,
        confianza: cuenta == 0 ? null : suma / cuenta,
        lineasDudosas: dudosas,
      );
    } finally {
      await _borrarSeguro(f);
    }
  }

  @override
  Future<void> cerrar() async {
    final r = _reconocedor;
    _reconocedor = null;
    if (r != null) await r.close();
  }
}

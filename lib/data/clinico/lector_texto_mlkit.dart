import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import '../../application/clinico/servicio_clinico.dart';

/// Reconocimiento de texto de Google ML Kit en el propio móvil (sin
/// internet, alfabeto latino): lee un folio en milisegundos, para que Gemma
/// analice texto en lugar de imágenes.
class LectorTextoMlKit implements LectorTexto {
  LectorTextoMlKit();

  TextRecognizer? _reconocedor;
  int _n = 0;

  @override
  Future<String> leer(Uint8List imagen) async {
    final r = _reconocedor ??= TextRecognizer(
      script: TextRecognitionScript.latin,
    );
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}${Platform.pathSeparator}ocr_${_n++}.png');
    await f.writeAsBytes(imagen, flush: true);
    try {
      final t = await r.processImage(InputImage.fromFilePath(f.path));
      return t.text;
    } finally {
      if (await f.exists()) await f.delete();
    }
  }

  Future<void> cerrar() async {
    final r = _reconocedor;
    _reconocedor = null;
    if (r != null) await r.close();
  }
}

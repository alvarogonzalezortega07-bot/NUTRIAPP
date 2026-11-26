import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../application/copias/servicio_copias.dart';

/// Guardar/compartir la copia (Google Drive, Archivos, correo…) mediante la
/// hoja del sistema y elegirla para restaurar con el selector de archivos.
class CanalCopiasSistema implements CanalCopias {
  const CanalCopiasSistema();

  @override
  Future<void> exportar(Uint8List bytes, String nombreArchivo) async {
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'application/octet-stream')],
      fileNameOverrides: [nombreArchivo],
      subject: 'Copia de seguridad de NUTRIAPP',
    ));
  }

  @override
  Future<Uint8List?> importar() async {
    final f = await FilePicker.pickFile();
    return f == null ? null : await f.readAsBytes();
  }
}

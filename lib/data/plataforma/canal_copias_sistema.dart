import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

import '../../application/copias/servicio_copias.dart';

/// Guardar/compartir la copia (Google Drive, Archivos, correo…) mediante la
/// hoja del sistema y elegirla para restaurar con el selector de archivos.
class CanalCopiasSistema implements CanalCopias {
  const CanalCopiasSistema();

  @override
  Future<void> exportar(Uint8List bytes, String nombreArchivo) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/octet-stream')],
        fileNameOverrides: [nombreArchivo],
        subject: 'Copia de seguridad de NUTRIAPP',
      ),
    );
  }

  @override
  Future<Uint8List?> importar() async {
    // Sin filtro de tipo: Android no conoce la extensión .nutriapp.
    final f = await openFile();
    return f == null ? null : await f.readAsBytes();
  }
}

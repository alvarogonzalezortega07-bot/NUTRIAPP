import 'package:file_selector/file_selector.dart';

import '../../application/clinico/servicio_clinico.dart';

/// Selector del sistema: cualquier documento admitido, varios a la vez.
class SelectorDocumentosSistema implements SelectorDocumentos {
  const SelectorDocumentosSistema();

  static const _tipos = XTypeGroup(
    label: 'Documentos clínicos',
    extensions: [
      'pdf',
      'jpg',
      'jpeg',
      'png',
      'webp',
      'heic',
      'heif',
      'bmp',
      'gif',
      'txt',
      'csv',
      'md',
      'rtf',
      'docx',
      'odt',
    ],
    mimeTypes: [
      'application/pdf',
      'image/*',
      'text/*',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'application/vnd.oasis.opendocument.text',
      'application/rtf',
    ],
  );

  @override
  Future<List<ArchivoAdjunto>> elegir() async {
    final archivos = await openFiles(acceptedTypeGroups: const [_tipos]);
    return [
      for (final f in archivos) ArchivoAdjunto(f.name, await f.readAsBytes()),
    ];
  }
}

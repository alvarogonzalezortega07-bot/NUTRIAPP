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
    // IA-37: límites comprobados por tamaño declarado ANTES de cargar los
    // bytes en memoria.
    if (archivos.length > ServicioClinico.maxArchivosAdjuntos) {
      throw const FormatoNoCompatible(
        'Demasiados archivos a la vez. Adjúntalos en lotes más pequeños.',
      );
    }
    var total = 0;
    for (final f in archivos) {
      final longitud = await f.length();
      if (longitud > ServicioClinico.maxBytesAdjunto) {
        throw FormatoNoCompatible(
          '«${f.name}»: el archivo supera 80 MB. '
          'Reduce el tamaño o divide el documento.',
        );
      }
      total += longitud;
      if (total > ServicioClinico.maxBytesLoteAdjuntos) {
        throw const FormatoNoCompatible(
          'El lote supera 160 MB en total. Adjunta menos documentos.',
        );
      }
    }
    return [
      for (final f in archivos) ArchivoAdjunto(f.name, await f.readAsBytes()),
    ];
  }
}

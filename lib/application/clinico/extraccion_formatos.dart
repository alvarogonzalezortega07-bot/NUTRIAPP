/// Extracción determinista de texto, tablas y metadatos por formato.
/// Dart (archive/convert); sin Flutter. El conversor de sistema rasteriza
/// PDF e imágenes cuando no hay texto directo.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../domain/clinico/pipeline_documental.dart';

/// Límites anti-DoS del pipeline documental (IA-37). Por encima se rechaza
/// con error visible; nunca se trunca en silencio.
const maxPaginasDocumento = 500;
const maxCaracteresDocumento = 5000000;
const maxEntradasZip = 2000;
const maxBytesDescomprimidosZip = 128 * 1024 * 1024;
const maxBytesEntradaZip = 32 * 1024 * 1024;
const maxBytesStreamPdf = 16 * 1024 * 1024;
const maxBytesInfladoPdf = 32 * 1024 * 1024;
const maxBytesInfladoTotalPdf = 96 * 1024 * 1024;
const maxImagenesOffice = 50;

/// RA3-IA-13: salida de descompresión con tope duro. El tamaño
/// declarado en la cabecera ZIP puede mentir; el tope se aplica
/// DURANTE la descompresión, no tras materializar el contenido.
class _SalidaAcotada extends OutputMemoryStream {
  _SalidaAcotada(this.maximo);
  final int maximo;

  void _comprobar(int extra) {
    if (length + extra > maximo) {
      throw const _ExcedeTopeDescompresion();
    }
  }

  @override
  void reserve(int total) {
    if (total > maximo) throw const _ExcedeTopeDescompresion();
    super.reserve(total);
  }

  @override
  void writeByte(int value) {
    _comprobar(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _comprobar(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    // Sin atajo: byte a byte por el tope (las entradas Office son
    // XML/imágenes acotadas; el coste es asumible frente a un zip-bomb).
    while (!stream.isEOS) {
      writeByte(stream.readByte());
    }
  }
}

class _ExcedeTopeDescompresion implements Exception {
  const _ExcedeTopeDescompresion();
}

/// Contenido de una entrada ZIP descomprimido con tope duro, o null
/// si lo supera (RA3-IA-13). Nunca materializa más de [maximo] bytes.
Uint8List? contenidoZipAcotado(ArchiveFile entrada, int maximo) {
  final salida = _SalidaAcotada(maximo);
  try {
    entrada.writeContent(salida);
  } on _ExcedeTopeDescompresion {
    return null;
  }
  return Uint8List.fromList(salida.getBytes());
}

class ExtraccionFormato {
  const ExtraccionFormato({
    required this.paginas,
    required this.origen,
    this.error,
    this.protegido = false,
    this.vacio = false,
    this.rotacionGrados = 0,
    this.avisos = const [],
    this.imagenes = const [],
  });

  final List<String> paginas;
  final OrigenUnidad origen;
  final String? error;
  final bool protegido;
  final bool vacio;
  final int rotacionGrados;

  /// Contenido declarado no procesado o degradado (IA-35): nunca silencio.
  final List<String> avisos;

  /// Imágenes incrustadas (DOCX/ODT) para procesar como folios imagen.
  final List<Uint8List> imagenes;

  bool get ok => error == null && !protegido && !vacio && paginas.isNotEmpty;
}

const formatosSelector = {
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
};

String extensionDe(String nombre) =>
    nombre.contains('.') ? nombre.split('.').last.toLowerCase() : '';

/// Detecta el formato real por magia de bytes (no solo por extensión).
String? formatoPorMagia(Uint8List b) {
  if (b.length >= 5 &&
      b[0] == 0x25 &&
      b[1] == 0x50 &&
      b[2] == 0x44 &&
      b[3] == 0x46) {
    return 'pdf';
  }
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return 'jpg';
  }
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return 'png';
  }
  if (b.length >= 6 && b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) {
    return 'gif';
  }
  if (b.length >= 2 && b[0] == 0x42 && b[1] == 0x4D) return 'bmp';
  if (b.length >= 12 &&
      b[0] == 0x52 &&
      b[1] == 0x49 &&
      b[2] == 0x46 &&
      b[3] == 0x46 &&
      b[8] == 0x57 &&
      b[9] == 0x45 &&
      b[10] == 0x42 &&
      b[11] == 0x50) {
    return 'webp';
  }
  if (b.length >= 12) {
    final ftyp = String.fromCharCodes(b.sublist(4, 8));
    if (ftyp == 'ftyp') {
      final brand = String.fromCharCodes(b.sublist(8, 12)).toLowerCase();
      if (brand.contains('hei') ||
          brand.contains('mif') ||
          brand.contains('hev')) {
        return 'heic';
      }
    }
  }
  if (b.length >= 4 && b[0] == 0x50 && b[1] == 0x4B) return 'zip';
  if (b.length >= 5 &&
      utf8.decode(b.sublist(0, 5), allowMalformed: true).startsWith(r'{\rtf')) {
    return 'rtf';
  }
  return null;
}

ExtraccionFormato extraerTextoPlano(Uint8List bytes) {
  if (bytes.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El archivo está vacío.',
    );
  }
  final t = decodificarTexto(bytes).trim();
  if (t.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El archivo no contiene texto.',
    );
  }
  // RA3-IA-13: tope antes de paginar/materializar miles de folios.
  if (t.length > maxCaracteresDocumento) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.error,
      error: 'El documento contiene demasiado texto para analizarlo.',
    );
  }
  final paginas = paginarTexto(t);
  if (paginas.length > maxPaginasDocumento) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.error,
      error: 'El documento supera el máximo de folios. '
          'Divide el documento para analizarlo.',
    );
  }
  return ExtraccionFormato(
    paginas: paginas,
    origen: OrigenUnidad.textoDirecto,
  );
}

/// IA-35: UTF-8 (con o sin BOM), UTF-16 LE/BE con BOM y, si no es UTF-8
/// válido, Windows-1252 (lo habitual en informes españoles antiguos).
String decodificarTexto(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes.sublist(2), littleEndian: false);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return _windows1252(bytes);
  }
}

String _utf16(Uint8List bytes, {required bool littleEndian}) {
  final unidades = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    unidades.add(
      littleEndian
          ? bytes[i] | (bytes[i + 1] << 8)
          : (bytes[i] << 8) | bytes[i + 1],
    );
  }
  return String.fromCharCodes(unidades);
}

const _cp1252Altos = {
  0x80: 0x20AC,
  0x82: 0x201A,
  0x83: 0x0192,
  0x84: 0x201E,
  0x85: 0x2026,
  0x86: 0x2020,
  0x87: 0x2021,
  0x88: 0x02C6,
  0x89: 0x2030,
  0x8A: 0x0160,
  0x8B: 0x2039,
  0x8C: 0x0152,
  0x8E: 0x017D,
  0x91: 0x2018,
  0x92: 0x2019,
  0x93: 0x201C,
  0x94: 0x201D,
  0x95: 0x2022,
  0x96: 0x2013,
  0x97: 0x2014,
  0x98: 0x02DC,
  0x99: 0x2122,
  0x9A: 0x0161,
  0x9B: 0x203A,
  0x9C: 0x0153,
  0x9E: 0x017E,
  0x9F: 0x0178,
};

String _windows1252(List<int> bytes) => String.fromCharCodes([
      for (final b in bytes) _cp1252Altos[b] ?? b,
    ]);

ExtraccionFormato extraerRtf(Uint8List bytes) {
  if (bytes.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El archivo RTF está vacío.',
    );
  }
  final raw = latin1.decode(bytes, allowInvalid: true);
  if (!raw.trimLeft().startsWith(r'{\rtf')) {
    return extraerTextoPlano(bytes);
  }
  final t = rtfATexto(raw).trim();
  if (t.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El RTF no contiene texto legible.',
    );
  }
  if (t.length > maxCaracteresDocumento) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.error,
      error: 'El documento contiene demasiado texto para analizarlo.',
    );
  }
  final paginas = paginarTexto(t);
  if (paginas.length > maxPaginasDocumento) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.error,
      error: 'El documento supera el máximo de folios. '
          'Divide el documento para analizarlo.',
    );
  }
  return ExtraccionFormato(
    paginas: paginas,
    origen: OrigenUnidad.textoDirecto,
  );
}

/// Convierte RTF a texto: ignora destinos binarios y grupos de control.
String rtfATexto(String rtf) {
  final out = StringBuffer();
  var i = 0;
  var skip = 0;
  var saltarFallback = 1;
  while (i < rtf.length) {
    final c = rtf[i];
    if (c == '{') {
      // Destinos que no aportan texto clínico.
      final resto = rtf
          .substring(i, i + 20 > rtf.length ? rtf.length : i + 20)
          .toLowerCase();
      if (resto.startsWith(r'{\*\') ||
          resto.startsWith(r'{\fonttbl') ||
          resto.startsWith(r'{\colortbl') ||
          resto.startsWith(r'{\stylesheet') ||
          resto.startsWith(r'{\info') ||
          resto.startsWith(r'{\pict')) {
        skip++;
      }
      i++;
      continue;
    }
    if (c == '}') {
      if (skip > 0) skip--;
      i++;
      continue;
    }
    if (skip > 0) {
      i++;
      continue;
    }
    if (c == r'\') {
      if (i + 1 >= rtf.length) break;
      final n = rtf[i + 1];
      if (n == r"'" && i + 3 < rtf.length) {
        final hex = rtf.substring(i + 2, i + 4);
        final v = int.tryParse(hex, radix: 16);
        if (v != null) out.writeCharCode(_cp1252Altos[v] ?? v);
        i += 4;
        continue;
      }
      if (n == '\\' || n == '{' || n == '}') {
        out.write(n);
        i += 2;
        continue;
      }
      if (n == '\n' || n == '\r') {
        out.writeln();
        i += 2;
        continue;
      }
      var j = i + 1;
      while (j < rtf.length && RegExp(r'[a-zA-Z]').hasMatch(rtf[j])) {
        j++;
      }
      final palabra = rtf.substring(i + 1, j);
      int? numero;
      if (j < rtf.length &&
          (rtf[j] == '-' || RegExp(r'[0-9]').hasMatch(rtf[j]))) {
        final ini = j;
        j++;
        while (j < rtf.length && RegExp(r'[0-9]').hasMatch(rtf[j])) {
          j++;
        }
        numero = int.tryParse(rtf.substring(ini, j));
      }
      if (j < rtf.length && rtf[j] == ' ') j++;
      if (palabra == 'par' || palabra == 'line' || palabra == 'page') {
        out.writeln();
      }
      if (palabra == 'tab') out.write('\t');
      if (palabra == 'uc' && numero != null) saltarFallback = numero;
      if (palabra == 'u' && numero != null) {
        // IA-35: \uN es UTF-16 con signo; tras él van \uc caracteres de
        // reserva (normalmente «?») que no forman parte del texto.
        out.writeCharCode(numero < 0 ? numero + 65536 : numero);
        var quedan = saltarFallback;
        while (quedan > 0 && j < rtf.length) {
          if (rtf[j] == r'\' && j + 3 < rtf.length && rtf[j + 1] == r"'") {
            j += 4;
          } else {
            j++;
          }
          quedan--;
        }
      }
      i = j;
      continue;
    }
    out.write(c);
    i++;
  }
  return out.toString().replaceAll(RegExp(r'[ \t]+\n'), '\n');
}

ExtraccionFormato extraerDocx(Uint8List bytes) =>
    _extraerZipXml(bytes, 'word/document.xml', esDocx: true);

ExtraccionFormato extraerOdt(Uint8List bytes) =>
    _extraerZipXml(bytes, 'content.xml', esDocx: false);

ExtraccionFormato _extraerZipXml(
  Uint8List bytes,
  String ruta, {
  required bool esDocx,
}) {
  if (bytes.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El documento está vacío.',
    );
  }
  try {
    final zip = ZipDecoder().decodeBytes(bytes);
    if (zip.findFile('EncryptedPackage') != null) {
      return const ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.error,
        protegido: true,
        error: 'El documento está protegido con contraseña.',
      );
    }
    // IA-37: topes antes de descomprimir nada.
    if (zip.files.length > maxEntradasZip) {
      return const ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.error,
        error: 'El documento tiene demasiadas partes internas.',
      );
    }
    var totalDescomprimido = 0;
    for (final f in zip.files) {
      if (f.size > maxBytesEntradaZip) {
        return const ExtraccionFormato(
          paginas: [],
          origen: OrigenUnidad.error,
          error: 'Una parte del documento es demasiado grande.',
        );
      }
      totalDescomprimido += f.size;
      if (totalDescomprimido > maxBytesDescomprimidosZip) {
        return const ExtraccionFormato(
          paginas: [],
          origen: OrigenUnidad.error,
          error: 'El documento descomprimido supera el tamaño permitido.',
        );
      }
    }
    if (zip.findFile(ruta) == null) {
      return ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.error,
        error: 'El documento está vacío o dañado (falta $ruta).',
      );
    }
    // IA-35: todas las partes con texto, no solo el cuerpo principal.
    bool esParteTexto(String nombre) {
      final n = nombre.toLowerCase();
      if (esDocx) {
        return n == 'word/document.xml' ||
            RegExp(r'^word/(header|footer)\d*\.xml$').hasMatch(n) ||
            n == 'word/footnotes.xml' ||
            n == 'word/endnotes.xml' ||
            n == 'word/comments.xml';
      }
      return n == 'content.xml' || n == 'styles.xml';
    }

    bool esImagen(String nombre) {
      final n = nombre.toLowerCase();
      final enCarpeta =
          esDocx ? n.startsWith('word/media/') : n.startsWith('pictures/');
      return enCarpeta && RegExp(r'\.(png|jpe?g|gif|bmp|webp)$').hasMatch(n);
    }

    final partes = [
      for (final f in zip.files)
        if (f.isFile && esParteTexto(f.name)) f,
    ]..sort((a, b) {
        // Cuerpo primero; encabezados/notas/comentarios después, en orden.
        int orden(String n) => n.toLowerCase() == ruta ? 0 : 1;
        final c = orden(a.name).compareTo(orden(b.name));
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    final textos = <String>[];
    var totalReal = 0;
    for (final f in partes) {
      // IA2-13/RA-43 + RA3-IA-13: el tamaño declarado puede mentir;
      // se descomprime con tope duro durante la descompresión y se
      // acumula el total REAL, no el declarado.
      final contenido = contenidoZipAcotado(f, maxBytesEntradaZip);
      if (contenido == null) {
        return const ExtraccionFormato(
          paginas: [],
          origen: OrigenUnidad.error,
          error: 'Una parte del documento es demasiado grande.',
        );
      }
      totalReal += contenido.length;
      if (totalReal > maxBytesDescomprimidosZip) {
        return const ExtraccionFormato(
          paginas: [],
          origen: OrigenUnidad.error,
          error: 'El documento descomprimido supera el tamaño permitido.',
        );
      }
      final xml = utf8.decode(contenido, allowMalformed: true);
      final texto = xmlOfficeATexto(xml, esDocx: esDocx).trim();
      if (texto.isNotEmpty) textos.add(texto);
    }
    final imagenes = <Uint8List>[];
    final avisos = <String>[];
    for (final f in zip.files) {
      if (!f.isFile) continue;
      final n = f.name.toLowerCase();
      final enMedia =
          esDocx ? n.startsWith('word/media/') : n.startsWith('pictures/');
      if (!enMedia) continue;
      if (!esImagen(f.name)) {
        avisos.add(
          'Imagen incrustada no procesada por su formato: ${f.name}.',
        );
        continue;
      }
      if (imagenes.length >= maxImagenesOffice) {
        avisos.add(
          'El documento trae más de $maxImagenesOffice imágenes; '
          'las restantes no se procesaron.',
        );
        break;
      }
      final contenidoImagen = contenidoZipAcotado(f, maxBytesEntradaZip);
      if (contenidoImagen == null) {
        avisos.add(
          'Imagen incrustada no procesada por su tamaño: ${f.name}.',
        );
        continue;
      }
      totalReal += contenidoImagen.length;
      if (totalReal > maxBytesDescomprimidosZip) {
        avisos.add(
          'Imagen incrustada no procesada por el tamaño total: ${f.name}.',
        );
        continue;
      }
      imagenes.add(contenidoImagen);
    }
    final texto = textos.join('\n').trim();
    if (texto.isEmpty && imagenes.isEmpty) {
      return ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.vacio,
        vacio: true,
        error: 'El documento no contiene texto.',
        avisos: avisos,
      );
    }
    if (texto.length > maxCaracteresDocumento) {
      return const ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.error,
        error: 'El documento contiene demasiado texto para analizarlo.',
      );
    }
    return ExtraccionFormato(
      paginas: texto.isEmpty ? const [] : paginarTexto(texto),
      origen: OrigenUnidad.textoDirecto,
      avisos: avisos,
      imagenes: imagenes,
    );
  } on Object {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.error,
      error: 'No se pudo abrir el documento (¿está dañado?).',
    );
  }
}

/// Extrae párrafos y tablas (celdas separadas por tabulador).
String xmlOfficeATexto(String xml, {required bool esDocx}) {
  var t = xml;
  // RA-22: el texto BORRADO en control de cambios no es vigente. Se
  // elimina con su contenido antes de despojar etiquetas; si no, un
  // diagnóstico/alergia que el autor eliminó contaba como hallazgo.
  if (esDocx) {
    t = t.replaceAll(
      RegExp(r'<w:(del|moveFrom)\b[^>]*>.*?</w:\1>', dotAll: true),
      '',
    );
    t = t.replaceAll(
      RegExp(r'<w:del(Text|InstrText)\b[^>]*>.*?</w:del\1>', dotAll: true),
      '',
    );
  } else {
    t = t.replaceAll(
      RegExp(
        r'<text:(tracked-changes|changed-region|deletion)\b[^>]*>.*?</text:\1>',
        dotAll: true,
      ),
      '',
    );
  }
  if (esDocx) {
    t = t.replaceAll(RegExp(r'<w:br\s*/>'), '\n');
    t = t.replaceAll(RegExp(r'<w:tab\s*/>'), '\t');
    t = t.replaceAll(RegExp(r'</w:tr>'), '\n');
    t = t.replaceAll(RegExp(r'</w:tc>'), '\t');
    t = t.replaceAll(RegExp(r'</w:p>'), '\n');
  } else {
    t = t.replaceAll(RegExp(r'</table:table-row>'), '\n');
    t = t.replaceAll(RegExp(r'</table:table-cell>'), '\t');
    t = t.replaceAll(RegExp(r'<text:line-break\s*/>'), '\n');
    t = t.replaceAll(RegExp(r'<text:tab\s*/>'), '\t');
    t = t.replaceAll(RegExp(r'</text:p>'), '\n');
    t = t.replaceAll(RegExp(r'</text:h>'), '\n');
  }
  t = t.replaceAllMapped(
    RegExp(r'&#(x[0-9a-fA-F]+|\d+);'),
    (m) {
      final cuerpo = m.group(1)!;
      final v = cuerpo.startsWith('x')
          ? int.tryParse(cuerpo.substring(1), radix: 16)
          : int.tryParse(cuerpo);
      return v == null ? '' : String.fromCharCode(v);
    },
  );
  t = t
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
  return t;
}

/// Parte el texto en páginas lógicas sin truncar: respeta saltos de página
/// y, si no hay, bloques por debajo del tope de contexto.
List<String> paginarTexto(String texto, {int maximo = maxCaracteresFragmento}) {
  final limpio = texto.replaceAll('\r\n', '\n').trim();
  if (limpio.isEmpty) return const [];
  final porSalto = limpio.split(RegExp(r'\f|\n\s*---+\s*\n'));
  final paginas = <String>[];
  for (final bloque in porSalto) {
    if (bloque.trim().isEmpty) continue;
    paginas.addAll(fragmentarSinTruncar(bloque.trim(), maximo: maximo));
  }
  return paginas;
}

class ExtraccionPdf {
  const ExtraccionPdf({
    required this.paginasTexto,
    required this.total,
    this.protegido = false,
    this.error,
    this.paginasConImagen = const [],
    this.correspondenciaDemostrable = true,
    this.avisos = const [],
  });

  /// Texto directo por página (vacío si es un escaneo o no es fiable).
  final List<String> paginasTexto;
  final int total;
  final bool protegido;
  final String? error;

  /// Folios con imagen incrustada: aunque haya texto digital, la imagen
  /// también debe procesarse (IA-33).
  final List<bool> paginasConImagen;

  /// IA-32: solo es true si el árbol de páginas y los contenidos se han
  /// resuelto por referencias. Si no, hay que rasterizar folio a folio;
  /// nunca se asignan streams secuencialmente.
  final bool correspondenciaDemostrable;
  final List<String> avisos;

  bool get mixto =>
      paginasTexto.any((t) => t.trim().length >= 40) &&
      paginasTexto.any((t) => t.trim().length < 40);
}

class _ObjetoPdf {
  const _ObjetoPdf(this.diccionario, this.stream);
  final String diccionario;
  final Uint8List? stream;
}

/// Extrae texto digital de un PDF siguiendo su árbol de páginas (IA-32).
/// No rasteriza: si la correspondencia página↔texto no es demostrable
/// (object streams, filtros no soportados, fuentes sin ToUnicode fiables),
/// lo declara y el conversor rasteriza cada folio para OCR/visión.
ExtraccionPdf extraerPdfDigital(Uint8List bytes) {
  if (bytes.isEmpty) {
    return const ExtraccionPdf(
      paginasTexto: [],
      total: 0,
      error: 'El PDF está vacío.',
    );
  }
  final cabeza = latin1.decode(
    bytes.sublist(0, bytes.length < 8 ? bytes.length : 8),
    allowInvalid: true,
  );
  if (!cabeza.startsWith('%PDF')) {
    return const ExtraccionPdf(
      paginasTexto: [],
      total: 0,
      error: 'El archivo no es un PDF válido.',
    );
  }
  try {
    final objetos = _objetosPdf(bytes);
    final fueraDeStreams = objetos.values.map((o) => o.diccionario).join('\n');
    final cola = latin1.decode(
      bytes.sublist(bytes.length > 4096 ? bytes.length - 4096 : 0),
      allowInvalid: true,
    );
    if (RegExp(r'/Encrypt\b').hasMatch(fueraDeStreams) ||
        RegExp(r'/Encrypt\b').hasMatch(cola)) {
      return const ExtraccionPdf(
        paginasTexto: [],
        total: 0,
        protegido: true,
        error: 'El PDF está protegido con contraseña.',
      );
    }
    final paginas = _arbolPaginasPdf(objetos);
    if (paginas == null) {
      // Sin árbol resoluble no se inventa correspondencia: rasterizar.
      return const ExtraccionPdf(
        paginasTexto: [],
        total: 0,
        correspondenciaDemostrable: false,
        avisos: [
          'No se pudo demostrar la correspondencia página-texto del PDF; '
              'se rasteriza cada folio para OCR/visión (IA-32).',
        ],
      );
    }
    if (paginas.isEmpty) {
      return const ExtraccionPdf(
        paginasTexto: [],
        total: 0,
        error: 'El PDF no tiene páginas legibles.',
      );
    }
    if (paginas.length > maxPaginasDocumento) {
      return const ExtraccionPdf(
        paginasTexto: [],
        total: 0,
        error: 'El PDF supera el máximo de $maxPaginasDocumento folios. '
            'Divide el documento para analizarlo.',
      );
    }
    final textos = <String>[];
    final conImagen = <bool>[];
    final avisos = <String>[];
    var infladoTotal = 0;
    for (var i = 0; i < paginas.length; i++) {
      final (diccionario, recursosHeredados) = paginas[i];
      final recursos =
          _recursosPdf(objetos, diccionario) ?? recursosHeredados ?? '';
      final fuentes = _fuentesPdf(objetos, recursos);
      final buffer = StringBuffer();
      var fiable = true;
      var imagenRelevante = false;
      for (final ref in _referenciasContenidoPdf(diccionario)) {
        final objeto = objetos[ref];
        if (objeto?.stream == null) {
          fiable = false;
          continue;
        }
        // RA3-IA-13: presupuesto total aplicado durante la inflación.
        final datos = _inflarStreamPdf(
          objeto!,
          maximo: maxBytesInfladoTotalPdf - infladoTotal,
        );
        if (datos == null) {
          fiable = false;
          continue;
        }
        infladoTotal += datos.length;
        final (texto, ok) = _textoDeContenidoPdf(
          datos,
          fuentes,
          objetos: objetos,
          recursos: recursos,
        );
        if (!ok) fiable = false;
        buffer.writeln(texto);
        // RA3-IA-11/17: imagen relevante por ÁREA COLOCADA en el folio
        // (matriz cm + MediaBox), no por píxeles del XObject: un logo
        // de alta resolución colocado pequeño no rasteriza el folio.
        if (_contenidoConImagenRelevante(
            objetos, recursos, datos, diccionario)) {
          imagenRelevante = true;
        }
      }
      // RA3-IA-12: anotaciones visibles (FreeText, sello con apariencia)
      // también son contenido del folio.
      final (textoAnotaciones, anotacionesOk, hayAnotaciones) =
          _textoAnotacionesPdf(objetos, diccionario);
      if (textoAnotaciones.trim().isNotEmpty) {
        buffer.writeln(textoAnotaciones);
      }
      if (!anotacionesOk) fiable = false;
      conImagen.add(imagenRelevante || (hayAnotaciones && !anotacionesOk));
      final texto = buffer.toString().trim();
      if (!fiable) {
        // Texto no demostrable: folio a rasterizar, nunca texto dudoso.
        textos.add('');
        conImagen[i] = true;
        avisos.add(
          'Folio ${i + 1}: texto digital no fiable; se procesa como imagen.',
        );
      } else {
        textos.add(texto);
      }
    }
    return ExtraccionPdf(
      paginasTexto: textos,
      total: textos.length,
      paginasConImagen: conImagen,
      avisos: avisos,
    );
  } on Object {
    return const ExtraccionPdf(
      paginasTexto: [],
      total: 0,
      correspondenciaDemostrable: false,
      avisos: [
        'No se pudo leer la estructura del PDF; se rasteriza cada folio.',
      ],
    );
  }
}

Map<int, _ObjetoPdf> _objetosPdf(Uint8List bytes) {
  final raw = latin1.decode(bytes, allowInvalid: true);
  final objetos = <int, _ObjetoPdf>{};
  final re = RegExp(r'(\d+)\s+\d+\s+obj\b');
  var bytesStreams = 0;
  for (final m in re.allMatches(raw)) {
    // RA3-IA-13: topes de objetos/streams antes de copiar nada; por
    // encima, la correspondencia no es demostrable y se rasteriza.
    if (objetos.length > 30000) {
      throw const FormatException('demasiados objetos PDF');
    }
    final id = int.parse(m.group(1)!);
    final fin = raw.indexOf('endobj', m.end);
    if (fin < 0) continue;
    final cuerpo = raw.substring(m.end, fin);
    final iniStream = RegExp(r'stream\r?\n').firstMatch(cuerpo);
    if (iniStream == null) {
      objetos[id] = _ObjetoPdf(cuerpo, null);
      continue;
    }
    final diccionario = cuerpo.substring(0, iniStream.start);
    final desde = m.end + iniStream.end;
    final longitud = RegExp(r'/Length\s+(\d+)').firstMatch(diccionario);
    Uint8List datos;
    if (longitud != null) {
      final n = int.parse(longitud.group(1)!);
      final hasta = desde + n <= bytes.length ? desde + n : bytes.length;
      datos = bytes.sublist(desde, hasta);
    } else {
      final finStream = raw.indexOf('endstream', desde);
      if (finStream < 0) continue;
      var hasta = finStream;
      if (hasta > desde && bytes[hasta - 1] == 0x0A) hasta--;
      if (hasta > desde && bytes[hasta - 1] == 0x0D) hasta--;
      datos = bytes.sublist(desde, hasta);
    }
    bytesStreams += datos.length;
    if (bytesStreams > 128 * 1024 * 1024) {
      throw const FormatException('streams PDF demasiado grandes');
    }
    objetos[id] = _ObjetoPdf(diccionario, datos);
  }
  return objetos;
}

int? _referenciaPdf(String texto, String clave) {
  final m = RegExp('/$clave\\s+(\\d+)\\s+\\d+\\s+R').firstMatch(texto);
  return m == null ? null : int.parse(m.group(1)!);
}

/// Hojas del árbol /Pages en orden de lectura, con recursos heredados.
/// null si el árbol no es resoluble desde objetos planos.
List<(String, String?)>? _arbolPaginasPdf(Map<int, _ObjetoPdf> objetos) {
  int? raiz;
  for (final e in objetos.entries) {
    if (RegExp(r'/Type\s*/Catalog\b').hasMatch(e.value.diccionario)) {
      raiz = _referenciaPdf(e.value.diccionario, 'Pages');
      if (raiz != null) break;
    }
  }
  if (raiz == null) return null;
  final hojas = <(String, String?)>[];
  final visitados = <int>{};
  bool recorrer(int id, String? recursosHeredados, int profundidad) {
    if (profundidad > 32 || !visitados.add(id)) return false;
    final objeto = objetos[id];
    if (objeto == null) return false;
    final dict = objeto.diccionario;
    final recursos = _recursosPdf(objetos, dict) ?? recursosHeredados;
    if (RegExp(r'/Type\s*/Page(?!s)').hasMatch(dict)) {
      hojas.add((dict, recursosHeredados));
      return hojas.length <= maxPaginasDocumento;
    }
    final kids = RegExp(r'/Kids\s*\[(.*?)\]', dotAll: true).firstMatch(dict);
    if (kids == null) return false;
    for (final ref in RegExp(r'(\d+)\s+\d+\s+R').allMatches(kids.group(1)!)) {
      if (!recorrer(int.parse(ref.group(1)!), recursos, profundidad + 1)) {
        return false;
      }
    }
    return true;
  }

  if (!recorrer(raiz, null, 0)) return null;
  return hojas;
}

String? _recursosPdf(Map<int, _ObjetoPdf> objetos, String diccionario) {
  final ref = _referenciaPdf(diccionario, 'Resources');
  if (ref != null) return objetos[ref]?.diccionario;
  final ini = diccionario.indexOf('/Resources');
  if (ini < 0) return null;
  // Diccionario en línea: se toma hasta el cierre equilibrado.
  var i = diccionario.indexOf('<<', ini);
  if (i < 0) return null;
  var nivel = 0;
  final desde = i;
  while (i < diccionario.length - 1) {
    final par = diccionario.substring(i, i + 2);
    if (par == '<<') {
      nivel++;
      i += 2;
    } else if (par == '>>') {
      nivel--;
      i += 2;
      if (nivel == 0) return diccionario.substring(desde, i);
    } else {
      i++;
    }
  }
  return diccionario.substring(desde);
}

/// Mapa nombre -> objeto de los XObject declarados en [recursos].
Map<String, _ObjetoPdf> _xobjectsPdf(
  Map<int, _ObjetoPdf> objetos,
  String recursos,
) {
  final ini = recursos.indexOf('/XObject');
  if (ini < 0) return const {};
  final zona = recursos.substring(ini);
  return {
    for (final ref
        in RegExp(r'/([A-Za-z0-9_\-\.]+)\s+(\d+)\s+\d+\s+R').allMatches(zona))
      if (objetos[int.parse(ref.group(2)!)] != null)
        ref.group(1)!: objetos[int.parse(ref.group(2)!)]!,
  };
}

double _areaPaginaPdf(String diccionario) {
  final m = RegExp(
    r'/MediaBox\s*\[\s*([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s*\]',
  ).firstMatch(diccionario);
  if (m == null) return 595.0 * 842.0; // A4 por defecto
  final w = (double.parse(m.group(3)!) - double.parse(m.group(1)!)).abs();
  final h = (double.parse(m.group(4)!) - double.parse(m.group(2)!)).abs();
  return w > 0 && h > 0 ? w * h : 595.0 * 842.0;
}

/// RA3-IA-11/17: ¿el contenido coloca alguna imagen con área relevante
/// (>= 2 % del folio)? Se sigue la matriz `cm` vigente en cada `Do`.
/// Sin colocación demostrable se conserva el criterio conservador por
/// píxeles; una imagen declarada pero nunca colocada no cuenta.
bool _contenidoConImagenRelevante(
  Map<int, _ObjetoPdf> objetos,
  String recursos,
  Uint8List contenidoDatos,
  String diccionarioPagina,
) {
  final xobjects = _xobjectsPdf(objetos, recursos);
  if (xobjects.isEmpty) return false;
  final areaPagina = _areaPaginaPdf(diccionarioPagina);
  final contenido = latin1.decode(contenidoDatos, allowInvalid: true);
  // Tokens: números, nombres y operadores q/Q/cm/Do.
  final tokens = RegExp(r"/[A-Za-z0-9_\-\.]+|-?\d+(?:\.\d+)?|[A-Za-z']+")
      .allMatches(contenido)
      .map((m) => m.group(0)!)
      .toList();
  final pilaMatrices = <List<double>>[];
  var matriz = <double>[1, 0, 0, 1, 0, 0];
  final operandos = <String>[];
  for (final token in tokens) {
    if (token == 'q') {
      pilaMatrices.add(List.of(matriz));
      operandos.clear();
    } else if (token == 'Q') {
      if (pilaMatrices.isNotEmpty) matriz = pilaMatrices.removeLast();
      operandos.clear();
    } else if (token == 'cm') {
      final nums = operandos.map(double.tryParse).whereType<double>().toList();
      if (nums.length >= 6) matriz = nums.sublist(nums.length - 6);
      operandos.clear();
    } else if (token == 'Do') {
      final nombre = operandos.lastWhere(
        (o) => o.startsWith('/'),
        orElse: () => '',
      );
      operandos.clear();
      if (nombre.isEmpty) continue;
      final objeto = xobjects[nombre.substring(1)];
      if (objeto == null) continue;
      if (!RegExp(r'/Subtype\s*/Image\b').hasMatch(objeto.diccionario)) {
        continue;
      }
      final a = matriz[0], b = matriz[1], c = matriz[2], d = matriz[3];
      final anchoColocado = (a * a + b * b);
      final altoColocado = (c * c + d * d);
      // Área colocada en puntos² (determinante de la parte lineal).
      final areaColocada = (a * d - b * c).abs();
      if (areaColocada >= areaPagina * 0.02 &&
          anchoColocado >= 40 * 40 * 0.25 &&
          altoColocado >= 40 * 40 * 0.25) {
        return true;
      }
      if (areaColocada == 0) {
        // Colocación no demostrable: criterio conservador por píxeles.
        final w =
            RegExp(r'/Width\s+(\d+)').firstMatch(objeto.diccionario)?.group(1);
        final h =
            RegExp(r'/Height\s+(\d+)').firstMatch(objeto.diccionario)?.group(1);
        if (w == null || h == null) return true;
        final wi = int.parse(w), hi = int.parse(h);
        if (wi * hi >= 300000 && (wi < hi ? wi : hi) >= 250) return true;
      }
    } else if (RegExp(r'^-?\d').hasMatch(token) || token.startsWith('/')) {
      operandos.add(token);
    } else {
      operandos.clear();
    }
  }
  // Declarada pero nunca colocada: no es contenido visible del folio.
  return false;
}

/// RA3-IA-12: texto de anotaciones visibles del folio: /Contents y
/// apariencia /AP /N (con sus recursos). Devuelve (texto, fiable,
/// hayAnotaciones). Una anotación visible ilegible marca no fiable
/// para rasterizar, nunca se ignora en silencio.
(String, bool, bool) _textoAnotacionesPdf(
  Map<int, _ObjetoPdf> objetos,
  String diccionarioPagina,
) {
  final refs = <int>[];
  final unico = _referenciaPdf(diccionarioPagina, 'Annots');
  if (unico != null) {
    final lista = objetos[unico]?.diccionario ?? '';
    refs.addAll([
      for (final r in RegExp(r'(\d+)\s+\d+\s+R').allMatches(lista))
        int.parse(r.group(1)!),
    ]);
  } else {
    final lista = RegExp(r'/Annots\s*\[(.*?)\]', dotAll: true)
        .firstMatch(diccionarioPagina);
    if (lista != null) {
      refs.addAll([
        for (final r in RegExp(r'(\d+)\s+\d+\s+R').allMatches(lista.group(1)!))
          int.parse(r.group(1)!),
      ]);
    }
  }
  if (refs.isEmpty) return ('', true, false);
  final buffer = StringBuffer();
  var fiable = true;
  var visibles = 0;
  for (final ref in refs.take(100)) {
    final anotacion = objetos[ref];
    if (anotacion == null) continue;
    final dict = anotacion.diccionario;
    final subtipo =
        RegExp(r'/Subtype\s*/([A-Za-z]+)').firstMatch(dict)?.group(1);
    if (subtipo == 'Link' || subtipo == 'Popup' || subtipo == 'Widget') {
      continue;
    }
    visibles++;
    // /Contents literal o hexadecimal.
    final contenidoLiteral =
        RegExp(r'/Contents\s*\((.*?)\)', dotAll: true).firstMatch(dict);
    if (contenidoLiteral != null) {
      buffer.writeln(
        _windows1252([
          for (final c in contenidoLiteral.group(1)!.codeUnits) c & 0xFF,
        ]),
      );
    }
    // Apariencia /AP << /N ref >>.
    final apRef = RegExp(r'/AP\s*<<[^>]*?/N\s+(\d+)\s+\d+\s+R', dotAll: true)
        .firstMatch(dict);
    if (apRef != null) {
      final apariencia = objetos[int.parse(apRef.group(1)!)];
      if (apariencia?.stream == null) {
        fiable = false;
        continue;
      }
      final datos = _inflarStreamPdf(apariencia!);
      if (datos == null) {
        fiable = false;
        continue;
      }
      final recursosAp = _recursosPdf(objetos, apariencia.diccionario) ?? '';
      final (texto, ok) = _textoDeContenidoPdf(
        datos,
        _fuentesPdf(objetos, recursosAp),
        objetos: objetos,
        recursos: recursosAp,
      );
      if (!ok) fiable = false;
      buffer.writeln(texto);
    } else if (contenidoLiteral == null &&
        (subtipo == 'FreeText' || subtipo == 'Stamp' || subtipo == 'Square')) {
      // Visible pero sin texto ni apariencia legibles: rasterizar.
      fiable = false;
    }
  }
  return (buffer.toString(), fiable, visibles > 0);
}

List<int> _referenciasContenidoPdf(String diccionario) {
  final unico = _referenciaPdf(diccionario, 'Contents');
  if (unico != null) return [unico];
  final lista =
      RegExp(r'/Contents\s*\[(.*?)\]', dotAll: true).firstMatch(diccionario);
  if (lista == null) return const [];
  return [
    for (final ref in RegExp(r'(\d+)\s+\d+\s+R').allMatches(lista.group(1)!))
      int.parse(ref.group(1)!),
  ];
}

/// Infla un stream con topes (IA-37). null si el filtro no es FlateDecode
/// o se supera el tamaño: el folio se rasteriza, no se adivina.
Uint8List? _inflarStreamPdf(_ObjetoPdf objeto, {int? maximo}) {
  final datos = objeto.stream!;
  if (datos.length > maxBytesStreamPdf) return null;
  final tope = maximo == null || maximo > maxBytesInfladoPdf
      ? maxBytesInfladoPdf
      : maximo;
  if (tope <= 0) return null;
  if (!objeto.diccionario.contains('/FlateDecode')) {
    if (objeto.diccionario.contains('/Filter')) return null;
    return datos.length > tope ? null : datos;
  }
  try {
    // RA3-IA-13: el tope se aplica DURANTE la inflación
    // (maxOutputSize), no tras materializar el stream inflado.
    final inflado = const ZLibDecoder().decodeBytes(datos, maxOutputSize: tope);
    if (inflado.length > tope) return null;
    return Uint8List.fromList(inflado);
  } on Object {
    return null;
  }
}

class _FuentePdf {
  const _FuentePdf(this.mapaUnicode, this.bytesPorCodigo);
  final Map<int, String> mapaUnicode;
  final int bytesPorCodigo;
}

Map<String, _FuentePdf> _fuentesPdf(
  Map<int, _ObjetoPdf> objetos,
  String recursos,
) {
  final fuentes = <String, _FuentePdf>{};
  final ini = recursos.indexOf('/Font');
  if (ini < 0) return fuentes;
  final zona = recursos.substring(ini);
  for (final m
      in RegExp(r'/([A-Za-z0-9]+)\s+(\d+)\s+\d+\s+R').allMatches(zona)) {
    final objeto = objetos[int.parse(m.group(2)!)];
    if (objeto == null) continue;
    var mapa = const <int, String>{};
    var bytesPorCodigo = 1;
    final refUnicode = _referenciaPdf(objeto.diccionario, 'ToUnicode');
    final cmap = refUnicode == null ? null : objetos[refUnicode];
    if (cmap?.stream != null) {
      final datos = _inflarStreamPdf(cmap!);
      if (datos != null) {
        (mapa, bytesPorCodigo) = _parsearCMap(
          latin1.decode(datos, allowInvalid: true),
        );
      }
    }
    fuentes[m.group(1)!] = _FuentePdf(mapa, bytesPorCodigo);
  }
  return fuentes;
}

(Map<int, String>, int) _parsearCMap(String cmap) {
  final mapa = <int, String>{};
  var bytesPorCodigo = 1;
  final espacio = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>')
      .firstMatch(cmap.split('begincodespacerange').last);
  if (cmap.contains('begincodespacerange') && espacio != null) {
    bytesPorCodigo = espacio.group(1)!.length ~/ 2;
    if (bytesPorCodigo < 1) bytesPorCodigo = 1;
    if (bytesPorCodigo > 2) bytesPorCodigo = 2;
  }
  String destino(String hex) {
    final unidades = <int>[];
    for (var i = 0; i + 4 <= hex.length; i += 4) {
      unidades.add(int.parse(hex.substring(i, i + 4), radix: 16));
    }
    return String.fromCharCodes(unidades);
  }

  for (final m in RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>')
      .allMatches(cmap.split('beginbfchar').skip(1).join())) {
    mapa[int.parse(m.group(1)!, radix: 16)] = destino(m.group(2)!);
  }
  final rangos = cmap.split('beginbfrange').skip(1).join();
  for (final m in RegExp(
    r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>',
  ).allMatches(rangos)) {
    final desde = int.parse(m.group(1)!, radix: 16);
    final hasta = int.parse(m.group(2)!, radix: 16);
    final base = int.parse(m.group(3)!, radix: 16);
    if (hasta - desde > 4096) continue;
    for (var c = desde; c <= hasta; c++) {
      mapa[c] = String.fromCharCode(base + (c - desde));
    }
  }
  return (mapa, bytesPorCodigo);
}

(String, bool) _decodificarCadenaPdf(
  List<int> bytes,
  _FuentePdf? fuente,
) {
  if (fuente != null && fuente.mapaUnicode.isNotEmpty) {
    final out = StringBuffer();
    var fiable = true;
    final paso = fuente.bytesPorCodigo;
    for (var i = 0; i + paso <= bytes.length; i += paso) {
      var codigo = 0;
      for (var k = 0; k < paso; k++) {
        codigo = (codigo << 8) | bytes[i + k];
      }
      final texto = fuente.mapaUnicode[codigo];
      if (texto == null) {
        fiable = false;
      } else {
        out.write(texto);
      }
    }
    return (out.toString(), fiable);
  }
  // Sin ToUnicode: WinAnsi/Windows-1252. Si abundan bytes de control, la
  // codificación es otra (p. ej. CID sin mapa) y el texto no es fiable.
  var controles = 0;
  for (final b in bytes) {
    if (b < 0x09 || (b > 0x0D && b < 0x20)) controles++;
  }
  final fiable = bytes.isEmpty || controles / bytes.length < 0.05;
  return (_windows1252(bytes), fiable);
}

/// Texto de un stream de contenido: Tj, TJ, ', " y saltos Td/TD/T*/ET.
/// RA3-IA-12: sigue Form XObject (`Do`) recursivamente con los
/// recursos del formulario; un formulario ilegible marca no fiable.
(String, bool) _textoDeContenidoPdf(
  Uint8List datos,
  Map<String, _FuentePdf> fuentes, {
  Map<int, _ObjetoPdf> objetos = const {},
  String recursos = '',
  int profundidad = 0,
  Set<int>? visitados,
}) {
  final contenido = latin1.decode(datos, allowInvalid: true);
  final out = StringBuffer();
  var fiable = true;
  _FuentePdf? fuenteActual;
  final operandos = <Object>[];
  var i = 0;
  List<int> bytesLiteral(String literal) {
    final bytes = <int>[];
    var k = 0;
    while (k < literal.length) {
      final c = literal[k];
      if (c == r'\' && k + 1 < literal.length) {
        final n = literal[k + 1];
        const escapes = {'n': 10, 'r': 13, 't': 9, 'b': 8, 'f': 12};
        if (escapes.containsKey(n)) {
          bytes.add(escapes[n]!);
          k += 2;
        } else if (RegExp(r'[0-7]').hasMatch(n)) {
          var j = k + 1;
          while (j < literal.length &&
              j < k + 4 &&
              RegExp(r'[0-7]').hasMatch(literal[j])) {
            j++;
          }
          bytes.add(int.parse(literal.substring(k + 1, j), radix: 8) & 0xFF);
          k = j;
        } else {
          bytes.add(n.codeUnitAt(0) & 0xFF);
          k += 2;
        }
      } else {
        bytes.add(c.codeUnitAt(0) & 0xFF);
        k++;
      }
    }
    return bytes;
  }

  void emitir(List<int> bytes) {
    final (texto, ok) = _decodificarCadenaPdf(bytes, fuenteActual);
    if (!ok) fiable = false;
    out.write(texto);
  }

  while (i < contenido.length) {
    final c = contenido[i];
    if (c == '%') {
      final fin = contenido.indexOf('\n', i);
      i = fin < 0 ? contenido.length : fin + 1;
      continue;
    }
    if (c == '(') {
      var nivel = 1;
      var j = i + 1;
      while (j < contenido.length && nivel > 0) {
        if (contenido[j] == r'\') {
          j += 2;
          continue;
        }
        if (contenido[j] == '(') nivel++;
        if (contenido[j] == ')') nivel--;
        j++;
      }
      operandos.add(bytesLiteral(contenido.substring(i + 1, j - 1)));
      i = j;
      continue;
    }
    if (c == '<' && i + 1 < contenido.length && contenido[i + 1] != '<') {
      final fin = contenido.indexOf('>', i);
      if (fin < 0) break;
      final hex =
          contenido.substring(i + 1, fin).replaceAll(RegExp(r'\s+'), '');
      final completo = hex.length.isOdd ? '${hex}0' : hex;
      final bytes = <int>[];
      for (var k = 0; k + 2 <= completo.length; k += 2) {
        bytes.add(int.tryParse(completo.substring(k, k + 2), radix: 16) ?? 0);
      }
      operandos.add(bytes);
      i = fin + 1;
      continue;
    }
    if (c == '[') {
      final fin = contenido.indexOf(']', i);
      if (fin < 0) break;
      operandos.add(contenido.substring(i, fin + 1));
      i = fin + 1;
      continue;
    }
    if (c == '/') {
      final nombre = RegExp(r'^/[A-Za-z0-9_\-\.]+').firstMatch(
        contenido.substring(i),
      );
      if (nombre != null) {
        operandos.add(nombre.group(0)!);
        i += nombre.group(0)!.length;
        continue;
      }
    }
    final token = RegExp(r'^[^\s\[\]<>()/%]+').firstMatch(
      contenido.substring(i),
    );
    if (token == null) {
      i++;
      continue;
    }
    final palabra = token.group(0)!;
    i += palabra.length;
    if (palabra.startsWith('/')) {
      operandos.add(palabra);
      continue;
    }
    final numero = double.tryParse(palabra);
    if (numero != null) {
      operandos.add(numero);
      continue;
    }
    // Operador: consume los operandos acumulados.
    switch (palabra) {
      case 'Tf':
        final nombre = operandos.whereType<String>().lastOrNull;
        if (nombre != null) fuenteActual = fuentes[nombre.substring(1)];
      case 'Tj' || "'" || '"':
        final cadena = operandos.whereType<List<int>>().lastOrNull;
        if (cadena != null) emitir(cadena);
        if (palabra != 'Tj') out.writeln();
      case 'TJ':
        final arreglo = operandos.whereType<String>().lastOrNull;
        if (arreglo != null) {
          for (final m in RegExp(
            r'\((?:\\.|[^\\)])*\)|<([0-9A-Fa-f\s]+)>|(-?\d+(?:\.\d+)?)',
          ).allMatches(arreglo)) {
            final pieza = m.group(0)!;
            if (pieza.startsWith('(')) {
              emitir(bytesLiteral(pieza.substring(1, pieza.length - 1)));
            } else if (pieza.startsWith('<')) {
              final hex = (m.group(1) ?? '').replaceAll(RegExp(r'\s+'), '');
              final completo = hex.length.isOdd ? '${hex}0' : hex;
              emitir([
                for (var k = 0; k + 2 <= completo.length; k += 2)
                  int.tryParse(completo.substring(k, k + 2), radix: 16) ?? 0,
              ]);
            } else {
              final ajuste = double.tryParse(pieza) ?? 0;
              if (ajuste < -250) out.write(' ');
            }
          }
        }
        out.writeln();
      case 'Td' || 'TD' || 'T*' || 'ET':
        out.writeln();
      case 'Do':
        final nombre = operandos.whereType<String>().lastOrNull;
        if (nombre != null && objetos.isNotEmpty) {
          final objeto = _xobjectsPdf(objetos, recursos)[nombre.substring(1)];
          if (objeto == null) {
            fiable = false;
          } else if (RegExp(r'/Subtype\s*/Form\b')
              .hasMatch(objeto.diccionario)) {
            final vistos = visitados ?? <int>{};
            if (profundidad >= 3 || !vistos.add(objeto.hashCode)) {
              fiable = false;
            } else if (objeto.stream == null) {
              fiable = false;
            } else {
              final datosForm = _inflarStreamPdf(objeto);
              if (datosForm == null) {
                fiable = false;
              } else {
                final recursosForm =
                    _recursosPdf(objetos, objeto.diccionario) ?? recursos;
                final (textoForm, okForm) = _textoDeContenidoPdf(
                  datosForm,
                  {...fuentes, ..._fuentesPdf(objetos, recursosForm)},
                  objetos: objetos,
                  recursos: recursosForm,
                  profundidad: profundidad + 1,
                  visitados: vistos,
                );
                if (!okForm) fiable = false;
                out.writeln(textoForm);
              }
            }
          }
          // Image XObject: sin texto; su relevancia la decide el área.
        }
    }
    operandos.clear();
  }
  return (out.toString(), fiable);
}

/// Orientación EXIF de un JPEG (1–8). 1 = normal.
int orientacionJpeg(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return 1;
  var i = 2;
  while (i + 4 < bytes.length) {
    if (bytes[i] != 0xFF) break;
    final marker = bytes[i + 1];
    final len = (bytes[i + 2] << 8) | bytes[i + 3];
    if (marker == 0xE1 && i + 4 + 6 < bytes.length) {
      final start = i + 4;
      if (bytes[start] == 0x45 && bytes[start + 1] == 0x78) {
        return _orientacionExif(bytes, start);
      }
    }
    if (marker == 0xDA) break;
    i += 2 + len;
  }
  return 1;
}

int _orientacionExif(Uint8List b, int start) {
  try {
    final tiff = start + 6;
    final le = b[tiff] == 0x49;
    int u16(int o) => le ? b[o] | (b[o + 1] << 8) : (b[o] << 8) | b[o + 1];
    int u32(int o) => le
        ? b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)
        : (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
    final ifd = tiff + u32(tiff + 4);
    final n = u16(ifd);
    for (var e = 0; e < n; e++) {
      final off = ifd + 2 + e * 12;
      if (u16(off) == 0x0112) return u16(off + 8);
    }
  } on Object {
    return 1;
  }
  return 1;
}

int gradosDeOrientacion(int orientacion) => switch (orientacion) {
      3 => 180,
      6 => 90,
      8 => 270,
      _ => 0,
    };

ExtraccionFormato extraerPorNombre(String nombre, Uint8List bytes) {
  if (bytes.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El archivo está vacío.',
    );
  }
  final ext = extensionDe(nombre);
  final magia = formatoPorMagia(bytes);
  final fmt = magia == 'zip' ? (ext == 'odt' ? 'odt' : 'docx') : (magia ?? ext);
  switch (fmt) {
    case 'txt' || 'csv' || 'md':
      return extraerTextoPlano(bytes);
    case 'rtf':
      return extraerRtf(bytes);
    case 'docx':
      return extraerDocx(bytes);
    case 'odt':
      return extraerOdt(bytes);
    case 'pdf':
      final pdf = extraerPdfDigital(bytes);
      if (pdf.protegido) {
        return ExtraccionFormato(
          paginas: [],
          origen: OrigenUnidad.error,
          protegido: true,
          error: pdf.error,
        );
      }
      if (pdf.error != null && pdf.total == 0) {
        return ExtraccionFormato(
          paginas: [],
          origen: OrigenUnidad.error,
          error: pdf.error,
        );
      }
      return ExtraccionFormato(
        paginas: pdf.paginasTexto,
        origen: pdf.paginasTexto.any((t) => t.trim().isEmpty) ||
                pdf.paginasConImagen.any((c) => c)
            ? OrigenUnidad.mixto
            : OrigenUnidad.textoDirecto,
        avisos: pdf.avisos,
      );
    case 'jpg' ||
          'jpeg' ||
          'png' ||
          'webp' ||
          'bmp' ||
          'gif' ||
          'heic' ||
          'heif':
      return ExtraccionFormato(
        paginas: const [''],
        origen: OrigenUnidad.imagen,
        rotacionGrados: (fmt == 'jpg' || fmt == 'jpeg')
            ? gradosDeOrientacion(orientacionJpeg(bytes))
            : 0,
      );
    default:
      return ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.error,
        error: 'El formato .$ext no es compatible.',
      );
  }
}

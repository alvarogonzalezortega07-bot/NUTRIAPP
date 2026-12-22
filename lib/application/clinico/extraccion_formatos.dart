/// Extracción determinista de texto, tablas y metadatos por formato.
/// Dart (archive/convert); sin Flutter. El conversor de sistema rasteriza
/// PDF e imágenes cuando no hay texto directo.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../domain/clinico/pipeline_documental.dart';

class ExtraccionFormato {
  const ExtraccionFormato({
    required this.paginas,
    required this.origen,
    this.error,
    this.protegido = false,
    this.vacio = false,
    this.rotacionGrados = 0,
  });

  final List<String> paginas;
  final OrigenUnidad origen;
  final String? error;
  final bool protegido;
  final bool vacio;
  final int rotacionGrados;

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
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF)
    return 'jpg';
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return 'png';
  }
  if (b.length >= 6 && b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46)
    return 'gif';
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
  final t = utf8.decode(bytes, allowMalformed: true).trim();
  if (t.isEmpty) {
    return const ExtraccionFormato(
      paginas: [],
      origen: OrigenUnidad.vacio,
      vacio: true,
      error: 'El archivo no contiene texto.',
    );
  }
  return ExtraccionFormato(
    paginas: paginarTexto(t),
    origen: OrigenUnidad.textoDirecto,
  );
}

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
  return ExtraccionFormato(
    paginas: paginarTexto(t),
    origen: OrigenUnidad.textoDirecto,
  );
}

/// Convierte RTF a texto: ignora destinos binarios y grupos de control.
String rtfATexto(String rtf) {
  final out = StringBuffer();
  var i = 0;
  var skip = 0;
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
        if (v != null) out.writeCharCode(v);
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
      if (j < rtf.length &&
          (rtf[j] == '-' || RegExp(r'[0-9]').hasMatch(rtf[j]))) {
        j++;
        while (j < rtf.length && RegExp(r'[0-9]').hasMatch(rtf[j])) {
          j++;
        }
      }
      if (j < rtf.length && rtf[j] == ' ') j++;
      if (palabra == 'par' || palabra == 'line' || palabra == 'page')
        out.writeln();
      if (palabra == 'tab') out.write('\t');
      if (palabra == 'u') {
        // \uN?  already consumed number; the fallback char follows.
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
    final f = zip.findFile(ruta);
    if (f == null) {
      return ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.error,
        error: 'El documento está vacío o dañado (falta $ruta).',
      );
    }
    final xml = utf8.decode(
      List<int>.from(f.content as List),
      allowMalformed: true,
    );
    final texto = xmlOfficeATexto(xml, esDocx: esDocx).trim();
    if (texto.isEmpty) {
      return const ExtraccionFormato(
        paginas: [],
        origen: OrigenUnidad.vacio,
        vacio: true,
        error: 'El documento no contiene texto.',
      );
    }
    return ExtraccionFormato(
      paginas: paginarTexto(texto),
      origen: OrigenUnidad.textoDirecto,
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
  if (esDocx) {
    t = t.replaceAll(RegExp(r'</w:tr>'), '\n');
    t = t.replaceAll(RegExp(r'</w:tc>'), '\t');
    t = t.replaceAll(RegExp(r'</w:p>'), '\n');
  } else {
    t = t.replaceAll(RegExp(r'</table:table-row>'), '\n');
    t = t.replaceAll(RegExp(r'</table:table-cell>'), '\t');
    t = t.replaceAll(RegExp(r'</text:p>'), '\n');
    t = t.replaceAll(RegExp(r'</text:h>'), '\n');
  }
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
  });

  /// Texto directo por página (vacío si es un escaneo).
  final List<String> paginasTexto;
  final int total;
  final bool protegido;
  final String? error;

  bool get mixto =>
      paginasTexto.any((t) => t.trim().length >= 40) &&
      paginasTexto.any((t) => t.trim().length < 40);
}

/// Extrae texto digital de un PDF y detecta cifrado. No rasteriza.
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
  final raw = latin1.decode(bytes, allowInvalid: true);
  if (RegExp(r'/Encrypt\b').hasMatch(raw)) {
    return const ExtraccionPdf(
      paginasTexto: [],
      total: 0,
      protegido: true,
      error: 'El PDF está protegido con contraseña.',
    );
  }
  try {
    final paginas = _paginasPdf(raw, bytes);
    if (paginas.isEmpty) {
      return const ExtraccionPdf(
        paginasTexto: [],
        total: 0,
        error: 'El PDF no tiene páginas legibles.',
      );
    }
    return ExtraccionPdf(paginasTexto: paginas, total: paginas.length);
  } on Object {
    return const ExtraccionPdf(
      paginasTexto: [],
      total: 0,
      error: 'No se pudo leer el PDF (¿está dañado?).',
    );
  }
}

List<String> _paginasPdf(String raw, Uint8List bytes) {
  // Cuenta objetos /Type /Page (no /Pages).
  final pageObjs = RegExp(r'/Type\s*/Page(?!s)').allMatches(raw).length;
  final streams = _streamsPdf(bytes);
  final textos = <String>[];
  for (final s in streams) {
    final t = _textoDeContenidoPdf(s);
    if (t.trim().isNotEmpty) textos.add(t.trim());
  }
  if (pageObjs <= 0 && textos.isEmpty) return const [];
  final total = pageObjs > 0 ? pageObjs : textos.length;
  if (textos.length == total) return textos;
  if (textos.isEmpty) return List.filled(total, '');
  // Reparte el texto extraído en orden; las páginas sin texto quedan vacías
  // (escaneo) y se contabilizan igual.
  final out = List<String>.filled(total, '');
  for (var i = 0; i < textos.length && i < total; i++) {
    out[i] = textos[i];
  }
  return out;
}

List<String> _streamsPdf(Uint8List bytes) {
  final raw = latin1.decode(bytes, allowInvalid: true);
  final out = <String>[];
  final re = RegExp(r'stream\r?\n');
  var i = 0;
  while (true) {
    final m = re.firstMatch(raw.substring(i));
    if (m == null) break;
    final start = i + m.end;
    final end = raw.indexOf('endstream', start);
    if (end < 0) break;
    var data = bytes.sublist(start, end);
    // Quita EOL final típico antes de endstream.
    if (data.isNotEmpty && data.last == 0x0A)
      data = data.sublist(0, data.length - 1);
    if (data.isNotEmpty && data.last == 0x0D)
      data = data.sublist(0, data.length - 1);
    final dictStart = raw.lastIndexOf('<<', i + m.start);
    final dict = dictStart >= 0 ? raw.substring(dictStart, i + m.start) : '';
    try {
      if (dict.contains('/FlateDecode')) {
        data = Uint8List.fromList(const ZLibDecoder().decodeBytes(data));
      }
      out.add(latin1.decode(data, allowInvalid: true));
    } on Object {
      // Stream no inflable: se omite; la página se marcará para OCR.
    }
    i = end + 9;
  }
  return out;
}

String _textoDeContenidoPdf(String contenido) {
  final out = StringBuffer();
  // (texto) Tj
  for (final m in RegExp(r'\((?:\\.|[^\\)])*\)\s*Tj').allMatches(contenido)) {
    out.writeln(_desescaparPdf(m.group(0)!));
  }
  // [(a)(b)] TJ
  for (final m in RegExp(
    r'\[(.*?)\]\s*TJ',
    dotAll: true,
  ).allMatches(contenido)) {
    final inner = m.group(1)!;
    final partes = RegExp(r'\((?:\\.|[^\\)])*\)').allMatches(inner);
    out.writeln(partes.map((p) => _desescaparPdf(p.group(0)!)).join());
  }
  return out.toString();
}

String _desescaparPdf(String literal) {
  var s = literal;
  final tj = s.lastIndexOf(')');
  final ini = s.indexOf('(');
  if (ini >= 0 && tj > ini) s = s.substring(ini + 1, tj);
  return s
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\r', '\r')
      .replaceAll(r'\t', '\t')
      .replaceAll(r'\(', '(')
      .replaceAll(r'\)', ')')
      .replaceAll(r'\\', r'\');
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
        origen: pdf.paginasTexto.any((t) => t.trim().isEmpty)
            ? OrigenUnidad.mixto
            : OrigenUnidad.textoDirecto,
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

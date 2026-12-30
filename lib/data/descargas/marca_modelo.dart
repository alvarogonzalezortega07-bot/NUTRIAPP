/// Marca de modelo verificado: SHA-256 + tamaño + mtime.
///
/// El formato legado (solo la huella en una línea) se sigue aceptando para no
/// re-hashear ni redescargar un modelo ya comprobado en el dispositivo.
class MarcaModelo {
  const MarcaModelo({
    required this.sha256,
    this.tamano,
    this.mtimeMs,
  });

  final String sha256;
  final int? tamano;
  final int? mtimeMs;

  bool get esLegado => tamano == null && mtimeMs == null;

  String serializar() {
    if (tamano == null || mtimeMs == null) return sha256;
    return '$sha256|$tamano|$mtimeMs';
  }

  static MarcaModelo? parsear(String texto) {
    final t = texto.trim();
    if (t.isEmpty) return null;
    final partes = t.split('|');
    if (partes.length == 1) {
      return MarcaModelo(sha256: partes[0].toLowerCase());
    }
    if (partes.length != 3) return null;
    final tam = int.tryParse(partes[1]);
    final mtime = int.tryParse(partes[2]);
    if (tam == null || mtime == null) return null;
    return MarcaModelo(
      sha256: partes[0].toLowerCase(),
      tamano: tam,
      mtimeMs: mtime,
    );
  }

  /// Coincide con el archivo actual sin re-hashear: misma huella esperada,
  /// mismo tamaño y, si la marca guarda mtime, el mismo mtime.
  bool coincideSinRehash({
    required String shaEsperado,
    required int tamanoArchivo,
    required int mtimeArchivoMs,
  }) {
    // IA-07: la marca legada (sin tamaño/mtime) nunca basta: un archivo
    // modificado del mismo tamaño pasaría. Se re-hashea una vez y se migra.
    if (esLegado) return false;
    if (sha256 != shaEsperado.toLowerCase()) return false;
    if (tamano != null && tamano != tamanoArchivo) return false;
    if (mtimeMs != null && mtimeMs != mtimeArchivoMs) return false;
    return true;
  }

  /// El archivo cambió de tamaño o de fecha: hay que volver a calcular SHA-256.
  bool requiereRehash({
    required int tamanoArchivo,
    required int mtimeArchivoMs,
  }) {
    if (esLegado) return true; // IA-07
    if (tamano != null && tamano != tamanoArchivo) return true;
    if (mtimeMs != null && mtimeMs != mtimeArchivoMs) return true;
    return false;
  }
}

/// RA3-IA-15: huella ya calculada de un archivo concreto
/// (ruta|tamaño|mtime). Dos especificaciones candidatas sobre el mismo
/// archivo, o consultas repetidas tras un fallo de verificación, no
/// re-hashean 3,66 GB: la huella del archivo es una sola.
class CacheHuellaModelo {
  static final _huellas = <String, String>{};

  static String _clave(String ruta, int tamano, int mtimeMs) =>
      '$ruta|$tamano|$mtimeMs';

  static String? obtener(String ruta, int tamano, int mtimeMs) =>
      _huellas[_clave(ruta, tamano, mtimeMs)];

  static void guardar(String ruta, int tamano, int mtimeMs, String huella) {
    // Acotada: solo interesan los archivos de modelo vigentes.
    if (_huellas.length > 8) _huellas.clear();
    _huellas[_clave(ruta, tamano, mtimeMs)] = huella;
  }
}

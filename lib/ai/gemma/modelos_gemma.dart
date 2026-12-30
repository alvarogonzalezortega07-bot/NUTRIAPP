/// Especificación fija de los modelos Gemma que usa NUTRIAPP.
///
/// Se fija aquí (repositorio, revisión exacta, huella SHA-256 y tamaño) y no
/// se toma del catálogo del paquete `flutter_edge_ai_litertlm`, que cambia a
/// menudo: si una versión nueva del paquete apuntase a otra revisión, cada
/// actualización de la app volvería a descargar 3,7 GB. Con la especificación
/// fija, el modelo se descarga una sola vez por versión del modelo y
/// dispositivo, y solo se cambia cuando NUTRIAPP lo decide.
library;

class EspecModelo {
  const EspecModelo({
    required this.nombre,
    required this.repositorio,
    required this.revision,
    required this.archivo,
    required this.sha256,
    required this.tamano,
  });

  final String nombre;
  final String repositorio;
  final String revision;
  final String archivo;
  final String sha256;
  final int tamano;

  /// Descarga por HTTPS desde el repositorio oficial (sin cuenta ni clave).
  String get url =>
      'https://huggingface.co/$repositorio/resolve/$revision/$archivo';

  double get gb => tamano / 1e9;

  @override
  bool operator ==(Object other) =>
      other is EspecModelo &&
      other.sha256 == sha256 &&
      other.tamano == tamano &&
      other.archivo == archivo;

  @override
  int get hashCode => Object.hash(sha256, tamano, archivo);
}

/// Gemma 4 E4B (instrucciones), formato LiteRT-LM, licencia Apache 2.0.
const gemma4E4b = EspecModelo(
  nombre: 'Gemma 4 E4B',
  repositorio: 'litert-community/gemma-4-E4B-it-litert-lm',
  revision: '2eee7ac325f20eb8c9ac1d0e972f7c84663062da',
  archivo: 'gemma-4-E4B-it.litertlm',
  sha256: '0b2a8980ce155fd97673d8e820b4d29d9c7d99b8fa6806f425d969b145bd52e0',
  tamano: 3659530240,
);

/// Gemma 4 E2B: retroceso solo si E4B no cabe en la memoria del dispositivo.
const gemma4E2b = EspecModelo(
  nombre: 'Gemma 4 E2B',
  repositorio: 'litert-community/gemma-4-E2B-it-litert-lm',
  revision: 'b3ca0d2f076785a8f4b2219ddbd2bdb99954eae1',
  archivo: 'gemma-4-E2B-it.litertlm',
  sha256: '181938105e0eefd105961417e8da75903eacda102c4fce9ce90f50b97139a63c',
  tamano: 2588147712,
);

/// Candidatos aceptados para una variante: primero el fijado y después el
/// del catálogo con el que pudo descargarse una versión anterior de la app
/// (si coincide en archivo pero no en huella). Así un modelo ya verificado en
/// el dispositivo se sigue usando y no se vuelve a descargar.
/// IA-06: un candidato del catálogo solo vale como especificación ACTIVA
/// completa (repositorio, revisión, huella SHA-256 de 64 hex y tamaño > 0).
/// Si se acepta, tamaño/progreso/clave salen de él, nunca mezclados con el
/// fijado; si está incompleto se descarta y manda el fijado.
bool especCompleta(EspecModelo m) =>
    m.nombre.isNotEmpty &&
    m.repositorio.contains('/') &&
    m.revision.length >= 7 &&
    RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(m.sha256) &&
    m.tamano > 0 &&
    m.archivo.isNotEmpty;

List<EspecModelo> candidatos(EspecModelo fijado, EspecModelo? catalogo) => [
      fijado,
      if (catalogo != null &&
          catalogo != fijado &&
          catalogo.archivo == fijado.archivo &&
          especCompleta(catalogo))
        catalogo,
    ];

/// IA2-09/RA-45: clave de la marca «comprobada». No incluye el backend:
/// antes se guardaba con el backend real (CPU en dispositivos sin GPU)
/// pero al arrancar se comparaba contra GPU, así que el humo se repetía
/// en cada arranque en esos dispositivos. Se aceptan marcas legadas
/// `sha|tamano|backend|runtime` con el mismo runtime.
String claveComprobacionModelo({
  required String sha256,
  required int tamano,
  required String runtime,
}) =>
    '$sha256|$tamano|$runtime';

bool claveComprobacionValida(
  String guardada, {
  required String sha256,
  required int tamano,
  required String runtime,
}) {
  final partes = guardada.trim().split('|');
  if (partes.length < 3) return false;
  if (partes[0] != sha256 || partes[1] != '$tamano') return false;
  // Formato actual: sha|tamano|runtime. Legado: sha|tamano|backend|runtime.
  return partes.last == runtime;
}

/// Espacio libre que hace falta para descargar lo que queda (con un margen
/// de 300 MB para el sistema y la verificación).
int espacioNecesario(EspecModelo m, int yaDescargado) =>
    (m.tamano - yaDescargado).clamp(0, m.tamano) + 300 * 1024 * 1024;

/// Número de fallos de carga de E4B en sesiones distintas tras los que se
/// pasa a E2B (un fallo aislado, p. ej. por memoria ocupada en ese momento,
/// no basta para descartar E4B).
const fallosParaRetroceso = 2;

/// RA3-IA-14: un intento de carga huérfano solo cuenta como fallo de
/// E4B si era de la especificación vigente. Un intento registrado sin
/// modelo listo ya no se crea (el motor comprueba `listo()` antes de
/// registrar), y uno de otra especificación no penaliza a la actual.
bool intentoE4bCuentaComoFallo(
    String contenidoIntento, Set<String> shasValidos) {
  final sha = contenidoIntento.split('|').elementAtOrNull(1);
  return sha == null || shasValidos.contains(sha);
}

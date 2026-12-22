import '../../ai/motor_analisis.dart';
import '../../ai/presupuesto_tokens.dart';

/// Comentarios ya redactados por la IA (cifrados en el dispositivo), para no
/// repetir el trabajo cada vez que se abre un apartado.
abstract interface class CacheAsistente {
  Future<String?> leer(String clave);
  Future<void> guardar(String clave, String texto);
}

class CacheAsistenteMemoria implements CacheAsistente {
  final Map<String, String> datos = {};
  @override
  Future<String?> leer(String clave) async => datos[clave];
  @override
  Future<void> guardar(String clave, String texto) async =>
      datos[clave] = texto;
}

/// Asistente Gemma común a toda la app: explica en lenguaje cercano lo que
/// el motor ya ha calculado y validado (dieta, suplementos, evolución,
/// alimentos…). Nunca calcula ni decide: solo redacta.
class ServicioAsistente {
  ServicioAsistente({required this.ia, required this.cache});

  final MotorAnalisis ia;
  final CacheAsistente cache;
  final Map<String, Future<String?>> _enCurso = {};
  final VentanaConversacion _ventana = VentanaConversacion();

  Future<String?> enCache(String clave) => cache.leer(clave);

  /// Devuelve el comentario (de la caché o recién redactado). null si la IA
  /// aún no está lista o no puede responder: la pantalla no muestra nada.
  Future<String?> comentar(String clave, String instruccion) {
    final previo = _enCurso[clave];
    if (previo != null) return previo;
    final f = _redactar(clave, instruccion);
    _enCurso[clave] = f;
    return f.whenComplete(() => _enCurso.remove(clave));
  }

  Future<String?> _redactar(String clave, String instruccion) async {
    final c = await cache.leer(clave);
    if (c != null) return c;
    try {
      if (!(await ia.info()).listaParaInferir) return null;
      final acotada = ajustarPromptAlPresupuesto(
        instruccion,
        salida: tokensSalidaRedaccion,
        historial: _ventana.tokensAcumulados,
      );
      _ventana.anadir(acotada);
      await ia.reiniciarSesion();
      final t = (await ia.redactar(acotada)).trim();
      if (t.isEmpty || t.startsWith('{')) return null;
      await cache.guardar(clave, t);
      return t;
    } on Object {
      return null;
    }
  }
}

/// Reglas comunes a todos los comentarios.
const reglasComentario =
    'Responde en español, en 2 a 4 frases, con tono cercano y '
    'motivador. Usa SOLO los datos que te doy (ya validados por el motor '
    'nutricional): no inventes cifras, no diagnostiques y no des dosis de '
    'medicamentos. Puedes usar 1 o 2 emojis.';

/// Huella corta y estable de un texto (para claves de caché).
String huella(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16);
}

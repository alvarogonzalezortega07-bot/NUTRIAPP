import 'dart:convert';

import 'package:cryptography/dart.dart';

import '../../ai/motor_analisis.dart';
import '../../ai/presupuesto_tokens.dart';
import '../../ai/validacion_narrativa.dart';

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

  /// IA-25: versión de prompt/validador incluida en la clave de caché; al
  /// cambiarla, los comentarios antiguos no se reutilizan.
  static const versionCache = 'ia25-2026.12.1';

  final MotorAnalisis ia;
  final CacheAsistente cache;
  final Map<String, Future<String?>> _enCurso = {};

  Future<String?> enCache(String clave, String instruccion) async {
    String modelo;
    try {
      modelo = (await ia.info()).modelo;
    } on Object {
      modelo = 'sin-modelo';
    }
    return cache.leer(_claveEfectiva(clave, instruccion, modelo));
  }

  /// Clave versionada con huella fuerte: versión + modelo + instrucción.
  String _claveEfectiva(String clave, String instruccion, String modelo) =>
      huella('$versionCache|$modelo|$clave|$instruccion');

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
    // Una sola consulta de estado: modelo para la clave y disponibilidad.
    InfoIa? info;
    try {
      info = await ia.info();
    } on Object {
      info = null;
    }
    final efectiva =
        _claveEfectiva(clave, instruccion, info?.modelo ?? 'sin-modelo');
    final c = await cache.leer(efectiva);
    // IA-25: ni siquiera la caché se muestra sin validar el grounding.
    if (c != null && narrativaValida(c, fuente: instruccion)) return c;
    try {
      if (!(info?.listaParaInferir ?? false)) return null;
      // IA-24: cada redactar abre sesión nueva sin historial; no se
      // descuentan tokens de prompts anteriores que no se envían.
      final acotada = ajustarPromptAlPresupuesto(
        instruccion,
        salida: CasoUsoIa.redaccion.tokensSalida,
      );
      // IA-17: sesión local a la tarea, sin reinicio externo.
      final t = (await ia.redactar(
        acotada,
        casoUso: CasoUsoIa.redaccion,
      ))
          .trim();
      // IA2-17/RA-30: validar contra el prompt acotado que el modelo
      // vio de verdad, no contra la instrucción completa.
      if (!narrativaValida(t, fuente: acotada)) return null;
      await cache.guardar(efectiva, t);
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

/// IA-25: huella fuerte SHA-256 de un texto (para claves de caché).
/// Sustituye al FNV-1a de 32 bits, con colisiones plausibles entre datos
/// clínicos distintos.
String huella(String s) => const DartSha256()
    .hashSync(utf8.encode(s))
    .bytes
    .map((x) => x.toRadixString(16).padLeft(2, '0'))
    .join();

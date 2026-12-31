import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

import 'descarga_verificada.dart';
import 'marca_modelo.dart';

/// Descarga del modelo hecha por Android en un servicio en primer plano
/// (DescargaModelo.kt): sigue con la app cerrada o la pantalla apagada, por
/// Wi-Fi o datos, reanuda tras cortes y verifica la huella SHA-256. Esta
/// clase solo la pide y sigue su progreso. Usa la misma ruta y la misma
/// marca «.ok» que [DescargaVerificada].
///
/// IA-01: la pausa del usuario es persistente en Android; [ejecutar] no la
/// levanta (solo [reanudar] explícito) y termina con error de pausa en vez
/// de esperar en bucle ocupando el ciclo del agente.
class DescargaModeloAndroid implements Descarga {
  DescargaModeloAndroid({
    required this.url,
    required this.destino,
    required this.tamano,
    required this.sha256,
    this.limiteSinProgreso = const Duration(minutes: 10),
    this.intervaloSondeo = const Duration(seconds: 1),
  });

  /// RA-24: si el estado nativo no cambia (bytes/verificando/servicio)
  /// durante este tiempo, el servicio murió sin marcar terminal: error
  /// recuperable en vez de sondear para siempre.
  final Duration limiteSinProgreso;
  final Duration intervaloSondeo;

  static const canal = MethodChannel('nutriapp/modelo');
  static const _trazaE2e = bool.fromEnvironment('NUTRIAPP_E2E_MODELO');

  static void _logE2e(String evento) {
    if (_trazaE2e) debugPrint('NUTRIAPP_E2E_MODELO: AndroidChannel $evento');
  }

  final String url;
  final int tamano;
  final String sha256;

  @override
  final File destino;

  Future<bool>? _listoEnCurso; // IA-04

  /// PERF-IA-03: single-flight GLOBAL por destino+huella. El motor crea
  /// instancias nuevas en cada consulta; sin esto, varias info()
  /// concurrentes podían hashear 3,66 GB en paralelo.
  static final _listoGlobal = <String, Future<bool>>{};
  static final _listoConfirmado = <String>{};
  File get _marca => File('${destino.path}.ok');

  /// Último error informado por Android (sin conexión, etc.).
  static String? ultimoError;

  /// Código del último incidente: «sin_conexion», «sin_espacio» o
  /// «verificacion» (null si no hay incidencias).
  static String? codigo;

  /// Android está comprobando la huella SHA-256 del archivo completo.
  static bool verificando = false;

  /// El usuario pausó la descarga; el archivo parcial se conserva.
  static bool pausada = false;

  static int bytesActuales = 0;
  static int? bytesTotales;

  @override
  Future<bool> listo() async {
    final clave = '${destino.path}|$sha256|$tamano';
    if (_listoConfirmado.contains(clave)) {
      // RA3-IA-15: confirmado en sesión, pero si el archivo desapareció
      // o cambió de tamaño ya no está listo (antes: true para siempre).
      try {
        if (await destino.length() == tamano) return true;
      } on Object {
        // Cae a la comprobación completa.
      }
      _listoConfirmado.remove(clave);
    }
    return _listoEnCurso ??= _listoGlobal
        .putIfAbsent(
          clave,
          () => _listoUnaVez().then((ok) {
            if (ok) _listoConfirmado.add(clave);
            return ok;
          }).whenComplete(() {
            final _ = _listoGlobal.remove(clave);
          }),
        )
        .whenComplete(() => _listoEnCurso = null);
  }

  Future<bool> _listoUnaVez() async {
    if (!await destino.exists() || await destino.length() != tamano) {
      return false;
    }
    if (!await _marca.exists()) return false;
    final marca = MarcaModelo.parsear(await _marca.readAsString());
    if (marca == null || marca.sha256 != sha256.toLowerCase()) return false;
    final mtime = (await destino.lastModified()).millisecondsSinceEpoch;
    if (marca.coincideSinRehash(
      shaEsperado: sha256,
      tamanoArchivo: tamano,
      mtimeArchivoMs: mtime,
    )) {
      return true;
    }
    if (!marca.requiereRehash(tamanoArchivo: tamano, mtimeArchivoMs: mtime)) {
      return false;
    }
    return _revalidar();
  }

  Future<bool> _revalidar() async {
    if (!await destino.exists() || await destino.length() != tamano) {
      return false;
    }
    final ruta = destino.path;
    final mtimePrevio = (await destino.lastModified()).millisecondsSinceEpoch;
    final huellaCacheada = CacheHuellaModelo.obtener(ruta, tamano, mtimePrevio);
    final String huella = huellaCacheada ??
        await Isolate.run<String>(() async {
          final sink = Sha256().newHashSink();
          await for (final b in File(ruta).openRead()) {
            sink.add(b);
          }
          sink.close();
          final h = await sink.hash();
          return h.bytes.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
        });
    CacheHuellaModelo.guardar(ruta, tamano, mtimePrevio, huella);
    if (huella != sha256) {
      if (await _marca.exists()) await _marca.delete();
      return false;
    }
    final mtime = (await destino.lastModified()).millisecondsSinceEpoch;
    await _marca.writeAsString(
      MarcaModelo(sha256: sha256, tamano: tamano, mtimeMs: mtime).serializar(),
      flush: true,
    );
    return true;
  }

  Future<Map<Object?, Object?>> _estado() async =>
      await canal.invokeMapMethod<Object?, Object?>('estado') ?? const {};

  Future<Map<Object?, Object?>?> _estadoSeguro() async {
    try {
      return await _estado();
    } on Object {
      return null;
    }
  }

  /// Estado persistente del servicio para reconstruir el progreso al volver
  /// de segundo plano o tras recrearse el proceso Flutter. No inicia trabajos.
  static Future<
      ({
        int? progreso,
        String? error,
        String? codigo,
        bool verificando,
        bool pausada,
        int bytes,
        int tamano,
        Duration? restante,
        bool datosMoviles,
      })?> estadoActual(int tamanoEsperado) async {
    try {
      final e =
          await canal.invokeMapMethod<Object?, Object?>('estado') ?? const {};
      if (e['listo'] == true) return null;
      ultimoError = e['error'] as String?;
      codigo = e['codigo'] as String?;
      verificando = e['verificando'] == true;
      pausada = e['pausada'] == true;
      final total = (e['tamano'] as num?)?.toInt() ?? tamanoEsperado;
      final bytes = (e['bytes'] as num?)?.toInt() ?? 0;
      bytesActuales = bytes;
      bytesTotales = total;
      if (e['solicitada'] != true && !pausada) {
        return ultimoError == null
            ? null
            : (
                progreso: null,
                error: ultimoError,
                codigo: codigo,
                verificando: verificando,
                pausada: pausada,
                bytes: bytes,
                tamano: total,
                restante: _restanteDe(e),
                datosMoviles: e['datosMoviles'] == true,
              );
      }
      final pct = total > 0 ? (bytes * 100 ~/ total).clamp(0, 99) : 0;
      return (
        progreso: pct,
        error: ultimoError,
        codigo: codigo,
        verificando: verificando,
        pausada: pausada,
        bytes: bytes,
        tamano: total,
        restante: _restanteDe(e),
        datosMoviles: e['datosMoviles'] == true,
      );
    } on Object {
      return null;
    }
  }

  static Duration? _restanteDe(Map<Object?, Object?> e) {
    final seg = (e['restanteSeg'] as num?)?.toInt() ?? -1;
    return seg > 0 ? Duration(seconds: seg) : null;
  }

  static Future<void> pausar() async {
    try {
      await canal.invokeMethod<void>('pausar');
      pausada = true;
    } on Object {
      // Plataforma sin canal nativo.
    }
  }

  static Future<void> reanudar() async {
    try {
      await canal.invokeMethod<void>('reanudar');
      pausada = false;
    } on Object {
      // Plataforma sin canal nativo.
    }
  }

  @override
  Future<int> descargado() async {
    _logE2e('comprobacion listo previa a leer bytes parciales');
    if (await listo()) return tamano;
    final parte = File('${destino.path}.parte');
    final existe = await parte.exists();
    _logE2e('archivo parcial existe=$existe');
    return existe ? await parte.length() : 0;
  }

  @override
  Future<void> ejecutar(void Function(int porcentaje) progreso) async {
    if (await listo()) {
      progreso(100);
      return;
    }
    // IA-01: si la pausa persistida sigue activa no se invoca «iniciar»,
    // que antes la limpiaba y reanudaba la descarga tras reiniciar la app.
    final previo = await _estadoSeguro();
    if (previo != null && previo['pausada'] == true) {
      pausada = true;
      codigo = 'pausada';
      ultimoError = 'Descarga en pausa. Los bytes ya recibidos se conservan.';
      throw StateError(ultimoError!);
    }
    _logE2e('creacion de directorio destino');
    await destino.parent.create(recursive: true);
    _logE2e('invocando MethodChannel iniciar');
    await canal.invokeMethod<void>('iniciar', {
      'url': url,
      'destino': destino.path,
      'tamano': tamano,
      'sha256': sha256,
    });
    _logE2e('MethodChannel iniciar respondio');
    var ultimo = -1;
    // RA-24: latido de progreso.
    var ultimoLatido = DateTime.now();
    String? firmaEstado;
    while (true) {
      final e = await _estado();
      if (ultimo < 0) _logE2e('primer estado nativo recibido');
      if (e['listo'] == true || await listo()) {
        ultimoError = null;
        codigo = null;
        verificando = false;
        progreso(100);
        return;
      }
      ultimoError = e['error'] as String?;
      codigo = e['codigo'] as String?;
      verificando = e['verificando'] == true;
      pausada = e['pausada'] == true;
      if (pausada) {
        codigo = 'pausada';
        ultimoError = 'Descarga en pausa. Los bytes ya recibidos se conservan.';
        throw StateError(ultimoError!);
      }
      if (e['codigo'] == 'sin_espacio' || e['codigo'] == 'sin_conexion') {
        throw StateError(
          ultimoError ??
              'La descarga se reanudará sola cuando haya red y espacio.',
        );
      }
      if (e['terminal'] == true || e['falloFinal'] == true) {
        final mensaje =
            ultimoError ?? 'La descarga se detuvo. Se reintentará sola.';
        throw StateError(mensaje);
      }
      final b = (e['bytes'] as num?)?.toInt() ?? 0;
      final firma =
          '$b|${e['verificando']}|${e['solicitada']}|${e['codigo']}|${e['error']}';
      if (firma != firmaEstado) {
        firmaEstado = firma;
        ultimoLatido = DateTime.now();
      } else if (DateTime.now().difference(ultimoLatido) > limiteSinProgreso) {
        codigo = 'sin_progreso';
        ultimoError =
            'La descarga no avanza y el servicio no responde. Se reintentará sola.';
        throw StateError(ultimoError!);
      }
      bytesActuales = b;
      bytesTotales = tamano;
      final pct = (b * 100 ~/ tamano).clamp(0, 99);
      if (pct != ultimo) {
        ultimo = pct;
        progreso(pct);
      }
      await Future<void>.delayed(intervaloSondeo);
    }
  }
}

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'descarga_verificada.dart';

/// Descarga del modelo con el gestor de descargas de Android
/// (DescargaModelo.kt): continúa con la app cerrada, en segundo plano o tras
/// reiniciar, y verifica la huella SHA-256 al terminar. Esta clase solo la
/// pide y sigue su progreso.
class DescargaModeloAndroid implements Descarga {
  DescargaModeloAndroid({
    required this.url,
    required this.nombre,
    required this.tamano,
    required this.sha256,
    required String carpeta,
  }) : destino = File('$carpeta${Platform.pathSeparator}$nombre');

  static const canal = MethodChannel('nutriapp/modelo');

  final String url;
  final String nombre;
  final int tamano;
  final String sha256;

  @override
  final File destino;

  File get _marca => File('${destino.path}.ok');

  @override
  Future<bool> listo() async =>
      await destino.exists() &&
      await destino.length() == tamano &&
      await _marca.exists() &&
      (await _marca.readAsString()).trim() == sha256;

  Future<Map<Object?, Object?>> _estado() async =>
      await canal.invokeMapMethod<Object?, Object?>('estado') ?? const {};

  @override
  Future<int> descargado() async {
    if (await listo()) return tamano;
    final pct = (await _estado())['porcentaje'] as int? ?? 0;
    return tamano * pct ~/ 100;
  }

  @override
  Future<void> ejecutar(void Function(int porcentaje) progreso) async {
    if (await listo()) {
      progreso(100);
      return;
    }
    await canal.invokeMethod<String>('iniciar', {
      'url': url,
      'nombre': nombre,
      'tamano': tamano,
      'sha256': sha256,
    });
    var ultimo = -1;
    while (true) {
      final e = await _estado();
      if (e['listo'] == true || await listo()) {
        progreso(100);
        return;
      }
      final pct = e['porcentaje'] as int? ?? 0;
      if (pct != ultimo) {
        ultimo = pct;
        progreso(pct);
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  /// Carpeta privada (Android/data) donde Android guarda el modelo.
  static Future<String?> carpeta() async {
    try {
      return await canal.invokeMethod<String>('carpeta');
    } on Object {
      return null;
    }
  }
}

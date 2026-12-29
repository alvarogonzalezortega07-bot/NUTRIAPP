import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../application/actualizacion/servicio_actualizacion.dart';

/// Manifiesto público de la última versión (solo la APK, nunca el código).
const urlActualizaciones = String.fromEnvironment(
  'NUTRIAPP_ACTUALIZACIONES',
  defaultValue: 'https://github.com/alvarogonzalezortega07-bot/'
      'NUTRIAPP-actualizaciones/releases/latest/download/version.json',
);

class FuenteActualizacionesWeb implements FuenteActualizaciones {
  const FuenteActualizacionesWeb([this.url = urlActualizaciones]);
  final String url;

  @override
  Future<VersionDisponible?> ultima() async {
    try {
      final r = await http.get(Uri.parse(url), headers: {
        'User-Agent': 'NUTRIAPP'
      }).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return null;
      // QA-12: manifiesto con cota (hoy <1 KiB); más es sospechoso.
      if (r.bodyBytes.length > 64 * 1024) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map
          ? VersionDisponible.deJson(j.cast<String, Object?>())
          : null;
    } on Object {
      return null;
    }
  }
}

/// Actualización nativa de Android (Actualizador.kt): comprueba, descarga,
/// verifica e instala por sí misma, también con la app cerrada.
class InstaladorApkAndroid implements InstaladorApk {
  const InstaladorApkAndroid();

  static const _canal = MethodChannel('nutriapp/actualizador');

  @override
  bool get nativo => true;

  @override
  Future<void> comprobarNativo() => _canal.invokeMethod<void>('comprobar');

  @override
  Future<bool> permisoConcedido() async =>
      await _canal.invokeMethod<bool>('permiso') ?? false;

  @override
  Future<void> pedirPermiso() => _canal.invokeMethod<void>('pedirPermiso');

  @override
  Future<bool> silenciosa() async => true;

  @override
  Future<String> descargar(VersionDisponible v, void Function(int) progreso) =>
      throw UnsupportedError('La descarga la hace Android (Actualizador.kt)');

  @override
  Future<void> instalar(String ruta) async {}

  @override
  Future<String?> diagnostico() => _canal.invokeMethod<String>('diagnostico');

  @override
  Future<Map<String, Object?>?> estadoNativo() async {
    final r = await _canal.invokeMapMethod<String, Object?>(
      'estadoActualizacion',
    );
    return r;
  }

  @override
  Future<void> instalarAhoraNativo() =>
      _canal.invokeMethod<void>('instalarAhora');
}

/// Web y pruebas: nunca se actualiza sola.
class InstaladorApkNulo implements InstaladorApk {
  const InstaladorApkNulo();
  @override
  bool get nativo => false;
  @override
  Future<void> comprobarNativo() async {}
  @override
  Future<bool> permisoConcedido() async => false;
  @override
  Future<void> pedirPermiso() async {}
  @override
  Future<bool> silenciosa() async => false;
  @override
  Future<String> descargar(VersionDisponible v, void Function(int) progreso) =>
      throw UnsupportedError('Sin actualizaciones en esta plataforma');
  @override
  Future<void> instalar(String ruta) async {}
  @override
  Future<String?> diagnostico() async => null;
  @override
  Future<Map<String, Object?>?> estadoNativo() async => null;
  @override
  Future<void> instalarAhoraNativo() async {}
}

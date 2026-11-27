import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../application/actualizacion/servicio_actualizacion.dart';
import '../descargas/descarga_verificada.dart';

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
      final r = await http
          .get(Uri.parse(url), headers: {'User-Agent': 'NUTRIAPP'})
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map ? VersionDisponible.deJson(j.cast<String, Object?>()) : null;
    } on Object {
      return null;
    }
  }
}

/// Instalador nativo (PackageInstaller de Android, en MainActivity.kt).
class InstaladorApkAndroid implements InstaladorApk {
  const InstaladorApkAndroid();

  static const _canal = MethodChannel('nutriapp/actualizador');

  @override
  Future<bool> permisoConcedido() async =>
      await _canal.invokeMethod<bool>('permisoConcedido') ?? false;

  @override
  Future<void> pedirPermiso() => _canal.invokeMethod<void>('pedirPermiso');

  @override
  Future<bool> silenciosa() async => await _canal.invokeMethod<bool>('silenciosa') ?? false;

  @override
  Future<String> descargar(VersionDisponible v, void Function(int) progreso) async {
    final dir = await getTemporaryDirectory();
    final destino = File('${dir.path}${Platform.pathSeparator}actualizacion'
        '${Platform.pathSeparator}nutriapp-${v.build}.apk');
    // Borra descargas de versiones anteriores.
    if (await destino.parent.exists()) {
      await for (final e in destino.parent.list()) {
        if (e is File && !e.path.contains('nutriapp-${v.build}.apk')) await e.delete();
      }
    }
    final d = DescargaVerificada(url: v.url, destino: destino, tamano: v.tamano, sha256: v.sha256);
    await d.ejecutar(progreso);
    return destino.path;
  }

  @override
  Future<void> instalar(String ruta) => _canal.invokeMethod<void>('instalar', {'ruta': ruta});

  @override
  Future<String?> diagnostico() async {
    final inst = await _canal.invokeMethod<String>('instalador');
    final estado = await _canal.invokeMethod<String>('estado');
    final propio = inst == 'es.nutriapp.nutriapp';
    return [
      'Instalada por: ${inst ?? 'desconocido'}${propio ? ' (la propia app: actualizaciones sin preguntar)' : ' (la próxima pedirá confirmar una vez)'}',
      if (estado != null) 'Último intento: $estado',
    ].join('\n');
  }
}

/// Web y pruebas: nunca se actualiza sola.
class InstaladorApkNulo implements InstaladorApk {
  const InstaladorApkNulo();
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
}

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../application/copias/servicio_copias.dart';

/// Guarda la clave de cifrado. En Android: Keystore (flutter_secure_storage).
abstract interface class AlmacenClave {
  Future<List<int>?> leer();
  Future<void> escribir(List<int> clave);
}

class AlmacenClaveMemoria implements AlmacenClave {
  List<int>? _clave;

  @override
  Future<List<int>?> leer() async => _clave;

  @override
  Future<void> escribir(List<int> clave) async => _clave = List.of(clave);
}

/// Error explícito cuando un archivo no puede descifrarse (dañado o clave
/// distinta). Nunca se devuelven datos parciales.
class ErrorDescifrado implements Exception {
  const ErrorDescifrado(this.mensaje);
  final String mensaje;

  @override
  String toString() => 'ErrorDescifrado: $mensaje';
}

/// Cifrado AES-256-GCM de documentos JSON en archivos locales.
/// Formato del archivo: JSON {v, nonce, mac, datos} en base64.
class AlmacenCifrado implements AlmacenDocumentos {
  AlmacenCifrado({required this.clave, required this.directorio});

  final AlmacenClave clave;
  final Future<Directory> Function() directorio;

  static final _algoritmo = AesGcm.with256bits();
  static const _version = 1;

  Future<SecretKey> _obtenerClave() async {
    final existente = await clave.leer();
    if (existente != null && existente.length == 32) {
      return SecretKey(existente);
    }
    final aleatorio = Random.secure();
    final nueva = List<int>.generate(32, (_) => aleatorio.nextInt(256));
    await clave.escribir(nueva);
    return SecretKey(nueva);
  }

  Future<File> _archivo(String nombre) async {
    final dir = await directorio();
    return File('${dir.path}${Platform.pathSeparator}$nombre.cifrado');
  }

  /// Nombres de todos los documentos guardados (para las copias).
  @override
  Future<List<String>> nombres() async {
    final dir = await directorio();
    if (!await dir.exists()) return const [];
    const ext = '.cifrado';
    return [
      await for (final e in dir.list())
        if (e is File && e.path.endsWith(ext))
          e.uri.pathSegments.last.substring(
              0, e.uri.pathSegments.last.length - ext.length),
    ]..sort();
  }

  @override
  Future<void> guardar(String nombre, Map<String, Object?> datos) async {
    final secreto = await _obtenerClave();
    final caja = await _algoritmo.encrypt(
      utf8.encode(jsonEncode(datos)),
      secretKey: secreto,
    );
    final contenido = jsonEncode({
      'v': _version,
      'nonce': base64Encode(caja.nonce),
      'mac': base64Encode(caja.mac.bytes),
      'datos': base64Encode(caja.cipherText),
    });
    final archivo = await _archivo(nombre);
    // Escritura atómica: archivo temporal y renombrado.
    final temporal = File('${archivo.path}.tmp');
    await temporal.writeAsString(contenido, flush: true);
    await temporal.rename(archivo.path);
  }

  @override
  Future<Map<String, Object?>?> leer(String nombre) async {
    final archivo = await _archivo(nombre);
    if (!await archivo.exists()) return null;
    try {
      final envoltorio =
          jsonDecode(await archivo.readAsString()) as Map<String, Object?>;
      final caja = SecretBox(
        base64Decode(envoltorio['datos']! as String),
        nonce: base64Decode(envoltorio['nonce']! as String),
        mac: Mac(base64Decode(envoltorio['mac']! as String)),
      );
      final claro =
          await _algoritmo.decrypt(caja, secretKey: await _obtenerClave());
      return jsonDecode(utf8.decode(claro)) as Map<String, Object?>;
    } on SecretBoxAuthenticationError {
      throw const ErrorDescifrado(
          'El archivo está dañado o se cifró con otra clave.');
    } on FormatException {
      throw const ErrorDescifrado('El archivo no tiene un formato válido.');
    }
  }

  Future<void> borrar(String nombre) async {
    final archivo = await _archivo(nombre);
    if (await archivo.exists()) await archivo.delete();
  }
}

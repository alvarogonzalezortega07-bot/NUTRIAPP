import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../cifrado/almacen_cifrado.dart';
import '../identidad/contexto_almacen.dart';

/// Canal nativo Android Keystore (AES-GCM) de RA3-SEG-29.
abstract interface class CanalClaveKeystore {
  Future<String?> leer(String nombre);
  Future<void> escribir(String nombre, String valor);
  Future<void> borrar(String nombre);
}

class CanalClaveKeystoreSistema implements CanalClaveKeystore {
  const CanalClaveKeystoreSistema();

  static const _canal = MethodChannel('nutriapp/clave_keystore');

  @override
  Future<String?> leer(String nombre) =>
      _canal.invokeMethod<String>('leer', {'nombre': nombre});

  @override
  Future<void> escribir(String nombre, String valor) async {
    await _canal.invokeMethod<void>('escribir', {
      'nombre': nombre,
      'valor': valor,
    });
  }

  @override
  Future<void> borrar(String nombre) async {
    await _canal.invokeMethod<void>('borrar', {'nombre': nombre});
  }
}

/// Clave guardada en el almacén seguro del sistema (Android Keystore).
///
/// RA3-SEG-29: el almacén heredado (`flutter_secure_storage` 9.x con
/// `encryptedSharedPreferences: false`) no se puede actualizar ni
/// reconfigurar en caliente sin huérfanar las claves existentes. La
/// migración es por clave y verificada: leer nativo nuevo; si no está,
/// leer legado, escribir nativo, releer y comprobar igualdad, y solo
/// entonces borrar el legado. Si algo falla, el legado se conserva y
/// se sigue usando: nunca se declara migrado sin prueba. La validación
/// física en Xiaomi/Pad sigue pendiente antes de darlo por cerrado.
class AlmacenClaveSeguro implements AlmacenClave {
  AlmacenClaveSeguro([
    FlutterSecureStorage? almacen,
    this.contexto,
    CanalClaveKeystore? canalNativo,
  ])  : _almacen = almacen ??
            const FlutterSecureStorage(
              // SEG-17: opciones explícitas. `resetOnError: false` es
              // innegociable: un error del Keystore nunca debe borrar la
              // clave (SEG-01). No se activa EncryptedSharedPreferences
              // ni se cambian algoritmos del legado.
              aOptions: AndroidOptions(
                encryptedSharedPreferences: false,
                resetOnError: false,
              ),
            ),
        _nativo = canalNativo ??
            (almacen == null ? const CanalClaveKeystoreSistema() : null);

  final FlutterSecureStorage _almacen;
  final ContextoAlmacen? contexto;
  final CanalClaveKeystore? _nativo;
  static const _nombreLocal = 'nutriapp_clave_datos_v1';

  String get _nombre => contexto?.nombreClave ?? _nombreLocal;

  static List<int>? _decodificar(String? valor) {
    if (valor == null) return null;
    try {
      final bytes = base64Decode(valor);
      return bytes.length == 32 ? bytes : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<List<int>?> leer() async {
    // Nombre fijado al entrar: un cambio de cuenta a mitad no mezcla.
    final nombre = _nombre;
    final nativo = _nativo;
    if (nativo != null) {
      try {
        final valor = await nativo.leer(nombre);
        final clave = _decodificar(valor);
        if (clave != null) return clave;
        if (valor != null) {
          // Valor nativo ilegible: no se pisa con el legado ni se
          // borra nada; se trata como ausente para que el flujo de
          // recuperación decida con los datos delante.
          return null;
        }
      } on MissingPluginException {
        // Plataforma sin canal nativo (web/pruebas): legado directo.
        final legado = await _almacen.read(key: nombre);
        return _decodificar(legado);
      } on PlatformException {
        // Fallo del Keystore nuevo: el legado manda, sin tocarlo.
        final legado = await _almacen.read(key: nombre);
        return _decodificar(legado);
      }
    }
    final legado = await _almacen.read(key: nombre);
    final clave = _decodificar(legado);
    if (clave == null || nativo == null) return clave;
    // Migración verificada del legado al Keystore nativo.
    try {
      await nativo.escribir(nombre, legado!);
      final releido = await nativo.leer(nombre);
      if (releido == legado) {
        await _almacen.delete(key: nombre);
      }
    } on Object {
      // Se conserva el legado intacto; se reintentará al leer.
    }
    return clave;
  }

  @override
  Future<void> escribir(List<int> clave) async {
    final nombre = _nombre;
    final valor = base64Encode(clave);
    final nativo = _nativo;
    if (nativo != null) {
      try {
        await nativo.escribir(nombre, valor);
        final releido = await nativo.leer(nombre);
        if (releido != valor) {
          throw StateError('El Keystore no verificó la clave escrita.');
        }
        // Verificado en nativo: fuera la copia legada si quedaba.
        try {
          await _almacen.delete(key: nombre);
        } on Object {
          // Queda legado duplicado; la lectura prefiere el nativo.
        }
        return;
      } on MissingPluginException {
        // Sin canal nativo: legado.
      }
    }
    await _almacen.write(key: nombre, value: valor);
  }

  @override
  Future<void> borrar() async {
    final nombre = _nombre;
    Object? fallo;
    try {
      await _nativo?.borrar(nombre);
    } on Object catch (e) {
      fallo = e;
    }
    await _almacen.delete(key: nombre);
    if (fallo != null && fallo is! MissingPluginException) throw fallo;
  }
}

/// Clave en memoria distinta por sesión (pruebas de aislamiento).
class AlmacenClavePorCuentaMemoria implements AlmacenClave {
  AlmacenClavePorCuentaMemoria(this.contexto);

  final ContextoAlmacen contexto;
  final Map<String, List<int>> _claves = {};

  @override
  Future<List<int>?> leer() async => _claves[contexto.nombreClave];

  @override
  Future<void> escribir(List<int> clave) async =>
      _claves[contexto.nombreClave] = List.of(clave);

  @override
  Future<void> borrar() async => _claves.remove(contexto.nombreClave);
}

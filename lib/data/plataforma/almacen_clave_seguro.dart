import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../cifrado/almacen_cifrado.dart';
import '../identidad/contexto_almacen.dart';

/// Clave guardada en el almacén seguro del sistema (Android Keystore).
class AlmacenClaveSeguro implements AlmacenClave {
  AlmacenClaveSeguro([FlutterSecureStorage? almacen, this.contexto])
      : _almacen = almacen ??
            const FlutterSecureStorage(
              // SEG-17: opciones explícitas. `resetOnError: false` es
              // innegociable: un error del Keystore nunca debe borrar la
              // clave (SEG-01). No se activa EncryptedSharedPreferences
              // ni se cambian algoritmos: hacerlo huérfanaría la clave
              // de las instalaciones existentes (ver docs/SEGURIDAD.md).
              aOptions: AndroidOptions(
                encryptedSharedPreferences: false,
                resetOnError: false,
              ),
            );

  final FlutterSecureStorage _almacen;
  final ContextoAlmacen? contexto;
  static const _nombreLocal = 'nutriapp_clave_datos_v1';

  String get _nombre => contexto?.nombreClave ?? _nombreLocal;

  @override
  Future<List<int>?> leer() async {
    final valor = await _almacen.read(key: _nombre);
    return valor == null ? null : base64Decode(valor);
  }

  @override
  Future<void> escribir(List<int> clave) =>
      _almacen.write(key: _nombre, value: base64Encode(clave));

  @override
  Future<void> borrar() => _almacen.delete(key: _nombre);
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

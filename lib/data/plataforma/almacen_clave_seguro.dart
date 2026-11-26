import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../cifrado/almacen_cifrado.dart';

/// Clave guardada en el almacén seguro del sistema (Android Keystore).
class AlmacenClaveSeguro implements AlmacenClave {
  AlmacenClaveSeguro([FlutterSecureStorage? almacen])
      : _almacen = almacen ?? const FlutterSecureStorage();

  final FlutterSecureStorage _almacen;
  static const _nombre = 'nutriapp_clave_datos_v1';

  @override
  Future<List<int>?> leer() async {
    final valor = await _almacen.read(key: _nombre);
    return valor == null ? null : base64Decode(valor);
  }

  @override
  Future<void> escribir(List<int> clave) =>
      _almacen.write(key: _nombre, value: base64Encode(clave));
}

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import '../../application/copias/servicio_copias.dart';

/// Argon2id (documento maestro; parámetros OWASP: 19 MiB, 2 pasadas,
/// paralelismo 1) para derivar la clave de la contraseña, y AES-256-GCM,
/// que además detecta cualquier alteración. Formato JSON autodescriptivo.
class CifradorCopiasArgon2 implements CifradorCopias {
  const CifradorCopiasArgon2({
    this.memoriaKiB = 19456,
    this.pasadas = 2,
    this.enAislado = true,
  });

  final int memoriaKiB;
  final int pasadas;

  /// Deriva la clave en otro hilo para no bloquear la interfaz.
  final bool enAislado;
  static final _aes = AesGcm.with256bits();

  @override
  Future<Uint8List> cifrar(List<int> claro, String contrasena) async {
    final r = Random.secure();
    final sal = List<int>.generate(16, (_) => r.nextInt(256));
    final clave = await _derivar(
      contrasena,
      sal,
      memoriaKiB,
      pasadas,
      enAislado,
    );
    final caja = await _aes.encrypt(claro, secretKey: SecretKey(clave));
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': 'NUTRIAPP-COPIA',
          'v': 1,
          'kdf': 'Argon2id',
          'memoria_kib': memoriaKiB,
          'pasadas': pasadas,
          'paralelismo': 1,
          'sal': base64Encode(sal),
          'nonce': base64Encode(caja.nonce),
          'mac': base64Encode(caja.mac.bytes),
          'datos': base64Encode(caja.cipherText),
        }),
      ),
    );
  }

  @override
  Future<Uint8List> descifrar(List<int> archivo, String contrasena) async {
    final Map<String, Object?> j;
    try {
      j = (jsonDecode(utf8.decode(archivo)) as Map).cast<String, Object?>();
    } on Object {
      throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
    }
    if (j['app'] != 'NUTRIAPP-COPIA' || j['kdf'] != 'Argon2id') {
      throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
    }
    final m = (j['memoria_kib'] as num).toInt();
    final t = (j['pasadas'] as num).toInt();
    // Límites de seguridad: ni parámetros débiles ajenos ni abusivos.
    final propios = m == memoriaKiB && t == pasadas;
    if (!propios && (m < 19456 || m > 262144 || t < 1 || t > 10)) {
      throw const CopiaNoValida('Parámetros de cifrado no admitidos.');
    }
    final clave = await _derivar(
      contrasena,
      base64Decode(j['sal']! as String),
      m,
      t,
      enAislado,
    );
    try {
      final claro = await _aes.decrypt(
        SecretBox(
          base64Decode(j['datos']! as String),
          nonce: base64Decode(j['nonce']! as String),
          mac: Mac(base64Decode(j['mac']! as String)),
        ),
        secretKey: SecretKey(clave),
      );
      return Uint8List.fromList(claro);
    } on SecretBoxAuthenticationError {
      throw const ContrasenaIncorrecta();
    }
  }

  static Future<List<int>> _derivar(
    String contrasena,
    List<int> sal,
    int memoria,
    int pasadas,
    bool aislado,
  ) =>
      aislado
          ? compute(_derivarAislado, (contrasena, sal, memoria, pasadas))
          : _derivarAislado((contrasena, sal, memoria, pasadas));
}

Future<List<int>> _derivarAislado((String, List<int>, int, int) p) async {
  final kdf = Argon2id(
    parallelism: 1,
    memory: p.$3,
    iterations: p.$4,
    hashLength: 32,
  );
  final k = await kdf.deriveKeyFromPassword(password: p.$1, nonce: p.$2);
  return k.extractBytes();
}

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import '../../application/copias/compresion_copia.dart';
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

  /// PERF2-04: paquetes grandes se cifran/descifran enteros (JSON,
  /// base64 y AES-GCM) fuera del hilo de la interfaz; antes solo
  /// Argon2id iba en isolate y el resto congelaba la pantalla.
  static const umbralAislado = 256 * 1024;

  @override
  Future<Uint8List> cifrar(List<int> claro, String contrasena) async {
    if (enAislado && claro.length >= umbralAislado) {
      final bytes = Uint8List.fromList(claro);
      return Isolate.run(
        () => _cifrarCompleto(bytes, contrasena, memoriaKiB, pasadas),
      );
    }
    return _cifrarCompleto(
      claro,
      contrasena,
      memoriaKiB,
      pasadas,
      derivarEnAislado: enAislado,
    );
  }

  static Future<Uint8List> _cifrarCompleto(
    List<int> claro,
    String contrasena,
    int memoriaKiB,
    int pasadas, {
    bool derivarEnAislado = false,
  }) async {
    final r = Random.secure();
    final sal = List<int>.generate(16, (_) => r.nextInt(256));
    final clave = derivarEnAislado
        ? await _derivar(contrasena, sal, memoriaKiB, pasadas, true)
        : await _derivarAislado((contrasena, sal, memoriaKiB, pasadas));
    final caja = await _aes.encrypt(claro, secretKey: SecretKey(clave));
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': 'NUTRIAPP-COPIA',
          // RA3-SEG-20: v2 señaliza compresión en el sobre exterior;
          // una versión anterior que no la entienda debe decir
          // «actualiza» en vez de parsear NGZ1 como JSON.
          'v': senalCompresionDe(claro) == null ? 1 : 2,
          if (senalCompresionDe(claro) != null)
            'compresion': senalCompresionDe(claro),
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
    if (enAislado && archivo.length >= umbralAislado) {
      final bytes = Uint8List.fromList(archivo);
      return Isolate.run(
        () => _descifrarCompleto(bytes, contrasena, memoriaKiB, pasadas),
      );
    }
    return _descifrarCompleto(
      archivo,
      contrasena,
      memoriaKiB,
      pasadas,
      derivarEnAislado: enAislado,
    );
  }

  static Future<Uint8List> _descifrarCompleto(
    List<int> archivo,
    String contrasena,
    int memoriaKiB,
    int pasadas, {
    bool derivarEnAislado = false,
  }) async {
    // RA-32: cualquier forma inesperada es CopiaNoValida, nunca
    // TypeError escapando a la interfaz.
    final Map<String, Object?> j;
    final int m;
    final int t;
    final List<int> sal;
    final SecretBox caja;
    try {
      final crudo = jsonDecode(utf8.decode(archivo));
      if (crudo is! Map) {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      j = crudo.cast<String, Object?>();
      if (j['app'] != 'NUTRIAPP-COPIA' || j['kdf'] != 'Argon2id') {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      final vSobre = j['v'];
      if (vSobre != null && (vSobre is! num || vSobre.toInt() > 2)) {
        throw const CopiaNoValida(
          'Copia creada con una versión más reciente: actualiza la aplicación.',
        );
      }
      // RA-32 (ambas guardas): forma completa validada campo a campo
      // (tipos, base64 y longitudes sal/nonce/mac) antes de derivar,
      // y cualquier resto inesperado es CopiaNoValida, nunca un
      // TypeError escapando a la interfaz.
      final mCrudo = j['memoria_kib'];
      final tCrudo = j['pasadas'];
      if (mCrudo is! num || tCrudo is! num) {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      m = mCrudo.toInt();
      t = tCrudo.toInt();
      List<int> campo(String clave, {int? longitud}) {
        final v = j[clave];
        if (v is! String || v.isEmpty) {
          throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
        }
        final bytes = base64Decode(v);
        if (longitud != null && bytes.length != longitud) {
          throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
        }
        return bytes;
      }

      sal = campo('sal', longitud: 16);
      caja = SecretBox(
        campo('datos'),
        nonce: campo('nonce', longitud: 12),
        mac: Mac(campo('mac', longitud: 16)),
      );
    } on CopiaNoValida {
      rethrow;
    } on Object {
      throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
    }
    // Límites de seguridad: ni parámetros débiles ajenos ni abusivos.
    final propios = m == memoriaKiB && t == pasadas;
    if (!propios && (m < 19456 || m > 262144 || t < 1 || t > 10)) {
      throw const CopiaNoValida('Parámetros de cifrado no admitidos.');
    }
    // PERF2-04: dentro del isolate completo se deriva en línea; en
    // el hilo de la interfaz, Argon2id va a compute.
    final clave = derivarEnAislado
        ? await _derivar(contrasena, sal, m, t, true)
        : await _derivarAislado((contrasena, sal, m, t));
    try {
      final claro = await _aes.decrypt(caja, secretKey: SecretKey(clave));
      if (!senalCompresionValida(j['compresion'], claro)) {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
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

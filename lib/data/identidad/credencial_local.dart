import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

/// Credencial de acceso local: Argon2id (OWASP: 19 MiB, 2 pasadas,
/// paralelismo 1) y verificación en tiempo constante. Nunca se guarda la
/// contraseña; solo sal y derivado.
class CredencialLocal {
  const CredencialLocal({
    this.memoriaKiB = 19456,
    this.pasadas = 2,
    this.enAislado = true,
  });

  final int memoriaKiB;
  final int pasadas;
  final bool enAislado;

  static const algoritmo = 'Argon2id';
  static const paralelismo = 1;
  static const longitud = 32;

  Future<RegistroCredencialLocal> crear(
    String usuario,
    String contrasena,
  ) async {
    _validar(usuario, contrasena);
    final r = Random.secure();
    final sal = List<int>.generate(16, (_) => r.nextInt(256));
    final derivado = await _derivar(contrasena, sal);
    return RegistroCredencialLocal(
      usuario: usuario.trim(),
      sal: sal,
      derivado: derivado,
      memoriaKiB: memoriaKiB,
      pasadas: pasadas,
    );
  }

  Future<bool> verificar(
    RegistroCredencialLocal registro,
    String contrasena,
  ) async {
    if (registro.kdf != algoritmo) return false;
    final derivado = await _derivar(
      contrasena,
      registro.sal,
      memoria: registro.memoriaKiB,
      iteraciones: registro.pasadas,
    );
    return _iguales(derivado, registro.derivado);
  }

  Future<List<int>> _derivar(
    String contrasena,
    List<int> sal, {
    int? memoria,
    int? iteraciones,
  }) {
    final m = memoria ?? memoriaKiB;
    final t = iteraciones ?? pasadas;
    final args = (contrasena, sal, m, t);
    return enAislado ? compute(_derivarAislado, args) : _derivarAislado(args);
  }

  static void _validar(String usuario, String contrasena) {
    if (usuario.trim().isEmpty) {
      throw ArgumentError.value(
        usuario,
        'usuario',
        'El usuario local no puede estar vacío.',
      );
    }
    if (contrasena.length < 8) {
      throw ArgumentError.value(
        contrasena.length,
        'contrasena',
        'Usa al menos 8 caracteres.',
      );
    }
  }

  static bool _iguales(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      d |= a[i] ^ b[i];
    }
    return d == 0;
  }
}

class RegistroCredencialLocal {
  const RegistroCredencialLocal({
    required this.usuario,
    required this.sal,
    required this.derivado,
    required this.memoriaKiB,
    required this.pasadas,
    this.kdf = CredencialLocal.algoritmo,
  });

  final String usuario;
  final List<int> sal;
  final List<int> derivado;
  final int memoriaKiB;
  final int pasadas;
  final String kdf;

  Map<String, Object?> aJson() => {
        'v': 1,
        'kdf': kdf,
        'usuario': usuario,
        'memoria_kib': memoriaKiB,
        'pasadas': pasadas,
        'paralelismo': CredencialLocal.paralelismo,
        'sal': base64Encode(sal),
        'derivado': base64Encode(derivado),
      };

  factory RegistroCredencialLocal.deJson(Map<String, Object?> j) {
    return RegistroCredencialLocal(
      usuario: j['usuario']! as String,
      sal: base64Decode(j['sal']! as String),
      derivado: base64Decode(j['derivado']! as String),
      memoriaKiB: (j['memoria_kib']! as num).toInt(),
      pasadas: (j['pasadas']! as num).toInt(),
      kdf: j['kdf']! as String? ?? CredencialLocal.algoritmo,
    );
  }

  /// El registro persistido no contiene la contraseña.
  bool get contieneContrasena => false;
}

Future<List<int>> _derivarAislado((String, List<int>, int, int) p) async {
  final kdf = Argon2id(
    parallelism: CredencialLocal.paralelismo,
    memory: p.$3,
    iterations: p.$4,
    hashLength: CredencialLocal.longitud,
  );
  final k = await kdf.deriveKeyFromPassword(
    password: p.$1,
    nonce: Uint8List.fromList(p.$2),
  );
  return k.extractBytes();
}

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

/// Credencial de acceso local: Argon2id (OWASP: 19 MiB, 2 pasadas,
/// paralelismo 1) y verificación en tiempo constante. Nunca se guarda la
/// contraseña; solo sal y derivado. Desde v2 la contraseña además
/// ENVUELVE la clave de datos (SEG-04): sin ella la clave no está en el
/// Keystore ni en claro en ningún archivo.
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

  /// RA-13: mismos topes que la copia manual y el sobre Drive. Un
  /// registro corrupto/manipulado con memoria o pasadas enormes no
  /// debe causar OOM ni cuelgue al entrar: se rechaza sin derivar.
  static const memoriaMinKiB = 19456;
  static const memoriaMaxKiB = 262144;
  static const pasadasMin = 1;
  static const pasadasMax = 10;

  static bool parametrosValidos(int memoriaKiB, int pasadas, int salBytes) =>
      memoriaKiB >= memoriaMinKiB &&
      memoriaKiB <= memoriaMaxKiB &&
      pasadas >= pasadasMin &&
      pasadas <= pasadasMax &&
      salBytes >= 8 &&
      salBytes <= 64;

  /// Como en CifradorCopias: los parámetros propios de la instancia
  /// (reducidos solo en pruebas) también valen; en producción son los
  /// de OWASP, dentro de los topes.
  bool _aceptables(int memoria, int pasadas, int salBytes) =>
      salBytes >= 8 &&
      salBytes <= 64 &&
      (parametrosValidos(memoria, pasadas, salBytes) ||
          (memoria == memoriaKiB && pasadas == this.pasadas));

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
    // RA-13: topes antes de derivar; registro fuera de rango = no válido.
    if (!_aceptables(
          registro.memoriaKiB,
          registro.pasadas,
          registro.sal.length,
        ) ||
        registro.derivado.length != longitud) {
      return false;
    }
    final derivado = await _derivar(
      contrasena,
      registro.sal,
      memoria: registro.memoriaKiB,
      iteraciones: registro.pasadas,
    );
    return _iguales(derivado, registro.derivado);
  }

  /// Crea el registro envolviendo [claveDatos] con la contraseña.
  Future<RegistroCredencialLocal> crearConClave(
    String usuario,
    String contrasena,
    List<int> claveDatos,
  ) async {
    final base = await crear(usuario, contrasena);
    final envuelta =
        await envolverClave(usuario.trim(), contrasena, claveDatos);
    return base.copiar(claveEnvuelta: envuelta);
  }

  /// AES-256-GCM con KEK Argon2id y AAD ligado al usuario (SEG-04).
  Future<Map<String, Object?>> envolverClave(
    String usuario,
    String contrasena,
    List<int> claveDatos,
  ) async {
    final r = Random.secure();
    final sal = List<int>.generate(16, (_) => r.nextInt(256));
    final kek = await _derivar(contrasena, sal);
    final caja = await AesGcm.with256bits().encrypt(
      claveDatos,
      secretKey: SecretKeyData(kek),
      aad: utf8.encode('NUTRIAPP-CLAVE-LOCAL-v2:$usuario'),
    );
    return {
      'v': 2,
      'kdf': algoritmo,
      'memoria_kib': memoriaKiB,
      'pasadas': pasadas,
      'sal': base64Encode(sal),
      'nonce': base64Encode(caja.nonce),
      'mac': base64Encode(caja.mac.bytes),
      'datos': base64Encode(caja.cipherText),
    };
  }

  /// null si la contraseña no desenvuelve la clave.
  Future<List<int>?> desenvolverClave(
    RegistroCredencialLocal registro,
    String contrasena,
  ) async {
    final e = registro.claveEnvuelta;
    if (e == null) return null;
    try {
      final sal = base64Decode(e['sal']! as String);
      final memoria = (e['memoria_kib'] as num?)?.toInt() ?? memoriaKiB;
      final iteraciones = (e['pasadas'] as num?)?.toInt() ?? pasadas;
      final datos = base64Decode(e['datos']! as String);
      final nonce = base64Decode(e['nonce']! as String);
      final mac = base64Decode(e['mac']! as String);
      // RA-13: topes y longitudes antes de derivar.
      if (!_aceptables(memoria, iteraciones, sal.length) ||
          datos.length != 32 ||
          nonce.length != 12 ||
          mac.length != 16) {
        return null;
      }
      final kek = await _derivar(
        contrasena,
        sal,
        memoria: memoria,
        iteraciones: iteraciones,
      );
      final claro = await AesGcm.with256bits().decrypt(
        SecretBox(datos, nonce: nonce, mac: Mac(mac)),
        secretKey: SecretKeyData(kek),
        aad: utf8.encode('NUTRIAPP-CLAVE-LOCAL-v2:${registro.usuario}'),
      );
      return claro.length == 32 ? claro : null;
    } on Object {
      return null;
    }
  }

  Future<List<int>> _derivar(
    String contrasena,
    List<int> sal, {
    int? memoria,
    int? iteraciones,
  }) {
    final m = memoria ?? memoriaKiB;
    final t = iteraciones ?? pasadas;
    if (!_aceptables(m, t, sal.length)) {
      throw ArgumentError('Parámetros Argon2id fuera de los topes (RA-13).');
    }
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
    if (contrasena.length < 12) {
      throw ArgumentError.value(
        contrasena.length,
        'contrasena',
        'Usa al menos 12 caracteres.',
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
    this.claveEnvuelta,
    this.intentosFallidos = 0,
    this.bloqueadoHasta,
  });

  final String usuario;
  final List<int> sal;
  final List<int> derivado;
  final int memoriaKiB;
  final int pasadas;
  final String kdf;

  /// Clave de datos envuelta con la contraseña (v2, SEG-04). Null en
  /// registros v1: se migra al primer acceso correcto.
  final Map<String, Object?>? claveEnvuelta;

  /// Freno de intentos (SEG-04), persistido para que reiniciar la app
  /// no lo reinicie.
  final int intentosFallidos;
  final DateTime? bloqueadoHasta;

  RegistroCredencialLocal copiar({
    Map<String, Object?>? claveEnvuelta,
    int? intentosFallidos,
    DateTime? bloqueadoHasta,
    bool limpiarBloqueo = false,
  }) =>
      RegistroCredencialLocal(
        usuario: usuario,
        sal: sal,
        derivado: derivado,
        memoriaKiB: memoriaKiB,
        pasadas: pasadas,
        kdf: kdf,
        claveEnvuelta: claveEnvuelta ?? this.claveEnvuelta,
        intentosFallidos: intentosFallidos ?? this.intentosFallidos,
        bloqueadoHasta:
            limpiarBloqueo ? null : (bloqueadoHasta ?? this.bloqueadoHasta),
      );

  Map<String, Object?> aJson() => {
        'v': claveEnvuelta == null ? 1 : 2,
        'kdf': kdf,
        'usuario': usuario,
        'memoria_kib': memoriaKiB,
        'pasadas': pasadas,
        'paralelismo': CredencialLocal.paralelismo,
        'sal': base64Encode(sal),
        'derivado': base64Encode(derivado),
        if (claveEnvuelta != null) 'clave_envuelta': claveEnvuelta,
        'intentos_fallidos': intentosFallidos,
        if (bloqueadoHasta != null)
          'bloqueado_hasta': bloqueadoHasta!.toIso8601String(),
      };

  factory RegistroCredencialLocal.deJson(Map<String, Object?> j) {
    return RegistroCredencialLocal(
      usuario: j['usuario']! as String,
      sal: base64Decode(j['sal']! as String),
      derivado: base64Decode(j['derivado']! as String),
      memoriaKiB: (j['memoria_kib']! as num).toInt(),
      pasadas: (j['pasadas']! as num).toInt(),
      kdf: j['kdf']! as String? ?? CredencialLocal.algoritmo,
      claveEnvuelta: (j['clave_envuelta'] as Map?)?.cast<String, Object?>(),
      intentosFallidos: (j['intentos_fallidos'] as num?)?.toInt() ?? 0,
      bloqueadoHasta: j['bloqueado_hasta'] is String
          ? DateTime.tryParse(j['bloqueado_hasta']! as String)
          : null,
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

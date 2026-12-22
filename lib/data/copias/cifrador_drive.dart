import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Cifrado autenticado de las copias que viajan a Drive `appDataFolder`.
///
/// ## Diseño de clave y sobre (NUTRIAPP-DRIVE v1)
///
/// 1. **DEK** (`clave_datos`): 32 bytes aleatorios por cuenta Google. Cifra
///    el paquete clínico con AES-256-GCM y un nonce de 12 bytes distinto en
///    cada copia. El texto claro nunca sale del dispositivo.
/// 2. **Sobre** (`nutriapp.sobre` en `appDataFolder`): envuelve la DEK con
///    AES-256-GCM. La KEK se deriva con HKDF-SHA256:
///    `KEK = HKDF(ikm=UTF8(uid Firebase), salt=16 bytes aleatorios,
///    info="NUTRIAPP-DRIVE-KEK-v1")`.
/// 3. El `uid` no es un secreto: el sobre liga el criptograma a esa cuenta
///    y permite restaurar en otro dispositivo (Xiaomi 18 Pro ↔ Pad 6S Pro)
///    con el mismo inicio de sesión, sin pedir otra contraseña. Quien
///    comprometa por completo la cuenta Google y `appDataFolder` podría
///    desenvolver la DEK; Drive ya restringe esa carpeta a esta app y a
///    esa cuenta. El cifrado en el cliente impide que Drive almacene
///    datos clínicos en claro.
/// 4. En el dispositivo, la DEK se guarda además en el almacén cifrado de
///    `cuentas/google/<uid>/` (clave del Keystore de ESTA cuenta). En un
///    móvil nuevo se recupera solo desde el sobre de Drive.
/// 5. Cualquier alteración del nonce, del texto cifrado o del MAC hace
///    fallar AES-GCM: la copia se rechaza y no se restaura nada.
class CopiaDriveAlterada implements Exception {
  const CopiaDriveAlterada([
    this.motivo = 'La copia de Drive está alterada o no es de esta cuenta.',
  ]);
  final String motivo;
  @override
  String toString() => motivo;
}

class CifradorDriveAesGcm {
  CifradorDriveAesGcm({Random? aleatorio})
      : _aleatorio = aleatorio ?? Random.secure();

  final Random _aleatorio;
  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  static const appSobre = 'NUTRIAPP-SOBRE';
  static const appCopia = 'NUTRIAPP-DRIVE';
  static const infoKek = 'NUTRIAPP-DRIVE-KEK-v1';
  static const version = 1;

  List<int> nuevaDek() =>
      List<int>.generate(32, (_) => _aleatorio.nextInt(256));

  Future<SecretKey> _kek(String uid, List<int> sal) => _hkdf.deriveKey(
        secretKey: SecretKey(utf8.encode(uid)),
        nonce: sal,
        info: utf8.encode(infoKek),
      );

  /// Sobre que permite recuperar la DEK en otro dispositivo de la misma cuenta.
  Future<Uint8List> envolverDek({
    required String uid,
    required List<int> dek,
  }) async {
    if (dek.length != 32) {
      throw ArgumentError.value(
        dek.length,
        'dek',
        'La DEK debe tener 32 bytes.',
      );
    }
    final sal = List<int>.generate(16, (_) => _aleatorio.nextInt(256));
    final caja = await _aes.encrypt(dek, secretKey: await _kek(uid, sal));
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': appSobre,
          'v': version,
          'uid': uid,
          'kdf': 'HKDF-SHA256',
          'info': infoKek,
          'sal': base64Encode(sal),
          'nonce': base64Encode(caja.nonce),
          'mac': base64Encode(caja.mac.bytes),
          'datos': base64Encode(caja.cipherText),
        }),
      ),
    );
  }

  Future<List<int>> desenvolverDek({
    required String uid,
    required List<int> sobre,
  }) async {
    final j = _json(sobre, appSobre);
    if (j['uid'] != uid) {
      throw const CopiaDriveAlterada(
        'El sobre de Drive pertenece a otra cuenta.',
      );
    }
    if (j['kdf'] != 'HKDF-SHA256' || j['info'] != infoKek) {
      throw const CopiaDriveAlterada('El sobre de Drive no es de NUTRIAPP.');
    }
    try {
      final claro = await _aes.decrypt(
        SecretBox(
          base64Decode(j['datos']! as String),
          nonce: base64Decode(j['nonce']! as String),
          mac: Mac(base64Decode(j['mac']! as String)),
        ),
        secretKey: await _kek(uid, base64Decode(j['sal']! as String)),
      );
      if (claro.length != 32) throw const CopiaDriveAlterada();
      return claro;
    } on SecretBoxAuthenticationError {
      throw const CopiaDriveAlterada();
    } on FormatException {
      throw const CopiaDriveAlterada();
    }
  }

  /// Cifra el paquete JSON de documentos y adjuntos.
  Future<Uint8List> cifrarCopia({
    required String uid,
    required List<int> dek,
    required List<int> claro,
    required DateTime creada,
  }) async {
    final caja = await _aes.encrypt(claro, secretKey: SecretKey(dek));
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': appCopia,
          'v': version,
          'uid': uid,
          'creada': creada.toUtc().toIso8601String(),
          'nonce': base64Encode(caja.nonce),
          'mac': base64Encode(caja.mac.bytes),
          'datos': base64Encode(caja.cipherText),
        }),
      ),
    );
  }

  Future<({DateTime creada, Uint8List claro})> descifrarCopia({
    required String uid,
    required List<int> dek,
    required List<int> archivo,
  }) async {
    final j = _json(archivo, appCopia);
    if (j['uid'] != uid) {
      throw const CopiaDriveAlterada(
        'La copia de Drive pertenece a otra cuenta.',
      );
    }
    try {
      final claro = await _aes.decrypt(
        SecretBox(
          base64Decode(j['datos']! as String),
          nonce: base64Decode(j['nonce']! as String),
          mac: Mac(base64Decode(j['mac']! as String)),
        ),
        secretKey: SecretKey(dek),
      );
      return (
        creada: DateTime.parse(j['creada']! as String),
        claro: Uint8List.fromList(claro),
      );
    } on SecretBoxAuthenticationError {
      throw const CopiaDriveAlterada();
    } on FormatException {
      throw const CopiaDriveAlterada();
    }
  }

  /// Metadatos públicos del criptograma (sin datos clínicos).
  Map<String, Object?> metadatosCopia(List<int> archivo) {
    final j = _json(archivo, appCopia);
    return {'v': j['v'], 'uid': j['uid'], 'creada': j['creada']};
  }

  Map<String, Object?> _json(List<int> bytes, String app) {
    try {
      final j = jsonDecode(utf8.decode(bytes));
      if (j is! Map ||
          j['app'] != app ||
          (j['v'] as num?)?.toInt() != version) {
        throw const CopiaDriveAlterada(
          'El archivo no es una copia de NUTRIAPP en Drive.',
        );
      }
      return j.cast<String, Object?>();
    } on CopiaDriveAlterada {
      rethrow;
    } on Object {
      throw const CopiaDriveAlterada(
        'El archivo no es una copia de NUTRIAPP en Drive.',
      );
    }
  }
}

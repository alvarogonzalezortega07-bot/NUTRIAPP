import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../application/copias/compresion_copia.dart';

/// Cifrado autenticado de las copias que viajan a Drive `appDataFolder`.
///
/// ## Diseño de clave y sobre (NUTRIAPP-DRIVE v2, SEG-02)
///
/// 1. **DEK**: 32 bytes aleatorios por cuenta Google. Cifra el paquete
///    clínico con AES-256-GCM, nonce nuevo en cada copia y AAD ligado a
///    la cuenta y la fecha. El texto claro nunca sale del dispositivo.
/// 2. **Sobre v2** (`nutriapp.sobre`): envuelve la DEK con una KEK
///    derivada de la **frase de copia del usuario** con Argon2id
///    (OWASP: 19 MiB, 2 pasadas) y AAD ligado al `uid`. Con los dos
///    archivos de Drive, sin la frase, no se puede descifrar nada:
///    Google solo guarda criptogramas y metadatos.
/// 3. **Sobre v1 heredado**: derivaba la KEK del `uid` (no secreto), así
///    que era autodescifrable. Solo se lee para no perder copias
///    antiguas, con aviso, y se migra a v2 rotando la DEK en cuanto la
///    persona crea su frase.
/// 4. En el dispositivo, la DEK vive en el almacén cifrado de
///    `cuentas/google/<uid>/` y nunca se exporta (SEG-05). En un móvil
///    nuevo se recupera desde el sobre con la frase.
/// 5. Cualquier alteración hace fallar AES-GCM: no se restaura nada.
/// La copia usa sobre v2 y falta la frase de copia del usuario.
class FraseCopiaNecesaria implements Exception {
  const FraseCopiaNecesaria();
  @override
  String toString() =>
      'Esta copia de Drive está protegida con tu frase de copia.';
}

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
  static const version = 2;
  static const versionLegada = 1;
  static const memoriaKib = 19456;
  static const pasadas = 2;

  List<int> nuevaDek() =>
      List<int>.generate(32, (_) => _aleatorio.nextInt(256));

  Future<SecretKey> _kek(String uid, List<int> sal) => _hkdf.deriveKey(
        secretKey: SecretKey(utf8.encode(uid)),
        nonce: sal,
        info: utf8.encode(infoKek),
      );

  /// Sobre que permite recuperar la DEK en otro dispositivo de la misma cuenta.
  Future<Uint8List> envolverDekLegadoV1({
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
          'v': versionLegada,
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

  /// Huella corta de la DEK para emparejar sobre y copia sin revelar la
  /// clave (SHA-256 truncado; no permite descifrar).
  Future<String> huellaDek(List<int> dek) async {
    final h = await Sha256().hash(dek);
    return h.bytes
        .take(8)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<List<int>> _kekFrase(
    String frase,
    List<int> sal,
    int memoria,
    int pasadasKdf,
  ) async {
    // PERF-IA-15: Argon2id fuera del hilo principal, como en copias.
    return Isolate.run(
      () => _kekFraseEnIsolate(frase, sal, memoria, pasadasKdf),
    );
  }

  static Future<List<int>> _kekFraseEnIsolate(
    String frase,
    List<int> sal,
    int memoria,
    int pasadasKdf,
  ) async {
    final kdf = Argon2id(
      parallelism: 1,
      memory: memoria,
      iterations: pasadasKdf,
      hashLength: 32,
    );
    final k = await kdf.deriveKeyFromPassword(
      password: frase,
      nonce: Uint8List.fromList(sal),
    );
    return k.extractBytes();
  }

  /// Sobre v2: DEK envuelta con la frase del usuario (SEG-02).
  Future<Uint8List> envolverDek({
    required String uid,
    required List<int> dek,
    required String frase,
  }) async {
    if (dek.length != 32) {
      throw ArgumentError.value(
        dek.length,
        'dek',
        'La DEK debe tener 32 bytes.',
      );
    }
    if (frase.length < 12) {
      throw ArgumentError.value(
        frase.length,
        'frase',
        'Usa una frase de copia de al menos 12 caracteres.',
      );
    }
    final sal = List<int>.generate(16, (_) => _aleatorio.nextInt(256));
    final kek = await _kekFrase(frase, sal, memoriaKib, pasadas);
    final caja = await _aes.encrypt(
      dek,
      secretKey: SecretKeyData(kek),
      aad: utf8.encode('NUTRIAPP-SOBRE-v2:$uid'),
    );
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': appSobre,
          'v': version,
          'uid': uid,
          'kdf': 'Argon2id',
          'memoria_kib': memoriaKib,
          'pasadas': pasadas,
          'dek_huella': await huellaDek(dek),
          'sal': base64Encode(sal),
          'nonce': base64Encode(caja.nonce),
          'mac': base64Encode(caja.mac.bytes),
          'datos': base64Encode(caja.cipherText),
        }),
      ),
    );
  }

  /// Versión del sobre (1 heredado autodescifrable, 2 con frase).
  int versionSobre(List<int> sobre) {
    final j = _json(sobre, appSobre, versiones: const {1, 2});
    return (j['v'] as num).toInt();
  }

  String? huellaSobre(List<int> sobre) {
    final j = _json(sobre, appSobre, versiones: const {1, 2});
    final h = j['dek_huella'];
    return h is String ? h : null;
  }

  Future<List<int>> desenvolverDek({
    required String uid,
    required List<int> sobre,
    String? frase,
  }) async {
    final j = _json(sobre, appSobre, versiones: const {1, 2});
    if (j['uid'] != uid) {
      throw const CopiaDriveAlterada(
        'El sobre de Drive pertenece a otra cuenta.',
      );
    }
    final v = (j['v'] as num).toInt();
    try {
      // RA3-SEG-26: campos validados; nunca TypeError al importar.
      List<int> campo(String clave, int longitud) {
        final valor = j[clave];
        if (valor is! String || valor.isEmpty) {
          throw const CopiaDriveAlterada();
        }
        final bytes = base64Decode(valor);
        if (bytes.length != longitud) {
          throw const CopiaDriveAlterada();
        }
        return bytes;
      }

      final List<int> claro;
      if (v == versionLegada) {
        if (j['kdf'] != 'HKDF-SHA256' || j['info'] != infoKek) {
          throw const CopiaDriveAlterada(
            'El sobre de Drive no es de NUTRIAPP.',
          );
        }
        claro = await _aes.decrypt(
          SecretBox(
            campo('datos', 32),
            nonce: campo('nonce', 12),
            mac: Mac(campo('mac', 16)),
          ),
          secretKey: await _kek(uid, campo('sal', 16)),
        );
      } else {
        if (frase == null || frase.isEmpty) {
          throw const FraseCopiaNecesaria();
        }
        if (j['kdf'] != 'Argon2id') {
          throw const CopiaDriveAlterada(
            'El sobre de Drive no es de NUTRIAPP.',
          );
        }
        final memoria = (j['memoria_kib'] as num?)?.toInt() ?? memoriaKib;
        final pasadasSobre = (j['pasadas'] as num?)?.toInt() ?? pasadas;
        if (memoria < 19456 ||
            memoria > 262144 ||
            pasadasSobre < 1 ||
            pasadasSobre > 10) {
          throw const CopiaDriveAlterada('Parámetros de cifrado no admitidos.');
        }
        final kek = await _kekFrase(
          frase,
          campo('sal', 16),
          memoria,
          pasadasSobre,
        );
        claro = await _aes.decrypt(
          SecretBox(
            campo('datos', 32),
            nonce: campo('nonce', 12),
            mac: Mac(campo('mac', 16)),
          ),
          secretKey: SecretKeyData(kek),
          aad: utf8.encode('NUTRIAPP-SOBRE-v2:$uid'),
        );
      }
      if (claro.length != 32) throw const CopiaDriveAlterada();
      return claro;
    } on FraseCopiaNecesaria {
      rethrow;
    } on SecretBoxAuthenticationError {
      throw const CopiaDriveAlterada(
        'La frase de copia no es correcta o el sobre está alterado.',
      );
    } on CopiaDriveAlterada {
      rethrow;
    } on Object {
      throw const CopiaDriveAlterada();
    }
  }

  /// PERF2-03: paquetes grandes fuera del hilo de la interfaz
  /// (AES-GCM + base64 + JSON de todo el paquete).
  static const umbralAislado = 256 * 1024;

  /// Cifra el paquete JSON de documentos y adjuntos.
  Future<Uint8List> cifrarCopia({
    required String uid,
    required List<int> dek,
    required List<int> claro,
    required DateTime creada,
  }) async {
    if (claro.length >= umbralAislado) {
      final bytes = Uint8List.fromList(claro);
      final dekCopia = List<int>.of(dek);
      return Isolate.run(
        () => CifradorDriveAesGcm()._cifrarCopiaEnHilo(
          uid: uid,
          dek: dekCopia,
          claro: bytes,
          creada: creada,
        ),
      );
    }
    return _cifrarCopiaEnHilo(uid: uid, dek: dek, claro: claro, creada: creada);
  }

  Future<Uint8List> _cifrarCopiaEnHilo({
    required String uid,
    required List<int> dek,
    required List<int> claro,
    required DateTime creada,
  }) async {
    final creadaIso = creada.toUtc().toIso8601String();
    final caja = await _aes.encrypt(
      claro,
      secretKey: SecretKey(dek),
      aad: utf8.encode('NUTRIAPP-DRIVE-v2:$uid:$creadaIso'),
    );
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': appCopia,
          'v': version,
          'uid': uid,
          'creada': creadaIso,
          // RA3-SEG-20: compresión señalizada fuera del criptograma.
          if (senalCompresionDe(claro) != null)
            'compresion': senalCompresionDe(claro),
          'dek_huella': await huellaDek(dek),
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
    if (archivo.length >= umbralAislado) {
      final bytes = Uint8List.fromList(archivo);
      final dekCopia = List<int>.of(dek);
      return Isolate.run(
        () => CifradorDriveAesGcm()._descifrarCopiaEnHilo(
          uid: uid,
          dek: dekCopia,
          archivo: bytes,
        ),
      );
    }
    return _descifrarCopiaEnHilo(uid: uid, dek: dek, archivo: archivo);
  }

  Future<({DateTime creada, Uint8List claro})> _descifrarCopiaEnHilo({
    required String uid,
    required List<int> dek,
    required List<int> archivo,
  }) async {
    final j = _json(archivo, appCopia, versiones: const {1, 2});
    if (j['uid'] != uid) {
      throw const CopiaDriveAlterada(
        'La copia de Drive pertenece a otra cuenta.',
      );
    }
    final v = (j['v'] as num).toInt();
    try {
      List<int> campo(String clave, {int? longitud}) {
        final valor = j[clave];
        if (valor is! String || valor.isEmpty) {
          throw const CopiaDriveAlterada();
        }
        final bytes = base64Decode(valor);
        if (longitud != null && bytes.length != longitud) {
          throw const CopiaDriveAlterada();
        }
        return bytes;
      }

      final creadaCruda = j['creada'];
      final creada =
          creadaCruda is String ? DateTime.tryParse(creadaCruda) : null;
      if (creada == null) throw const CopiaDriveAlterada();
      final claro = await _aes.decrypt(
        SecretBox(
          campo('datos'),
          nonce: campo('nonce', longitud: 12),
          mac: Mac(campo('mac', longitud: 16)),
        ),
        secretKey: SecretKey(dek),
        aad: v == versionLegada
            ? const <int>[]
            : utf8.encode('NUTRIAPP-DRIVE-v2:$uid:$creadaCruda'),
      );
      if (!senalCompresionValida(j['compresion'], claro)) {
        throw const CopiaDriveAlterada();
      }
      return (creada: creada, claro: Uint8List.fromList(claro));
    } on CopiaDriveAlterada {
      rethrow;
    } on Object {
      throw const CopiaDriveAlterada();
    }
  }

  /// Metadatos públicos del criptograma (sin datos clínicos).
  Map<String, Object?> metadatosCopia(List<int> archivo) {
    final j = _json(archivo, appCopia, versiones: const {1, 2});
    return {
      'v': j['v'],
      'uid': j['uid'] is String ? j['uid'] : null,
      'creada': j['creada'] is String ? j['creada'] : null,
      'dek_huella': j['dek_huella'] is String ? j['dek_huella'] : null,
      'compresion': j['compresion'] is String ? j['compresion'] : null,
    };
  }

  Map<String, Object?> _json(
    List<int> bytes,
    String app, {
    Set<int> versiones = const {2},
  }) {
    try {
      final j = jsonDecode(utf8.decode(bytes));
      if (j is! Map ||
          j['app'] != app ||
          !versiones.contains((j['v'] as num?)?.toInt())) {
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

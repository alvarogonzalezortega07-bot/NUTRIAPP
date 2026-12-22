import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/copias/cifrador_drive.dart';

void main() {
  final c = CifradorDriveAesGcm();
  const uid = 'uid_abc-1';
  final claro = utf8.encode(
    '{"perfil":{"peso":80},"nota":"dato clínico de prueba"}',
  );

  test('AES-256-GCM: ida y vuelta de la copia y del sobre', () async {
    final dek = c.nuevaDek();
    expect(dek, hasLength(32));
    final sobre = await c.envolverDek(uid: uid, dek: dek);
    expect(utf8.decode(sobre), isNot(contains('dato clínico')));
    final dek2 = await c.desenvolverDek(uid: uid, sobre: sobre);
    expect(dek2, dek);

    final archivo = await c.cifrarCopia(
      uid: uid,
      dek: dek,
      claro: claro,
      creada: DateTime.utc(2026, 12, 21, 10),
    );
    final texto = utf8.decode(archivo);
    expect(texto, isNot(contains('dato clínico')));
    expect(texto, contains('NUTRIAPP-DRIVE'));
    final abierto = await c.descifrarCopia(
      uid: uid,
      dek: dek,
      archivo: archivo,
    );
    expect(abierto.claro, claro);
    expect(abierto.creada.toUtc(), DateTime.utc(2026, 12, 21, 10));
  });

  test('un byte alterado del criptograma o del MAC se rechaza', () async {
    final dek = c.nuevaDek();
    final archivo = await c.cifrarCopia(
      uid: uid,
      dek: dek,
      claro: claro,
      creada: DateTime.utc(2026, 1, 1),
    );
    final j = jsonDecode(utf8.decode(archivo)) as Map<String, Object?>;
    final datos = base64Decode(j['datos']! as String);
    datos[0] = datos[0] ^ 0xff;
    j['datos'] = base64Encode(datos);
    expect(
      () => c.descifrarCopia(
        uid: uid,
        dek: dek,
        archivo: utf8.encode(jsonEncode(j)),
      ),
      throwsA(isA<CopiaDriveAlterada>()),
    );

    final mac = base64Decode(j['mac']! as String);
    mac[0] = mac[0] ^ 0x01;
    j['datos'] = base64Encode(
      base64Decode(
        (jsonDecode(utf8.decode(archivo)) as Map)['datos'] as String,
      ),
    );
    j['mac'] = base64Encode(mac);
    expect(
      () => c.descifrarCopia(
        uid: uid,
        dek: dek,
        archivo: utf8.encode(jsonEncode(j)),
      ),
      throwsA(isA<CopiaDriveAlterada>()),
    );
  });

  test('el sobre de otra cuenta no desenvuelve la DEK', () async {
    final dek = c.nuevaDek();
    final sobre = await c.envolverDek(uid: uid, dek: dek);
    expect(
      () => c.desenvolverDek(uid: 'otro_uid', sobre: sobre),
      throwsA(isA<CopiaDriveAlterada>()),
    );
  });

  test(
    'restauración cruzada: el sobre permite abrir la copia en otro dispositivo',
    () async {
      final origen = CifradorDriveAesGcm();
      final dek = origen.nuevaDek();
      final sobre = await origen.envolverDek(uid: uid, dek: dek);
      final archivo = await origen.cifrarCopia(
        uid: uid,
        dek: dek,
        claro: claro,
        creada: DateTime.utc(2026, 12, 21),
      );

      // Segundo dispositivo: no tiene la DEK local; solo el sobre y la copia.
      final destino = CifradorDriveAesGcm();
      final dekRemota = await destino.desenvolverDek(uid: uid, sobre: sobre);
      final abierto = await destino.descifrarCopia(
        uid: uid,
        dek: dekRemota,
        archivo: archivo,
      );
      expect(utf8.decode(abierto.claro), contains('peso'));
      expect(abierto.claro, Uint8List.fromList(claro));
    },
  );
}

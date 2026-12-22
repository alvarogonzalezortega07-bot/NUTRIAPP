import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/identidad/credencial_local.dart';

const _kdf = CredencialLocal(memoriaKiB: 64, pasadas: 1, enAislado: false);

void main() {
  test(
    'Argon2id deriva la credencial local y nunca guarda la contraseña',
    () async {
      final registro = await _kdf.crear('ana', 'contraseña-segura');
      expect(registro.kdf, 'Argon2id');
      expect(registro.sal.length, 16);
      expect(registro.derivado.length, 32);
      expect(registro.contieneContrasena, isFalse);
      final json = jsonEncode(registro.aJson());
      expect(json.contains('contraseña-segura'), isFalse);
      expect(await _kdf.verificar(registro, 'contraseña-segura'), isTrue);
      expect(await _kdf.verificar(registro, 'otra-clave'), isFalse);
    },
  );

  test('dos altas con la misma contraseña usan sales distintas', () async {
    final a = await _kdf.crear('ana', 'contraseña-segura');
    final b = await _kdf.crear('ana', 'contraseña-segura');
    expect(a.sal, isNot(b.sal));
    expect(a.derivado, isNot(b.derivado));
  });

  test('rechaza usuario vacío o contraseña corta', () async {
    expect(() => _kdf.crear('  ', 'contraseña-segura'), throwsArgumentError);
    expect(() => _kdf.crear('ana', 'corta'), throwsArgumentError);
  });
}

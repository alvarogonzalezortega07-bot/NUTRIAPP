import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/identidad/politica_copia.dart';

String _leer(String ruta) => File(ruta).readAsStringSync();

void _exigeExclusion(String xml, String domain, String path) {
  expect(
    xml.contains('domain="$domain"') && xml.contains('path="$path"'),
    isTrue,
    reason: 'Falta exclude domain=$domain path=$path',
  );
  final patron = RegExp(
    '<exclude\\s+domain="$domain"\\s+path="${RegExp.escape(path)}"\\s*/>',
  );
  expect(
    patron.hasMatch(xml),
    isTrue,
    reason: 'No está el exclude $domain $path',
  );
}

void main() {
  late String manifest;
  late String backup;
  late String extraction;

  setUpAll(() {
    manifest = _leer('android/app/src/main/AndroidManifest.xml');
    backup = _leer('android/app/src/main/res/xml/backup_rules.xml');
    extraction = _leer(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    );
  });

  test('el manifiesto activa Auto Backup y apunta a las reglas XML reales', () {
    expect(manifest.contains('android:allowBackup="true"'), isTrue);
    expect(manifest.contains('android:allowBackup="false"'), isFalse);
    expect(
      manifest.contains('android:fullBackupContent="@xml/backup_rules"'),
      isTrue,
    );
    expect(
      manifest.contains(
        'android:dataExtractionRules="@xml/data_extraction_rules"',
      ),
      isTrue,
    );
  });

  test(
    'backup_rules.xml excluye datos locales, originales y llave_auto.json',
    () {
      expect(
        backup.contains('<include '),
        isFalse,
        reason: 'Un include volvería a subir datos personales',
      );
      for (final path in [
        '.',
        'cuentas/',
        'cuentas/local/',
        'originales/',
        'llave_auto.json',
        'llave_respaldo.json',
        'modelos/',
      ]) {
        _exigeExclusion(backup, 'file', path);
      }
      _exigeExclusion(backup, 'sharedpref', '.');
      _exigeExclusion(backup, 'root', '.');
    },
  );

  test(
    'data_extraction_rules.xml excluye lo mismo en nube y transferencia',
    () {
      final nube = extraction.split('<device-transfer>').first;
      final transferencia = extraction.split('<device-transfer>').last;
      expect(nube.contains('<cloud-backup'), isTrue);
      expect(nube.contains('<include '), isFalse);
      expect(transferencia.contains('<include '), isFalse);

      for (final seccion in [nube, transferencia]) {
        for (final path in [
          '.',
          'cuentas/',
          'cuentas/local/',
          'cuentas/google/',
          'originales/',
          'llave_auto.json',
          'modelos/',
        ]) {
          _exigeExclusion(seccion, 'file', path);
        }
        _exigeExclusion(seccion, 'sharedpref', '.');
      }
    },
  );

  test('la política Dart y las rutas reales coinciden con las exclusiones', () {
    const p = PoliticaCopia.local;
    expect(p.directorioDatos, RutasCopia.local);
    expect(backup.contains('cuentas/local/'), isTrue);
    expect(extraction.contains('cuentas/local/'), isTrue);
    expect(
      p.excluyeDeCopiaSistema('${RutasCopia.local}/${RutasCopia.llaveAuto}'),
      isTrue,
    );
    expect(
      p.excluyeDeCopiaSistema(
        '${RutasCopia.local}/${RutasCopia.originales}/x.bin',
      ),
      isTrue,
    );
  });
}

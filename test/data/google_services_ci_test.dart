import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'google-services.json no se versiona y Gradle lo trata como opcional',
    () async {
      final gitignore = File('.gitignore').readAsStringSync();
      expect(gitignore, contains('android/app/google-services.json'));
      expect(gitignore, contains('google-services.json'));

      // CI de main puede crear el archivo en tiempo de ejecución a partir del
      // secreto GOOGLE_SERVICES_JSON_BASE64. Eso es correcto: el JSON no debe
      // estar en el índice de git, exista o no en el disco del runner.
      final tracked = await Process.run('git', [
        'ls-files',
        '--error-unmatch',
        'android/app/google-services.json',
      ]);
      expect(
        tracked.exitCode,
        isNot(0),
        reason: 'android/app/google-services.json no debe estar versionado',
      );

      final listed = await Process.run('git', [
        'ls-files',
        '**/google-services.json',
      ]);
      expect(
        listed.stdout.toString().trim(),
        isEmpty,
        reason: 'ningún google-services.json puede estar versionado',
      );

      if (File('android/app/google-services.json').existsSync()) {
        final ignored = await Process.run('git', [
          'check-ignore',
          '-q',
          'android/app/google-services.json',
        ]);
        expect(
          ignored.exitCode,
          0,
          reason: 'si CI inyecta el JSON, debe seguir ignorado por git',
        );
      }

      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('google-services.json'));
      expect(gradle, contains('com.google.gms.google-services'));
      expect(gradle, contains('exists()'));

      final settings = File('android/settings.gradle.kts').readAsStringSync();
      expect(settings, contains('com.google.gms.google-services'));
      expect(settings, contains('apply false'));

      final ci = File('.github/workflows/ci.yml').readAsStringSync();
      expect(ci, contains('GOOGLE_SERVICES_JSON_BASE64'));
      // Fase 0 (QA-01): las ramas/PR ya no reciben el secreto; compilan en
      // modo local. Solo main (ci.yml) lo inyecta.
      expect(
        File('.github/workflows/ci-pr.yml').readAsStringSync(),
        isNot(contains('GOOGLE_SERVICES_JSON_BASE64')),
      );
      expect(
        File('.github/scripts/inyectar_google_services.sh').readAsStringSync(),
        contains('GOOGLE_SERVICES_JSON_BASE64'),
      );
    },
  );
}

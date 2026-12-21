import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('google-services.json no se versiona y Gradle lo trata como opcional', () {
    final gitignore = File('.gitignore').readAsStringSync();
    expect(gitignore, contains('android/app/google-services.json'));
    expect(File('android/app/google-services.json').existsSync(), isFalse);

    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('google-services.json'));
    expect(gradle, contains('com.google.gms.google-services'));
    expect(gradle, contains('exists()'));

    final settings = File('android/settings.gradle.kts').readAsStringSync();
    expect(settings, contains('com.google.gms.google-services'));
    expect(settings, contains('apply false'));

    final ci = File('.github/workflows/ci.yml').readAsStringSync();
    expect(ci, contains('GOOGLE_SERVICES_JSON_BASE64'));
    expect(File('.github/scripts/inyectar_google_services.sh').readAsStringSync(),
        contains('GOOGLE_SERVICES_JSON_BASE64'));
  });
}

/// Guardas de regresión Fase 6D (QA-05…QA-23 salvo QA-18/QA-24).
/// Comportamiento donde se puede (manifiesto del actualizador) e
/// invariantes de repositorio donde el fallo era de configuración.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';

String _leer(String ruta) => File(ruta).readAsStringSync();

Map<String, Object?> _manifiesto({
  String apk =
      'https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app-release.apk',
  int tamano = 136000000,
  String? firma,
  bool sinFirma = false,
}) =>
    {
      'version': '0.1.364',
      'build': 364,
      'apk': apk,
      'tamano': tamano,
      'sha256': 'a' * 64,
      if (!sinFirma) 'firma_sha256': firma ?? 'b' * 64,
    };

void main() {
  group('QA-10/QA-12 manifiesto del actualizador (comportamiento)', () {
    test('manifiesto válido de GitHub se acepta', () {
      expect(VersionDisponible.deJson(_manifiesto()), isNotNull);
    });
    test('host no fijado se rechaza aunque sea https', () {
      expect(
        VersionDisponible.deJson(
            _manifiesto(apk: 'https://evil.example/app.apk')),
        isNull,
      );
      expect(
        VersionDisponible.deJson(
            _manifiesto(apk: 'https://github.com.evil.example/app.apk')),
        isNull,
      );
    });
    test('sin firma_sha256 se rechaza', () {
      expect(VersionDisponible.deJson(_manifiesto(sinFirma: true)), isNull);
      expect(VersionDisponible.deJson(_manifiesto(firma: 'corta')), isNull);
    });
    test('tamaño fuera de cota se rechaza', () {
      expect(VersionDisponible.deJson(_manifiesto(tamano: 0)), isNull);
      expect(
        VersionDisponible.deJson(
            _manifiesto(tamano: VersionDisponible.maxApkBytes + 1)),
        isNull,
      );
    });
  });

  group('QA-05/QA-06/QA-09 gobierno y reproducibilidad', () {
    test('CODEOWNERS protege .github y android', () {
      final t = _leer('.github/CODEOWNERS');
      expect(t, contains('.github/'));
      expect(t, contains('android/'));
    });
    test('toolchain fijado: Flutter, Gradle, SDK/NDK', () {
      expect(_leer('.flutter-version').trim(), '3.50.4');
      expect(_leer('android/gradle/wrapper/gradle-wrapper.properties'),
          contains('gradle-9.5.0'));
      final gradle = _leer('android/app/build.gradle.kts');
      expect(gradle, contains('compileSdk = 36'));
      expect(gradle, contains('targetSdk = 36'));
      expect(gradle, contains('ndkVersion = "28.2.13676358"'));
      expect(gradle, isNot(contains('flutter.compileSdkVersion')));
    });
    test('QA-06 android completa sin flutter create: temas y raíz Gradle', () {
      // Sin «flutter create» en CI, todo recurso referenciado por el
      // manifiesto debe estar versionado o el enlace de recursos falla.
      for (final ruta in [
        'android/build.gradle.kts',
        'android/app/src/main/res/values/styles.xml',
        'android/app/src/main/res/values-night/styles.xml',
        'android/app/src/main/res/drawable/launch_background.xml',
        'android/app/src/main/res/drawable-v21/launch_background.xml',
        'android/app/src/debug/AndroidManifest.xml',
        'android/app/src/profile/AndroidManifest.xml',
      ]) {
        expect(File(ruta).existsSync(), isTrue, reason: ruta);
      }
    });
    test('Dependabot vigila actions, pub y gradle sin tocar el runtime IA', () {
      final t = _leer('.github/dependabot.yml');
      expect(t, contains('github-actions'));
      expect(t, contains('flutter_edge_ai'));
    });
    test('docs de gobierno documentan checks obligatorios', () {
      final t = _leer('docs/GOBIERNO_Y_CI.md');
      expect(t, contains('calidad'));
      expect(t, contains('validar'));
      expect(t, contains('Code Owners'));
    });
  });

  group('QA-14/QA-15/QA-16 tests', () {
    test('existen tests Kotlin del actualizador y junit declarado', () {
      expect(
        File('android/app/src/test/kotlin/es/nutriapp/nutriapp/'
                'VerificacionActualizacionTest.kt')
            .existsSync(),
        isTrue,
      );
      expect(_leer('android/app/build.gradle.kts'), contains('junit:junit'));
    });
    test('QA-15 ratchet: las lecturas de fuente en tests no crecen', () {
      var lecturas = 0;
      for (final f in Directory('test')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        lecturas += 'readAsStringSync'.allMatches(f.readAsStringSync()).length;
        lecturas += 'readAsBytesSync'.allMatches(f.readAsStringSync()).length;
      }
      // Techo al cerrar QA-15 (53 previas + esta guarda = 58 ocurrencias). Solo puede bajar:
      // los tests nuevos prueban comportamiento, no cadenas de fuente,
      // salvo invariantes de CI/configuración documentadas.
      expect(lecturas, lessThanOrEqualTo(58));
    });
    test('QA-16 golden versionado existe y se compara', () {
      expect(File('test/presentation/goldens/marca_qa16.png').existsSync(),
          isTrue);
      expect(_leer('test/presentation/golden_fase6d_test.dart'),
          contains('matchesGoldenFile'));
    });
  });

  group('QA-17 E2E con datos y negativos', () {
    test('script siembra datos y prueba hash/tamaño/downgrade', () {
      final t = _leer('e2e/prueba_actualizacion.sh');
      expect(t, contains('semilla_e2e'));
      expect(t, contains('Negativo hash'));
      expect(t, contains('Negativo downgrade'));
      expect(_leer('e2e/servidor_lento.py'), contains('Content-Range'));
    });
  });

  group('QA-19/QA-20/QA-21/QA-22/QA-23 deuda', () {
    test('QA-19 archive fijado, sin any', () {
      final t = _leer('pubspec.yaml');
      expect(t, isNot(contains('archive: any')));
      expect(t, contains('archive: ^4.7.1'));
      expect(_leer('docs/DEPENDENCIAS.md'), contains('share_plus'));
    });
    test('QA-20 versión única = producción vigente', () {
      expect(_leer('pubspec.yaml'), contains('version: 0.1.363+363'));
    });
    test('QA-21 R8 y shrink activos en release', () {
      final t = _leer('android/app/build.gradle.kts');
      expect(t, contains('isMinifyEnabled = true'));
      expect(t, contains('isShrinkResources = true'));
    });
    test('QA-22 CLAUDE solo reglas; historial aparte; ratchet de tamaño', () {
      expect(_leer('CLAUDE.md').split('\n').length, lessThan(80));
      expect(File('docs/HISTORIAL_CLAUDE.md').existsSync(), isTrue);
      // Ningún archivo Dart supera el mayor actual (ajustes.dart, 2237
      // líneas tras fusionar 6C antes que 6D: nueva línea base de
      // integración; el techo solo puede bajar desde aquí).
      var mayor = 0;
      for (final f in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final n = f.readAsLinesSync().length;
        if (n > mayor) mayor = n;
      }
      expect(mayor, lessThanOrEqualTo(2237));
    });
    test('QA-23 sin bytecode versionado y firebase documentado', () {
      expect(_leer('.gitignore'), contains('__pycache__/'));
      expect(_leer('docs/GOBIERNO_Y_CI.md'), contains('firebase/'));
    });
    test('QA-07 lintVital solo desactivado en complementos', () {
      final t = _leer('android/app/build.gradle.kts');
      expect(t, contains('name != "app"'));
    });
  });
}

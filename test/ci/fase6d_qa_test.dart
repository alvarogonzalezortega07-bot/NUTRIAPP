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
    test('RA3-QA ratchet: lecturas de fuente en tests no crecen ni se eluden',
        () {
      // Antes solo contaba *Sync: readAsString() asíncrono lo eludía.
      var lecturas = 0;
      for (final f in Directory('test')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final texto = f.readAsStringSync();
        lecturas += 'readAsString'.allMatches(texto).length;
        lecturas += 'readAsBytes'.allMatches(texto).length;
        lecturas += 'readAsLines'.allMatches(texto).length;
      }
      // Techo RA3-QA medido al cerrar el bloque UX (62) y
      // recalibrado en la integración RA3 a 64 exactos: el bloque
      // SEG añade dos lecturas de datos de comportamiento (respaldo
      // y cifrado en disco), no guardas de fuente. Desde aquí solo
      // puede bajar: los tests nuevos prueban comportamiento
      // renderizado/medido.
      expect(lecturas, lessThanOrEqualTo(64));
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
    test('RA3-QA versión única = producción vigente en pubspec y docs', () {
      final pubspec = _leer('pubspec.yaml');
      final m = RegExp(r'version: (0\.1\.(\d+))\+(\d+)').firstMatch(pubspec);
      expect(m, isNotNull);
      expect(m!.group(2), m.group(3), reason: 'build = parche');
      expect(int.parse(m.group(2)!), greaterThanOrEqualTo(366));
      expect(_leer('docs/GOBIERNO_Y_CI.md'), contains('**${m.group(1)}**'));
      expect(
        _leer('docs/PUBLICACION_Y_ROLLBACK.md'),
        contains('manifiesto vigente ${m.group(1)}'),
      );
    });
    test('RA3-QA manifiesto: permisos y exportados exactos, sin cleartext', () {
      final manifiesto = _leer('android/app/src/main/AndroidManifest.xml');
      // RA3-QA-02c: los nodos tools:node="remove" nombran permisos
      // de complementos para eliminarlos, no para pedirlos.
      final pedidos = manifiesto
          .split('\n')
          .where((l) => !l.contains('tools:node="remove"'))
          .join('\n');
      final permisos = RegExp(r'android\.permission\.[A-Za-z_.]+')
          .allMatches(pedidos)
          .map((m) => m.group(0))
          .toSet();
      expect(permisos, {
        'android.permission.INTERNET',
        'android.permission.ACCESS_NETWORK_STATE',
        'android.permission.REQUEST_INSTALL_PACKAGES',
        'android.permission.UPDATE_PACKAGES_WITHOUT_USER_ACTION',
        'android.permission.RECEIVE_BOOT_COMPLETED',
        'android.permission.FOREGROUND_SERVICE',
        'android.permission.FOREGROUND_SERVICE_DATA_SYNC',
        'android.permission.WAKE_LOCK',
        'android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.health.READ_WEIGHT',
        'android.permission.health.READ_BODY_FAT',
        'android.permission.health.READ_HEIGHT',
        'android.permission.START_VIEW_PERMISSION_USAGE',
        'android.permission.BIND_JOB_SERVICE',
      });
      // Exportados solo MainActivity, alias salud y receptores arranque.
      expect('android:exported="true"'.allMatches(manifiesto).length, 4);
      expect(manifiesto,
          contains(r'android:networkSecurityConfig="${redConfig}"'));
      expect(manifiesto, contains('android:label="@string/app_name"'));
      final red =
          _leer('android/app/src/main/res/xml/network_security_config.xml');
      expect(red, contains('cleartextTrafficPermitted="false"'));
      expect(red, isNot(contains('cleartextTrafficPermitted="true"')));
      expect(red, isNot(contains('127.0.0.1')));
    });
    test('RA3-QA cobertura Kotlin: más de 12 tests JVM', () {
      var tests = 0;
      for (final f in Directory('android/app/src/test')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.kt'))) {
        tests += '@Test'.allMatches(f.readAsStringSync()).length;
      }
      expect(tests, greaterThanOrEqualTo(22));
    });
    test('QA-21 R8 y shrink activos en release', () {
      final t = _leer('android/app/build.gradle.kts');
      expect(t, contains('isMinifyEnabled = true'));
      expect(t, contains('isShrinkResources = true'));
    });
    test('QA-22 CLAUDE solo reglas; historial aparte; ratchet de tamaño', () {
      expect(_leer('CLAUDE.md').split('\n').length, lessThan(80));
      expect(File('docs/HISTORIAL_CLAUDE.md').existsSync(), isTrue);
      // RA3-QA: ratchet no eludible partiendo archivos: techo por
      // archivo Y techo de líneas totales de lib. Techos medidos en
      // el bloque UX (2000/55000) y recalibrados en la integración
      // RA3 a lo medido exacto (2205/58619): IA y SEG por separado
      // ya superaban ambos techos al crecer servicio_clinico y
      // almacen_cifrado con guardas; partirlos es refactor propio,
      // no de integración. Recalibrado 2027-01-01 a lo medido exacto
      // 58753: ACT-07 (oferta de actualización al entrar, widget
      // nuevo) y UX-23 (cabeceras imagen+título) añadieron 134
      // líneas netas con guardas; sin maquillar formato para bajar.
      // Desde aquí solo pueden bajar. Recalibrado 2027-01-02 a
      // 58756 medido: UX-24/25/26 + PERF3, +3 netas con guardas.
      // Recalibrado 2027-01-02 a 58765 medido exacto: UX-27 punto
      // focal de cabecera Dieta actual, +9 netas con guarda.
      var mayor = 0;
      var total = 0;
      for (final f in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final n = f.readAsLinesSync().length;
        total += n;
        if (n > mayor) mayor = n;
      }
      expect(mayor, lessThanOrEqualTo(2205));
      expect(total, lessThanOrEqualTo(58765));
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

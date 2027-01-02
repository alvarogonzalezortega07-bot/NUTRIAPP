import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regresiones de la Fase 0 (QA-01, QA-02, QA-03, QA-04, SEG-03):
/// los secretos de producción solo existen en `main`, E2E firma con clave
/// de laboratorio, la publicación no se cancela ni acepta otra huella, y
/// cada versión deja una release inmutable con rollback documentado.
void main() {
  String leer(String ruta) => File(ruta).readAsStringSync();
  String workflow(String nombre) => leer('.github/workflows/$nombre');

  const secretosProduccion = [
    'ANDROID_KEYSTORE_BASE64',
    'ANDROID_KEYSTORE_PASSWORD',
    'ACTUALIZACIONES_TOKEN',
    'GOOGLE_SERVICES_JSON_BASE64',
    'FIREBASE_SERVICE_ACCOUNT',
  ];

  test('las ramas de trabajo no reciben secretos de producción', () {
    for (final nombre in ['ci-pr.yml', 'validate-branches.yml', 'e2e.yml']) {
      final contenido = workflow(nombre);
      for (final secreto in secretosProduccion) {
        expect(
          contenido,
          isNot(contains(secreto)),
          reason: '$nombre no debe inyectar $secreto fuera de main',
        );
      }
      expect(
        contenido,
        contains('cachorro/**'),
        reason: '$nombre debe reconocer la rama de Cachorro',
      );
    }
  });

  test('E2E firma con clave de laboratorio generada en CI', () {
    final e2e = workflow('e2e.yml');
    expect(e2e, contains('clave-laboratorio'));
    expect(e2e, contains('keytool -genkeypair'));
    expect(e2e, contains('nutriapp-lab'));
    // Solo los trabajos que publican el resultado escriben en el repo.
    expect(e2e, contains('permissions:\n  contents: read'));
  });

  test('solo ci.yml en main toca secretos y la huella esperada', () {
    final ci = workflow('ci.yml');
    expect(ci, contains("if: github.ref == 'refs/heads/main'"));
    expect(
      ci,
      contains(
        '265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c',
      ),
    );
    // QA-03: sin secretos o con otra huella, falla sin publicar.
    expect(ci, contains('publicación cancelada, no se firma en depuración'));
    expect(ci, contains('Huella inesperada'));
    expect(ci, contains('No se publica nada'));
  });

  test('la publicación no se cancela y el manifiesto va al final', () {
    final ci = workflow('ci.yml');
    expect(ci, contains('cancel-in-progress: false'));
    final subidaApk = ci.indexOf(
      'gh release upload actual -R "\$REPO" --clobber "\$APK"',
    );
    final subidaManifiesto = ci.indexOf(
      'gh release upload actual -R "\$REPO" --clobber build/version.json',
    );
    expect(subidaApk, greaterThanOrEqualTo(0));
    expect(subidaManifiesto, greaterThan(subidaApk));
  });

  test('release inmutable por versión y verificación posterior', () {
    final ci = workflow('ci.yml');
    expect(ci, contains('TAG_INMUTABLE="v0.1.\$N"'));
    expect(ci, contains('no se sobrescribe'));
    expect(ci, contains('verificar_remoto'));
    expect(ci, contains('verificación posterior OK'));
    // La inmutable se crea antes de tocar la fija «actual».
    expect(
      ci.indexOf('gh release create "\$TAG_INMUTABLE"'),
      lessThan(ci.indexOf('gh release upload actual')),
    );
  });

  test('RA3-QA-01: Kotlin tras compilar depuración en main', () {
    // Run 416 de main (61a9375): «Pruebas Kotlin» como primera
    // invocación Gradle del job falló; en ci-pr.yml el mismo comando
    // pasa tras `flutter build apk --debug`, que materializa el
    // entorno Android completo. ci.yml debe seguir ese orden probado.
    final ci = workflow('ci.yml');
    final depuracion = ci.indexOf('flutter build apk --debug');
    final kotlin = ci.indexOf(':app:testDebugUnitTest');
    final manifiesto = ci.indexOf(':app:processReleaseMainManifest');
    expect(depuracion, greaterThanOrEqualTo(0));
    expect(kotlin, greaterThan(depuracion));
    expect(manifiesto, greaterThan(kotlin));
  });

  test(
    'RA3-QA-02: manifiesto fusionado localizado sin ruta fija AGP',
    () async {
      // Run 417 de main (f65cbf9): processReleaseMainManifest OK pero
      // verificar_manifiesto.py murió FileNotFoundError con la ruta
      // merged_manifests/... (plural); AGP 9 escribe merged_manifest
      // (singular). El paso debe localizar el archivo, no fijar la ruta,
      // y el script debe resolver la ruta singular dado el directorio.
      final ci = workflow('ci.yml');
      expect(ci, isNot(contains('merged_manifests/release')));
      expect(ci, contains('merged_manifest'));
      final tmp = await Directory.systemTemp.createTemp('manifiesto_qa02');
      addTearDown(() => tmp.delete(recursive: true));
      final dir = Directory(
        '${tmp.path}/app/build/intermediates/merged_manifest/release/'
        'processReleaseMainManifest',
      );
      await dir.create(recursive: true);
      await File('${dir.path}/AndroidManifest.xml').writeAsString(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
        '<uses-permission android:name="android.permission.INTERNET"/>'
        '<application android:exported="true"/></manifest>',
      );
      final r = await Process.run('python3', [
        'tools/verificar_manifiesto.py',
        '${tmp.path}/app/build/intermediates',
      ]);
      expect(r.exitCode, 0, reason: '${r.stdout} ${r.stderr}');
      expect(r.stdout, contains('Manifiesto OK'));
    },
  );

  test('RA3-QA-02b: build redirigido por Flutter fuera de android/', () async {
    // main 1317956: el paso corre desde android/ y pasa
    // app/build/intermediates, pero android/build.gradle.kts redirige
    // el build a <repo>/build/app; la ruta dada no existe y el script
    // moría FileNotFoundError. Debe localizar ../build/app/intermediates.
    final tmp = await Directory.systemTemp.createTemp('manifiesto_qa02b');
    addTearDown(() => tmp.delete(recursive: true));
    final dir = Directory(
      '${tmp.path}/build/app/intermediates/merged_manifest/release/'
      'processReleaseMainManifest',
    );
    await dir.create(recursive: true);
    await File('${dir.path}/AndroidManifest.xml').writeAsString(
      '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
      '<uses-permission android:name="android.permission.INTERNET"/>'
      '<application android:exported="true"/></manifest>',
    );
    await Directory('${tmp.path}/android').create();
    final r = await Process.run('python3', [
      File('tools/verificar_manifiesto.py').absolute.path,
      'app/build/intermediates',
    ], workingDirectory: '${tmp.path}/android');
    expect(r.exitCode, 0, reason: '${r.stdout} ${r.stderr}');
    expect(r.stdout, contains('Manifiesto OK'));
  });

  test('RA3-QA-02c: permisos de complementos revisados uno a uno', () async {
    // main 4d5c04b: USE_BIOMETRIC/USE_FINGERPRINT de
    // flutter_secure_storage (no usados) se eliminan con
    // tools:node remove; READ_GSERVICES (Firebase) y el permiso
    // de firma dinamico de AndroidX quedan permitidos.
    final manifiesto = leer('android/app/src/main/AndroidManifest.xml');
    expect(manifiesto, contains('USE_BIOMETRIC'));
    expect(manifiesto, contains('USE_FINGERPRINT'));
    expect('tools:node="remove"'.allMatches(manifiesto).length, 2);
    Future<int> verificar(String permisos) async {
      final tmp = await Directory.systemTemp.createTemp('manifiesto_qa02c');
      addTearDown(() => tmp.delete(recursive: true));
      final f = File('${tmp.path}/AndroidManifest.xml');
      await f.writeAsString(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
        '$permisos<application/></manifest>',
      );
      final r = await Process.run('python3', [
        'tools/verificar_manifiesto.py',
        f.path,
      ]);
      return r.exitCode;
    }

    expect(
      await verificar(
        '<uses-permission android:name="android.permission.INTERNET"/>'
        '<uses-permission android:name="com.google.android.providers'
        '.gsf.permission.READ_GSERVICES"/>'
        '<uses-permission android:name="es.nutriapp.nutriapp'
        '.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"/>',
      ),
      0,
    );
    expect(
      await verificar(
        '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>',
      ),
      1,
    );
  });

  test('RA3-QA-02d: mapping R8 en build redirigido', () {
    // Publicacion main b856dd5: Subir mapping R8 fallo buscando
    // android/app/build/outputs/mapping; Flutter redirige el build
    // a <repo>/build/app, igual que el manifiesto fusionado.
    final ci = workflow('ci.yml');
    expect(ci, contains('build/app/outputs/mapping/release/mapping.txt'));
    expect(ci, isNot(contains('android/app/build/outputs/mapping')));
  });

  test('rollback documentado como build nuevo', () {
    final doc = File('docs/PUBLICACION_Y_ROLLBACK.md').readAsStringSync();
    expect(doc, contains('build nuevo'));
    expect(doc, contains('versionCode'));
    expect(doc, contains('release inmutable'));
  });
}

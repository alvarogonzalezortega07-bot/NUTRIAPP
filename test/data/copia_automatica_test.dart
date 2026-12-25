import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/dieta/repositorio_planes_cifrado.dart';
import 'package:nutriapp/data/perfil/repositorio_perfil_cifrado.dart';

import '../apoyo.dart';

const _cifrador = CifradorCopiasArgon2(
  memoriaKiB: 64,
  pasadas: 1,
  enAislado: false,
);

AlmacenCifrado _almacen(Directory d, AlmacenClave k) => AlmacenCifrado(
      clave: k,
      directorio: () async => d,
      cifradorRespaldo: _cifrador,
    );

/// Copia la carpeta como lo haría la copia automática de Android.
void _copiarCarpeta(Directory de, Directory a) {
  for (final e in de.listSync(recursive: true)) {
    final rel = e.path.substring(de.path.length);
    if (e is Directory) {
      Directory('${a.path}$rel').createSync(recursive: true);
    } else if (e is File) {
      File('${a.path}$rel').parent.createSync(recursive: true);
      e.copySync('${a.path}$rel');
    }
  }
}

void main() {
  late Directory a;
  late Directory b;
  setUp(() {
    a = Directory.systemTemp.createTempSync('auto_a');
    b = Directory.systemTemp.createTempSync('auto_b');
  });
  tearDown(() {
    a.deleteSync(recursive: true);
    b.deleteSync(recursive: true);
  });

  test(
    'historial automático: cada cambio conserva la versión anterior (máx. 10)',
    () async {
      final s = _almacen(a, AlmacenClaveMemoria());
      for (var i = 0; i < 15; i++) {
        await s.guardar('perfil', {'peso': 80 + i});
      }
      final v = await s.versiones('perfil');
      expect(v.length, AlmacenCifrado.versionesHistorial);
      expect(await s.leer('perfil'), {'peso': 94});
      // Solo los documentos principales cuentan como datos.
      expect(await s.nombres(), ['perfil']);
    },
  );

  test('archivo dañado: se recupera solo la última versión válida', () async {
    final s = _almacen(a, AlmacenClaveMemoria());
    await s.guardar('perfil', {'peso': 80});
    await s.guardar('perfil', {'peso': 79});
    File('${a.path}/perfil.cifrado').writeAsStringSync('dañado');
    expect(await s.leer('perfil'), {'peso': 80});
    // El archivo principal queda reparado.
    expect(await s.leer('perfil'), {'peso': 80});
  });

  test('sin clave y con datos: nunca se crea una clave nueva', () async {
    final s = _almacen(a, AlmacenClaveMemoria());
    await s.guardar('perfil', {'peso': 80});
    final nueva = _almacen(a, AlmacenClaveMemoria());
    expect(await nueva.estado(), EstadoClave.irrecuperable);
    await expectLater(
      nueva.guardar('perfil', {'peso': 1}),
      throwsA(isA<ClaveNoDisponible>()),
    );
    // Los datos originales siguen intactos.
    expect(await s.leer('perfil'), {'peso': 80});
  });

  test(
    'tablet nueva: copia automática + contraseña recupera todos los datos',
    () async {
      final s = _almacen(a, AlmacenClaveMemoria());
      expect(await s.estado(), EstadoClave.sinDatos);
      await RepositorioPerfilCifrado(s).guardar(perfilCompletoPrueba);
      final planes = RepositorioPlanesCifrado(s);
      await servicioDietasPrueba(
        RepositorioPerfilCifrado(s),
        planes,
      ).generar(noviembre2026());
      expect(await s.protegida(), isFalse);
      await s.proteger('contraseña-segura');
      expect(await s.protegida(), isTrue);
      expect(await s.estado(), EstadoClave.lista);

      // Android restaura la carpeta en otra tablet; el Keystore no viaja.
      _copiarCarpeta(a, b);
      final t = _almacen(b, AlmacenClaveMemoria());
      expect(await t.estado(), EstadoClave.requiereContrasena);
      expect(await t.recuperar('otra'), isFalse);
      expect(await t.estado(), EstadoClave.requiereContrasena);
      expect(await t.recuperar('contraseña-segura'), isTrue);
      expect(await t.estado(), EstadoClave.lista);
      expect(
        (await RepositorioPerfilCifrado(t).cargar())!.aJson(),
        perfilCompletoPrueba.aJson(),
      );
      final p = await RepositorioPlanesCifrado(t).listar();
      expect(p.single.id, '2026_11_v1');
      // Y se puede seguir guardando con normalidad.
      await RepositorioPerfilCifrado(t).guardar(perfilCompletoPrueba);
    },
  );

  test('empezar de cero aparta los datos sin borrarlos', () async {
    final s = _almacen(a, AlmacenClaveMemoria());
    await s.guardar('perfil', {'peso': 80});
    final nueva = _almacen(a, AlmacenClaveMemoria());
    await nueva.empezarDeCero();
    expect(await nueva.estado(), EstadoClave.sinDatos);
    final apartados = a.listSync().whereType<Directory>().where(
          (d) => d.path.contains('apartado_'),
        );
    expect(
      apartados.single.listSync().any((f) => f.path.endsWith('perfil.cifrado')),
      isTrue,
    );
  });

  test(
      'SEG-01 llave_auto.json heredado se migra con rotación y desaparece',
      () async {
    final clave = AlmacenClaveMemoria();
    final origen = _almacen(a, clave);
    await RepositorioPerfilCifrado(origen).guardar(perfilCompletoPrueba);
    expect(File('${a.path}/llave_auto.json').existsSync(), isFalse);
    // Fixture sintético heredado: clave en claro junto a los datos.
    final antigua = await clave.leer();
    File('${a.path}/llave_auto.json').writeAsStringSync(
      '{"v":1,"clave":"${base64Encode(antigua!)}"}',
    );
    final destino = _almacen(a, clave);
    expect(
      (await RepositorioPerfilCifrado(destino).cargar())!.aJson(),
      perfilCompletoPrueba.aJson(),
    );
    expect(File('${a.path}/llave_auto.json').existsSync(), isFalse);
    expect(await clave.leer(), isNot(antigua));
  });

  test('SEG-01 extraer los archivos sin Keystore no descifra', () async {
    final origen = _almacen(a, AlmacenClaveMemoria());
    await origen.guardar('perfil', {'peso': 80});
    _copiarCarpeta(a, b);
    final extraido = _almacen(b, AlmacenClaveMemoria());
    expect(await extraido.estado(), EstadoClave.irrecuperable);
    await expectLater(
      extraido.leer('perfil'),
      throwsA(isA<ClaveNoDisponible>()),
    );
  });
}

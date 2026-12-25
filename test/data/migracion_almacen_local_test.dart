import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/identidad/migracion_almacen_local.dart';
import 'package:nutriapp/data/identidad/rutas_almacen.dart';
import 'package:nutriapp/data/perfil/repositorio_perfil_cifrado.dart';
import 'package:nutriapp/domain/identidad/politica_copia.dart';

import '../apoyo.dart';

void main() {
  late Directory raiz;

  setUp(() => raiz = Directory.systemTemp.createTempSync('migra_local'));
  tearDown(() => raiz.deleteSync(recursive: true));

  test(
    'migra datos y originales a cuentas/local; llave_auto heredado se rota y borra',
    () async {
      final clave = AlmacenClaveMemoria();
      final legado = AlmacenCifrado(
        clave: clave,
        directorio: () async => raiz,
      );
      await RepositorioPerfilCifrado(legado).guardar(perfilCompletoPrueba);
      await legado.guardarBinario('informe_1', utf8.encode('pdf-sintetico'));
      File('${raiz.path}/llave_auto.json').writeAsStringSync(
        jsonEncode({'v': 1, 'clave': base64Encode((await clave.leer())!)}),
      );
      Directory('${raiz.path}/modelos').createSync();
      File('${raiz.path}/modelos/marcador.txt').writeAsStringSync('modelo');
      expect(File('${raiz.path}/llave_auto.json').existsSync(), isTrue);
      expect(File('${raiz.path}/perfil.cifrado').existsSync(), isTrue);

      final local = await RutasAlmacen.prepararLocal(raiz: raiz);
      expect(local.path.endsWith('cuentas/local'), isTrue);
      expect(File('${local.path}/perfil.cifrado').existsSync(), isTrue);
      expect(File('${local.path}/llave_auto.json').existsSync(), isTrue);
      expect(
        File('${local.path}/originales/informe_1.bin').existsSync(),
        isTrue,
      );
      expect(File('${raiz.path}/perfil.cifrado').existsSync(), isFalse);
      expect(File('${raiz.path}/llave_auto.json').existsSync(), isFalse);
      expect(
        File('${raiz.path}/modelos/marcador.txt').readAsStringSync(),
        'modelo',
      );

      final abierto = AlmacenCifrado(
        clave: clave,
        directorio: () async => local,
      );
      expect(
        (await RepositorioPerfilCifrado(abierto).cargar())!.aJson(),
        perfilCompletoPrueba.aJson(),
      );
      expect(File('${local.path}/llave_auto.json').existsSync(), isFalse);
      expect(
        utf8.decode((await abierto.leerBinario('informe_1'))!),
        'pdf-sintetico',
      );
    },
  );

  test(
      'la migración de carpetas es idempotente (la rotación SEG-01 va después)',
      () async {
    File('${raiz.path}/llave_auto.json').writeAsStringSync(
      jsonEncode({'v': 1, 'clave': base64Encode(List<int>.filled(32, 7))}),
    );
    File('${raiz.path}/perfil.cifrado').writeAsStringSync('cifrado-sintetico');
    await MigracionAlmacenLocal.aplicar(raiz);
    await MigracionAlmacenLocal.aplicar(raiz);
    final local = RutasAlmacen.directorioLocal(raiz);
    expect(File('${local.path}/llave_auto.json').existsSync(), isTrue);
    expect(
      File('${local.path}/perfil.cifrado').readAsStringSync(),
      'cifrado-sintetico',
    );
    expect(
      File('${raiz.path}/cuentas/migracion_local_v1.json').existsSync(),
      isTrue,
    );
  });

  test(
    'SEG-01 si el Keystore falla, llave_auto heredado migra y se borra',
    () async {
      final clave = AlmacenClaveMemoria();
      final legado = AlmacenCifrado(
        clave: clave,
        directorio: () async => raiz,
      );
      await legado.guardar('perfil', {'edad': 41});
      File('${raiz.path}/llave_auto.json').writeAsStringSync(
        jsonEncode({'v': 1, 'clave': base64Encode((await clave.leer())!)}),
      );
      final local = await RutasAlmacen.prepararLocal(raiz: raiz);
      final fallona = _ClaveQueFalla(await clave.leer());
      final b = AlmacenCifrado(
        clave: fallona,
        directorio: () async => local,
      );
      expect(await b.leer('perfil'), {'edad': 41});
      expect(File('${local.path}/llave_auto.json').existsSync(), isFalse);
    },
  );

  test(
    'las rutas locales migradas quedan excluidas de la copia del sistema',
    () async {
      File('${raiz.path}/llave_auto.json').writeAsStringSync('{}');
      await MigracionAlmacenLocal.aplicar(raiz);
      const p = PoliticaCopia.local;
      expect(p.excluyeDeCopiaSistema('cuentas/local/llave_auto.json'), isTrue);
      expect(
        p.excluyeDeCopiaSistema('cuentas/google/uid1/perfil.cifrado'),
        isTrue,
      );
    },
  );
}

class _ClaveQueFalla implements AlmacenClave {
  _ClaveQueFalla(this._real);
  final List<int>? _real;
  @override
  Future<List<int>?> leer() async => throw StateError('Keystore no disponible');
  @override
  Future<void> escribir(List<int> clave) async {
    if (_real == null) throw StateError('Keystore no disponible');
  }

  @override
  Future<void> borrar() async {}
}

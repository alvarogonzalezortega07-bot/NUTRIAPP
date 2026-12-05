import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/perfil/repositorio_perfil_cifrado.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('nutriapp_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  AlmacenCifrado almacen(AlmacenClave clave) =>
      AlmacenCifrado(clave: clave, directorio: () async => dir);

  test('guarda cifrado y recupera el mismo contenido', () async {
    final a = almacen(AlmacenClaveMemoria());
    await a.guardar('prueba', {'texto': 'alergia confirmada', 'n': 3});
    final crudo = File('${dir.path}/prueba.cifrado').readAsStringSync();
    expect(crudo.contains('alergia'), isFalse, reason: 'debe estar cifrado');
    expect(await a.leer('prueba'), {'texto': 'alergia confirmada', 'n': 3});
  });

  test('caché de lectura: entrega copias y se renueva al guardar', () async {
    final a = almacen(AlmacenClaveMemoria());
    await a.guardar('c', {
      'lista': [1, 2],
      'm': {'x': 1}
    });
    final primera = (await a.leer('c'))!;
    (primera['lista']! as List<Object?>).add(99);
    (primera['m']! as Map<String, Object?>)['x'] = 5;
    expect(await a.leer('c'), {
      'lista': [1, 2],
      'm': {'x': 1}
    }, reason: 'modificar lo leído no altera la caché');
    await a.guardar('c', {'lista': [3]});
    expect(await a.leer('c'), {'lista': [3]});
  });

  test('documento grande: cifrado y descifrado en otro isolate', () async {
    final clave = AlmacenClaveMemoria();
    final grande = {'datos': List.generate(6000, (i) => 'elemento $i')};
    await almacen(clave).guardar('g', grande);
    expect(File('${dir.path}/g.cifrado').lengthSync(), greaterThan(AlmacenCifrado.umbralAislado));
    // Otra instancia (sin caché) lo lee del archivo, descifrando en un isolate.
    expect(await almacen(clave).leer('g'), grande);
  });

  test('inexistente devuelve null', () async {
    expect(await almacen(AlmacenClaveMemoria()).leer('nada'), isNull);
  });

  test('sin la clave original no devuelve datos ni crea otra clave', () async {
    await almacen(AlmacenClaveMemoria()).guardar('x', {'a': 1});
    expect(() => almacen(AlmacenClaveMemoria()).leer('x'),
        throwsA(isA<ClaveNoDisponible>()));
  });

  test('archivo manipulado lanza ErrorDescifrado', () async {
    final a = almacen(AlmacenClaveMemoria());
    await a.guardar('x', {'a': 1});
    final f = File('${dir.path}/x.cifrado');
    f.writeAsStringSync(f.readAsStringSync().replaceFirst('"datos":"', '"datos":"AA'));
    expect(() => a.leer('x'), throwsA(isA<ErrorDescifrado>()));
  });

  test('borrar elimina el archivo', () async {
    final a = almacen(AlmacenClaveMemoria());
    await a.guardar('x', {'a': 1});
    await a.borrar('x');
    expect(await a.leer('x'), isNull);
  });

  test('repositorio de perfil cifrado: guardar y cargar', () async {
    final repo = RepositorioPerfilCifrado(almacen(AlmacenClaveMemoria()));
    expect(await repo.cargar(), isNull);
    await repo.guardar(const PerfilNutricional(
        edad: 40, sexo: Sexo.mujer, alturaCm: 165, pesoKg: 62));
    final p = await repo.cargar();
    expect(p!.edad, 40);
    expect(p.sexo, Sexo.mujer);
  });
}


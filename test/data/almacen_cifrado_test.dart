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

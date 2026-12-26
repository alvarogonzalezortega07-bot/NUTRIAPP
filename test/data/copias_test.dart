import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/compra/repositorio_marcas_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/dieta/repositorio_planes_cifrado.dart';
import 'package:nutriapp/data/perfil/repositorio_perfil_cifrado.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';

import '../apoyo.dart';

AlmacenCifrado _dispositivo(Directory d) =>
    AlmacenCifrado(clave: AlmacenClaveMemoria(), directorio: () async => d);

void main() {
  late Directory tablet;
  late Directory nuevaTablet;

  setUp(() {
    tablet = Directory.systemTemp.createTempSync('nutriapp_a');
    nuevaTablet = Directory.systemTemp.createTempSync('nutriapp_b');
  });
  tearDown(() {
    tablet.deleteSync(recursive: true);
    nuevaTablet.deleteSync(recursive: true);
  });

  test(
    'copia completa y restauración en otro dispositivo sin perder datos',
    () async {
      // Datos reales cifrados con la clave del primer dispositivo.
      final a = _dispositivo(tablet);
      final perfil = perfilCompletoPrueba.copiar(
        alergias: {Alergeno.pescado},
        intolerancias: {Alergeno.leche},
      );
      await RepositorioPerfilCifrado(a).guardar(perfil);
      final planesA = RepositorioPlanesCifrado(a);
      final serv = servicioDietasPrueba(RepositorioPerfilCifrado(a), planesA);
      await serv.generar(noviembre2026());
      await serv.generar(noviembre2026()); // versión 2
      await RepositorioMarcasCompraCifrado(a)
          .guardar('S1', {'pollo_pechuga', 'avena'});
      await a.guardar('drive_dek', {'dek': 'secreto-no-exportable'});
      final originalClinico = Uint8List.fromList(
        List<int>.generate(8192, (i) => i % 251),
      );
      await a.guardarBinario('clinico_original_adjunto-test', originalClinico);

      final canal = CanalCopiasFalso();
      final copiasA = copiasPrueba(a, canal);
      final r = await copiasA.crearYExportar('contraseña-segura');
      expect(r.esValido, isTrue);
      expect(r.valor, 'NUTRIAPP_COPIA_2026-11-26_0000.nutriapp');
      final archivo = canal.exportados.single.$2;
      // El archivo no contiene datos en claro.
      final texto = utf8.decode(archivo);
      expect(texto, isNot(contains('pollo_pechuga')));
      expect(texto, isNot(contains('pescado')));

      // Dispositivo nuevo: otra clave, almacén vacío.
      final b = _dispositivo(nuevaTablet);
      final copiasB = copiasPrueba(b, CanalCopiasFalso());
      final abierta = await copiasB.abrir(archivo, 'contraseña-segura');
      expect(abierta.esValido, isTrue);
      // perfil + índice de planes + 2 documentos de plan (ARQ-28)
      // + marcas de compra.
      expect(await copiasB.restaurar(abierta.valor!), 5);

      // Todo idéntico, documento a documento.
      for (final n in await a.nombres()) {
        if (n == 'meta_copias' || n == 'drive_dek') continue;
        expect(
          jsonEncode(await b.leer(n)),
          jsonEncode(await a.leer(n)),
          reason: n,
        );
      }
      expect((await RepositorioPerfilCifrado(b).cargar())!.alergenosExcluidos, {
        Alergeno.pescado,
        Alergeno.leche,
      });
      final planesB = await RepositorioPlanesCifrado(b).listar();
      expect(planesB.map((p) => p.id).toSet(), {'2026_11_v1', '2026_11_v2'});
      expect(
        jsonEncode(planesB.map((p) => p.aJson()).toList()),
        jsonEncode((await planesA.listar()).map((p) => p.aJson()).toList()),
      );
      expect(await RepositorioMarcasCompraCifrado(b).cargar('S1'), {
        'pollo_pechuga',
        'avena',
      });
      expect(await b.leer('drive_dek'), isNull); // SEG-05
      expect(
        await b.leerBinario('clinico_original_adjunto-test'),
        originalClinico,
      );
    },
  );

  test(
    'contraseña incorrecta, archivo alterado o ajeno: no se restaura nada',
    () async {
      final a = _dispositivo(tablet);
      await RepositorioPerfilCifrado(a).guardar(perfilCompletoPrueba);
      final copias = copiasPrueba(a, CanalCopiasFalso());
      final bytes = await copias.crear('contraseña-segura');
      expect(
        (await copias.abrir(bytes, 'otra-contraseña')).errores.single.mensaje,
        contains('Contraseña incorrecta'),
      );
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      final datos = base64Decode(j['datos']! as String);
      datos[0] ^= 0xFF; // un solo bit de diferencia
      j['datos'] = base64Encode(datos);
      expect(
        (await copias.abrir(
          utf8.encode(jsonEncode(j)),
          'contraseña-segura',
        ))
            .esValido,
        isFalse,
      );
      expect(
        (await copias.abrir(utf8.encode('hola'), 'x')).errores.single.mensaje,
        contains('no es una copia'),
      );
      // Parámetros ajenos demasiado débiles: se rechazan.
      final debil = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>
        ..['memoria_kib'] = 8;
      expect(
        (await copias.abrir(
          utf8.encode(jsonEncode(debil)),
          'contraseña-segura',
        ))
            .errores
            .single
            .mensaje,
        contains('no admitidos'),
      );
    },
  );

  test(
      'un fallo a mitad de restauración revierte el lote y conserva el estado anterior',
      () async {
    final destino = _dispositivo(nuevaTablet);
    await destino.guardar('perfil', {'valor': 'actual'});
    await destino.guardar('evolucion', {'valor': 'actual'});
    final copias = copiasPrueba(destino, CanalCopiasFalso());
    final contenido = ContenidoCopia(DateTime(2026, 12, 9), {
      'perfil': {'valor': 'copia'},
      'evolucion': {'valor': Object()},
    });

    await expectLater(
      copias.restaurar(contenido),
      throwsA(isA<JsonUnsupportedObjectError>()),
    );
    expect(await destino.leer('perfil'), {'valor': 'actual'});
    expect(await destino.leer('evolucion'), {'valor': 'actual'});
  });

  test(
    'el siguiente arranque revierte una restauración interrumpida',
    () async {
      final clave = AlmacenClaveMemoria();
      final actual = AlmacenCifrado(
        clave: clave,
        directorio: () async => nuevaTablet,
      );
      await actual.guardar('perfil', {'valor': 'antes'});
      final raiz = nuevaTablet.path;
      final transaccion = Directory('$raiz/.restauracion_nutriapp')
        ..createSync(recursive: true);
      final destino = File('$raiz/perfil.cifrado');
      await destino.copy('${transaccion.path}/original_0.bin');
      await File('${transaccion.path}/journal.json').writeAsString(
        jsonEncode({
          'entries': [
            {
              'tipo': 'documento',
              'nombre': 'perfil',
              'existia': true,
              'copia': 'original_0.bin',
            },
          ],
        }),
      );
      await destino.writeAsString('escritura incompleta', flush: true);

      final trasReinicio = AlmacenCifrado(
        clave: clave,
        directorio: () async => nuevaTablet,
      );
      expect(await trasReinicio.leer('perfil'), {'valor': 'antes'});
      expect(await transaccion.exists(), isFalse);
    },
  );

  test(
    'cifrado por defecto: Argon2id con parámetros OWASP (19 MiB, t=2, p=1)',
    () async {
      const c = CifradorCopiasArgon2();
      final bytes = await c.cifrar(utf8.encode('{}'), 'contraseña-segura');
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      expect(j['kdf'], 'Argon2id');
      expect(j['memoria_kib'], 19456);
      expect(j['pasadas'], 2);
      expect(j['paralelismo'], 1);
      expect(base64Decode(j['sal']! as String).length, 16);
      expect(utf8.decode(await c.descifrar(bytes, 'contraseña-segura')), '{}');
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('recordatorio: solo con datos y sin copia en 30 días', () async {
    final almacen = AlmacenDocumentosMemoria();
    var ahora = DateTime(2026, 11, 26);
    final s = ServicioCopias(
      almacen: almacen,
      cifrador: const CifradorCopiasArgon2(
        memoriaKiB: 64,
        pasadas: 1,
        enAislado: false,
      ),
      canal: CanalCopiasFalso(),
      reloj: () => ahora,
    );
    expect(await s.necesitaCopia(), isFalse); // sin datos
    await almacen.guardar('perfil', {'edad': 35});
    expect(await s.necesitaCopia(), isTrue);
    await s.crearYExportar('contraseña-segura');
    expect(await s.ultimaCopia(), DateTime(2026, 11, 26));
    expect(await s.necesitaCopia(), isFalse);
    ahora = DateTime(2026, 12, 26);
    expect(await s.necesitaCopia(), isTrue);
  });

  test(
      'modo local: el respaldo de clave en el dispositivo no sustituye la copia .nutriapp',
      () async {
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', {'edad': 35});
    final s = ServicioCopias(
      almacen: almacen,
      cifrador: const CifradorCopiasArgon2(
        memoriaKiB: 64,
        pasadas: 1,
        enAislado: false,
      ),
      canal: CanalCopiasFalso(),
      gestor: GestorClaveMemoria(contrasena: 'x'),
    );
    expect(await s.gestor!.protegida(), isTrue);
    expect(await s.necesitaCopia(), isTrue);
  });

  test('validación de la contraseña', () {
    final s = copiasPrueba(AlmacenDocumentosMemoria(), CanalCopiasFalso());
    expect(s.validarContrasena('corta', 'corta'),
        contains('12 caracteres')); // SEG-17
    expect(
      s.validarContrasena('contraseña12', 'contraseña34'),
      contains('no coinciden'),
    );
    expect(s.validarContrasena('contraseña12', 'contraseña12'), isNull);
  });

  test('SEG-05/10 copia con drive_dek se rechaza y restaurar sustituye',
      () async {
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', {'peso': 80});
    await almacen.guardar('evolucion', {'viejo': true});
    final s = copiasPrueba(almacen, CanalCopiasFalso());
    const cifrador = CifradorCopiasArgon2(
      memoriaKiB: 64,
      pasadas: 1,
      enAislado: false,
    );
    final maliciosa = await cifrador.cifrar(
      utf8.encode(jsonEncode({
        'app': 'NUTRIAPP',
        'formato': 2,
        'creada': '2026-12-25T00:00:00.000Z',
        'documentos': {
          'perfil': {'peso': 1},
          'drive_dek': {'dek': 'x'},
        },
        'adjuntos': <String, String>{},
      })),
      'contraseña-segura',
    );
    expect((await s.abrir(maliciosa, 'contraseña-segura')).esValido, isFalse);
    await s.restaurar(
      ContenidoCopia(DateTime.utc(2026, 12, 25), {
        'perfil': {'peso': 79},
      }),
    );
    expect(await almacen.leer('perfil'), {'peso': 79});
    expect(await almacen.leer('evolucion'), isNull);
  });
}

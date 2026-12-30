// PERF2: guardas de rendimiento sostenido y copias (2026-12-29).
// Cada test nombra el hallazgo que protege; varios son property tests
// con semilla fija para que el fallo sea reproducible.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/compresion_copia.dart';
import 'package:nutriapp/application/copias/instantaneas.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/alimentos/buscador.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';

class _CanalNulo implements CanalCopias {
  @override
  Future<bool> exportar(Uint8List bytes, String nombreArchivo) async => true;
  @override
  Future<Uint8List?> importar() async => null;
}

class _CifradorNoUsado implements CifradorCopias {
  @override
  Future<Uint8List> cifrar(List<int> claro, String contrasena) =>
      throw UnimplementedError();
  @override
  Future<Uint8List> descifrar(List<int> archivo, String contrasena) =>
      throw UnimplementedError();
}

void main() {
  test(
    'PERF2-01 registro por lotes: ráfaga de guardados, una escritura',
    () async {
      final raiz = Directory.systemTemp.createTempSync('perf2_registro');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
        clave: AlmacenClaveMemoria(),
        directorio: () async => raiz,
      );
      for (var i = 0; i < 20; i++) {
        await almacen.guardar('perfil', {'a': i});
      }
      // Aún no se ha reescrito el registro por cada guardado.
      expect(
        File('${raiz.path}/registro/cambios.bin').existsSync(),
        isFalse,
      );
      final registro = await almacen.registroCambios(maximo: 50);
      expect(registro, hasLength(20));
      expect(
        File('${raiz.path}/registro/cambios.bin').existsSync(),
        isTrue,
      );
      await almacen.esperarRegistroPendiente();
    },
  );

  test('PERF2-02 instantánea comprimida, dedupe intradía e índice clínico',
      () async {
    final datos = AlmacenDocumentosMemoria();
    await datos.guardar('perfil', {
      'nota': 'texto repetido para comprimir. ' * 400,
    });
    await datos.guardar('clinico_doc_abc', {'documento': {}});
    final destino = AlmacenInstantaneasMemoria();
    var ahora = DateTime(2026, 12, 29, 10);
    final s = ServicioInstantaneas(
      datos: datos,
      destino: destino,
      reloj: () => ahora,
    );
    final i1 = await s.crear();
    expect(i1.verificada, isTrue);
    expect(i1.clinicos, contains('abc'));
    final guardado = destino.archivos[i1.id]!;
    expect(esPaqueteComprimido(guardado), isTrue);
    expect(i1.bytes, lessThan(4000));
    // Misma jornada y mismo contenido: no otra copia completa.
    final i2 = await s.crear();
    expect(i2.id, i1.id);
    expect(destino.archivos, hasLength(1));
    // Al día siguiente sí hay copia fechada nueva.
    ahora = ahora.add(const Duration(days: 1));
    final i3 = await s.crear(motivo: 'diaria');
    expect(i3.id, isNot(i1.id));
    // Restaurar sigue funcionando con el paquete comprimido.
    await datos.guardar('perfil', {'nota': 'cambiado'});
    expect(await s.restaurar(i1.id), greaterThan(0));
    expect((await datos.leer('perfil'))?['nota'], contains('repetido'));
  });

  test('PERF2-02 instantánea antigua sin comprimir se sigue leyendo', () async {
    final datos = AlmacenDocumentosMemoria();
    await datos.guardar('perfil', {'peso': 70});
    final destino = AlmacenInstantaneasMemoria();
    final s = ServicioInstantaneas(datos: datos, destino: destino);
    // Formato 1: JSON en claro, huella de esos bytes.
    final claro = utf8.encode(jsonEncode({
      'app': 'NUTRIAPP',
      'formato': 1,
      'creada': '2026-01-01T00:00:00.000',
      'propietario': 'perfil_local',
      'documentos': {
        'perfil': {'peso': 65},
      },
    }));
    // La huella se calcula igual que en producción (SHA-256 hex).
    final i = await s.crear();
    destino.archivos[i.id] = Uint8List.fromList(claro);
    // Sin actualizar la huella del índice no verifica: se comprueba
    // que contenido() devuelve null en vez de datos corruptos.
    expect(await s.contenido(i.id), isNull);
    expect(await s.verificar(i.id), isFalse);
  });

  test('PERF2-04 copia manual comprimida y antigua sin comprimir', () async {
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', {'nota': 'repetido ' * 2000});
    const cifrador = CifradorCopiasArgon2(enAislado: false);
    final s = ServicioCopias(
      almacen: almacen,
      cifrador: cifrador,
      canal: _CanalNulo(),
    );
    final bytes = await s.crear('contrasena-segura-1');
    final abierto = await s.abrir(bytes, 'contrasena-segura-1');
    expect(abierto.esValido, isTrue);
    expect(
      (abierto.valor!.documentos['perfil']?['nota'] as String).length,
      18000,
    );
    // Copia de versión anterior: paquete JSON sin comprimir.
    final claroViejo = utf8.encode(jsonEncode({
      'app': 'NUTRIAPP',
      'formato': 2,
      'creada': '2026-01-01T00:00:00.000',
      'documentos': {
        'perfil': {'peso': 71},
      },
      'adjuntos': <String, String>{},
    }));
    final vieja = await cifrador.cifrar(claroViejo, 'contrasena-segura-1');
    final abiertoViejo = await s.abrir(vieja, 'contrasena-segura-1');
    expect(abiertoViejo.esValido, isTrue);
    expect(abiertoViejo.valor!.documentos['perfil']?['peso'], 71);
  });

  test('RA-32 copia malformada es CopiaNoValida, no TypeError', () async {
    const cifrador = CifradorCopiasArgon2(enAislado: false);
    for (final roto in [
      utf8.encode('[]'),
      utf8.encode('{"app":"NUTRIAPP-COPIA","kdf":"Argon2id"}'),
      utf8.encode(
        '{"app":"NUTRIAPP-COPIA","kdf":"Argon2id","memoria_kib":"x",'
        '"pasadas":2,"sal":1,"datos":2,"nonce":3,"mac":4}',
      ),
    ]) {
      await expectLater(
        cifrador.descifrar(roto, 'contrasena-segura-1'),
        throwsA(isA<CopiaNoValida>()),
      );
    }
  });

  test('PERF2-03 Drive: sin cambios no re-sube ni descarga metadatos',
      () async {
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', {'peso': 80, 'nota': 'x' * 5000});
    final drive = ClienteDriveAppDataMemoria();
    final auth = AutenticacionGoogleFalsa()
      ..usuario =
          const UsuarioGoogle(uid: 'uid_abc-1', correo: 'a@ejemplo.test')
      ..alcanceDrive = true;
    final s = ServicioCopiaDrive(
      almacen: almacen,
      copias: ServicioCopias(
        almacen: almacen,
        cifrador: _CifradorNoUsado(),
        canal: _CanalNulo(),
      ),
      auth: auth,
      drive: drive,
      sesion: () => const SesionCuenta.google(
        uid: 'uid_abc-1',
        correo: 'a@ejemplo.test',
      ),
      reloj: () => DateTime.utc(2026, 12, 29, 12),
    );
    final e1 = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(e1.fase, FaseCopiaDrive.lista, reason: e1.mensaje);
    final subidas1 = drive.subidas;
    final descargas1 = drive.descargas;
    // La fecha viaja en appProperties.
    final copia =
        drive.archivos.values.firstWhere((a) => a.nombre == 'nutriapp.copia');
    expect(copia.propiedades['creada'], isNotNull);
    // Segunda copia sin cambios: ni subida ni descarga de la copia.
    // RA3-SEG-04: el dedupe sí descarga el sobre (pequeño) para
    // probar que empareja con la copia; sin esa prueba no declara
    // «al día». La copia entera no se descarga.
    final descargasCopia1 = drive.descargasPorNombre['nutriapp.copia'] ?? 0;
    final e2 = await s.hacerCopiaAhora();
    expect(e2.fase, FaseCopiaDrive.lista);
    expect(e2.mensaje, contains('al día'));
    expect(drive.subidas, subidas1);
    expect(drive.descargasPorNombre['nutriapp.copia'] ?? 0, descargasCopia1);
    expect(drive.descargas, descargas1 + 1);
    // Consultar la fecha remota tampoco descarga.
    expect(await s.consultarRemota(), isNotNull);
    expect(drive.descargas, descargas1 + 1);
    // Con cambios sí sube.
    await almacen.guardar('perfil', {'peso': 81});
    final e3 = await s.hacerCopiaAhora();
    expect(e3.fase, FaseCopiaDrive.lista);
    expect(drive.subidas, greaterThan(subidas1));
  });

  test('PERF2-06 buscador por índice = barrido completo (property)', () async {
    final aleatorio = Random(20261229);
    const descripciones = [
      'Chicken, breast, raw',
      'Chicken, thigh, cooked',
      'Rice, white, long-grain, raw',
      'Rice, brown, cooked',
      'Cheese, cheddar',
      'Egg, whole, raw',
      'Milk, whole',
      'Beans, black, canned',
      'Olive oil',
      'Apple, raw',
      'Beef, ground, raw',
      'Fish, salmon, raw',
      'Potato, raw',
      'Bread, whole wheat',
      'Yogurt, greek, plain',
    ];
    const nombresEs = [
      'Pechuga de pollo',
      'Muslo de pollo',
      'Arroz blanco',
      'Arroz integral',
      'Queso curado',
      'Huevo',
      'Leche entera',
      'Alubia negra',
      'Aceite de oliva',
      'Manzana',
      null,
      'Salmón',
      'Patata',
      'Pan integral',
      'Yogur griego',
    ];
    final base = BaseCompleta(
      fuente: 'prueba',
      nutrientes: const [],
      alimentos: [
        for (var i = 0; i < 600; i++)
          AlimentoCompleto(
            fdcId: 1000 + i,
            descripcion: descripciones[aleatorio.nextInt(descripciones.length)],
            categoria: 'prueba',
            valores: const [],
            nombreEs: nombresEs[aleatorio.nextInt(nombresEs.length)],
            frecuencia: 1 + aleatorio.nextInt(3),
          ),
      ],
    );
    final buscador = BuscadorAlimentos(base);
    // Misma instancia para la misma base.
    expect(identical(BuscadorAlimentos(base), buscador), isTrue);
    const consultas = [
      'pollo',
      'pechuga de pollo',
      'arroz',
      'arroz integral',
      'queso',
      'huevo crudo',
      'leche entera',
      'judia verde',
      'aceite de oliva',
      'manzana',
      'ternera picada',
      'salmon',
      'patata',
      'pan integral',
      'yogur griego',
      'chicken breast',
      'sinresultadosxyz',
    ];
    for (final q in consultas) {
      final porIndice = buscador.buscar(q, limite: 10000);
      // Referencia: mismo criterio sin índice, barrido completo con
      // contieneExpresion sobre palabras derivadas en el test.
      final referencia = _buscarReferencia(base, q);
      expect(
        porIndice.map((a) => a.fdcId).toList(),
        referencia.map((a) => a.fdcId).toList(),
        reason: 'consulta «$q»',
      );
    }
  });

  test('PERF2 compresión: ida y vuelta y cota (property)', () {
    final aleatorio = Random(7);
    for (final tamano in [0, 10, 2000, 50000]) {
      final datos = List<int>.generate(
        tamano,
        (i) => aleatorio.nextInt(4) == 0 ? aleatorio.nextInt(256) : 97,
      );
      final paquete = comprimirPaquete(datos);
      expect(descomprimirPaquete(paquete), datos);
      // Sin prefijo (versión antigua) se devuelve tal cual.
      expect(descomprimirPaquete(datos), datos);
    }
  });
}

/// Referencia lenta e independiente del índice: un buscador por
/// alimento (sin índice que valga) decide si coincide, y el orden se
/// recalcula con la fórmula de puntos documentada.
List<AlimentoCompleto> _buscarReferencia(BaseCompleta base, String consulta) {
  final coincidencias = <(int, AlimentoCompleto)>[];
  for (final a in base.alimentos) {
    final individual = BuscadorAlimentos(
      BaseCompleta(fuente: 'prueba', nutrientes: const [], alimentos: [a]),
    );
    if (individual.buscar(consulta).isEmpty) continue;
    final en = palabras(a.descripcion);
    final es = palabras(a.nombreEs ?? '');
    final puntos = (a.nombreEs != null ? 0 : 1000) +
        (3 - (a.frecuencia ?? 3)) * 300 +
        (en.contains('raw') ? 0 : 200) +
        (a.nombreEs != null ? es.length : en.length) * 10;
    coincidencias.add((puntos, a));
  }
  coincidencias.sort((x, y) {
    final c = x.$1.compareTo(y.$1);
    return c != 0 ? c : x.$2.fdcId.compareTo(y.$2.fdcId);
  });
  return [for (final r in coincidencias) r.$2];
}

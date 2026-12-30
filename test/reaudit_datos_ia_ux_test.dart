/// Re-auditoría 2026-12-27, bloque datos/IA/UX: regresión por ID
/// (RA-02/03/04/13/14/16/17/20/21/22/24, UX2-01/02/03) y guardas
/// faltantes (ARQ-32, IA-44/SEG-07, UX-10, UX-11). QA-11 vive en
/// android/app/src/test/.../VerificacionActualizacionTest.kt.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/cola_inferencia.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/timeouts_ia.dart';
import 'package:nutriapp/application/clinico/extraccion_formatos.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/informes/servicio_informes.dart';
import 'package:nutriapp/domain/dieta/sustitucion.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_drive.dart';
import 'package:nutriapp/data/descargas/descarga_modelo_android.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/data/identidad/credencial_local.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/compra/lista_compra.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';
import 'package:nutriapp/presentation/pantallas/dieta_actual.dart';
import 'package:nutriapp/presentation/pantallas/informes_clinicos.dart';
import 'package:nutriapp/presentation/pantallas/recuperar_acceso.dart';

import 'apoyo.dart';

class _CanalNulo implements CanalCopias {
  @override
  Future<bool> exportar(Uint8List bytes, String nombreArchivo) async => true;
  @override
  Future<Uint8List?> importar() async => null;
}

class _CifradorIdentidad implements CifradorCopias {
  @override
  Future<Uint8List> cifrar(List<int> claro, String contrasena) async =>
      Uint8List.fromList(claro);
  @override
  Future<Uint8List> descifrar(List<int> archivo, String contrasena) async =>
      Uint8List.fromList(archivo);
}

/// Drive en memoria que falla al subir un nombre concreto (RA-03).
class _DriveQueFalla extends ClienteDriveAppDataMemoria {
  String? fallarAlSubir;
  @override
  Future<ArchivoDrive> subir({
    required String nombre,
    required Uint8List bytes,
    String? idExistente,
    String? versionEsperada,
    Map<String, String> propiedades = const {},
    bool esperarAusente = false,
  }) async {
    if (nombre == fallarAlSubir) {
      fallarAlSubir = null;
      throw const ErrorDrive('Fallo inyectado de subida.', codigo: 503);
    }
    return super.subir(
      nombre: nombre,
      bytes: bytes,
      idExistente: idExistente,
      versionEsperada: versionEsperada,
      propiedades: propiedades,
      esperarAusente: esperarAusente,
    );
  }
}

ServicioCopiaDrive _servicioDrive(
  AlmacenDocumentos almacen,
  ClienteDriveAppData drive,
) {
  final auth = AutenticacionGoogleFalsa()
    ..usuario = const UsuarioGoogle(uid: 'uid_abc-1', correo: 'a@ejemplo.test')
    ..alcanceDrive = true;
  return ServicioCopiaDrive(
    almacen: almacen,
    copias: ServicioCopias(
      almacen: almacen,
      cifrador: _CifradorIdentidad(),
      canal: _CanalNulo(),
    ),
    auth: auth,
    drive: drive,
    sesion: () => const SesionCuenta.google(
      uid: 'uid_abc-1',
      correo: 'a@ejemplo.test',
    ),
    reloj: () => DateTime.utc(2026, 12, 21, 12),
  );
}

Future<void> _sembrarLegado(_DriveQueFalla drive) async {
  final cifrador = CifradorDriveAesGcm();
  final dekVieja = cifrador.nuevaDek();
  await drive.subir(
    nombre: ServicioCopiaDrive.nombreSobre,
    bytes: await cifrador.envolverDekLegadoV1(uid: 'uid_abc-1', dek: dekVieja),
  );
  await drive.subir(
    nombre: ServicioCopiaDrive.nombreCopia,
    bytes: await cifrador.cifrarCopia(
      uid: 'uid_abc-1',
      dek: dekVieja,
      claro: utf8.encode(
        '{"app":"NUTRIAPP","formato":2,"creada":"2026-12-20T00:00:00.000Z",'
        '"documentos":{"perfil":{"peso":79}},"adjuntos":{}}',
      ),
      creada: DateTime.utc(2026, 12, 20),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('RA-02 historial corrupto en migración no bloquea documentos sanos',
      () async {
    final dir = Directory.systemTemp.createTempSync('ra02');
    addTearDown(() => dir.deleteSync(recursive: true));
    final clave = AlmacenClaveMemoria();
    final origen = AlmacenCifrado(clave: clave, directorio: () async => dir);
    await origen.guardar('perfil', {'peso': 80});
    await origen.guardar('perfil', {'peso': 81}); // crea historial
    await origen.guardar('ajustes', {'tema': 'claro'});
    // Corromper un archivo del historial.
    final historial = Directory('${dir.path}/historial');
    final corrupto = historial
        .listSync(recursive: true)
        .whereType<File>()
        .firstWhere((f) => f.path.endsWith('.cifrado'));
    corrupto.writeAsStringSync('basura-no-descifrable');
    File('${dir.path}/llave_auto.json').writeAsStringSync(
      jsonEncode({'v': 1, 'clave': base64Encode((await clave.leer())!)}),
    );

    final destino = AlmacenCifrado(clave: clave, directorio: () async => dir);
    // Antes: la excepción subía y ningún documento abría.
    expect(await destino.leer('perfil'), {'peso': 81});
    expect(await destino.leer('ajustes'), {'tema': 'claro'});
    expect(File('${dir.path}/llave_auto.json').existsSync(), isFalse);
    // Cuarentena: bytes conservados + informe.
    expect(File('${corrupto.path}.cuarentena').existsSync(), isTrue);
    final informe =
        File('${dir.path}/${AlmacenCifrado.marcaCuarentenaMigracion}');
    expect(informe.existsSync(), isTrue);
    expect(informe.readAsStringSync(), contains('historial'));
  });

  test('RA-03 fallo entre sobre pendiente y copia: par antiguo recuperable',
      () async {
    final drive = _DriveQueFalla();
    await _sembrarLegado(drive);
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', {'peso': 80});
    final s = _servicioDrive(almacen, drive);
    await s.hacerCopiaAhora(); // aviso conflicto SEG-09
    await s.hacerCopiaAhora(); // pausa requiere frase
    drive.fallarAlSubir = ServicioCopiaDrive.nombreCopia;
    final e = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(e.fase, isNot(FaseCopiaDrive.lista));
    // Otro dispositivo sin DEK local: la copia antigua sigue abriendo
    // con su sobre legado (antes quedaba indescifrable).
    final otro = AlmacenDocumentosMemoria();
    final r = await _servicioDrive(otro, drive).restaurarDesdeDrive();
    expect(r.fase, FaseCopiaDrive.lista, reason: r.mensaje);
    expect(await otro.leer('perfil'), {'peso': 79});
  });

  test('RA-03 fallo al confirmar sobre principal: pendiente abre la copia',
      () async {
    final drive = _DriveQueFalla();
    await _sembrarLegado(drive);
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', {'peso': 80});
    final s = _servicioDrive(almacen, drive);
    await s.hacerCopiaAhora();
    await s.hacerCopiaAhora();
    drive.fallarAlSubir = ServicioCopiaDrive.nombreSobre;
    final e = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(e.fase, isNot(FaseCopiaDrive.lista));
    // Copia nueva subida, sobre principal aún legado: el pendiente
    // permite restaurar en otro dispositivo con la frase.
    final otro = AlmacenDocumentosMemoria();
    final r = await _servicioDrive(otro, drive)
        .restaurarDesdeDrive(frase: 'frase-de-copia-segura');
    expect(r.fase, FaseCopiaDrive.lista, reason: r.mensaje);
    expect(await otro.leer('perfil'), {'peso': 80});
  });

  test('RA-04 watchdog no libera la cola con la tarea viva', () async {
    final cola = ColaInferencia();
    final orden = <String>[];
    final bloqueo = Completer<void>();
    // Primera tarea: ignora la parada y tarda más que el watchdog.
    final vigilada = vigilarTarea<String>(
      () async {
        orden.add('inicio1');
        await bloqueo.future;
        orden.add('fin1');
        return 'uno';
      },
      fase: 'prueba',
      limite: const Duration(milliseconds: 30),
      alVencer: () async => orden.add('parada'),
    );
    final primera = cola.ejecutar(() async {
      try {
        return await vigilada.resultado;
      } on TimeoutFaseIa {
        orden.add('timeout-llamador');
      }
      await vigilada.finReal; // RA-04: liberar solo tras fin real
      return 'timeout';
    });
    final segunda = cola.ejecutar(() async {
      orden.add('inicio2');
      return 'dos';
    });
    // El llamador recibe el timeout sin que la segunda arranque.
    await Future<void>.delayed(const Duration(milliseconds: 90));
    expect(orden, contains('timeout-llamador'));
    expect(orden, isNot(contains('inicio2')));
    bloqueo.complete();
    expect(await primera, 'timeout');
    expect(await segunda, 'dos');
    expect(orden.indexOf('fin1') < orden.indexOf('inicio2'), isTrue);
  });

  test('RA-13 topes Argon2id: registro manipulado no deriva', () async {
    const credencial = CredencialLocal(enAislado: false);
    final registro = await credencial.crear('alvaro', 'contrasena-larga-1');
    expect(await credencial.verificar(registro, 'contrasena-larga-1'), isTrue);
    final manipulado = RegistroCredencialLocal(
      usuario: registro.usuario,
      sal: registro.sal,
      derivado: registro.derivado,
      memoriaKiB: 1 << 30, // OOM si se derivara
      pasadas: 100000,
    );
    expect(
      await credencial.verificar(manipulado, 'contrasena-larga-1'),
      isFalse,
    );
    final conClave = await credencial.crearConClave(
      'alvaro',
      'contrasena-larga-1',
      List<int>.filled(32, 7),
    );
    final envueltaMala = Map<String, Object?>.of(conClave.claveEnvuelta!)
      ..['memoria_kib'] = 1 << 30
      ..['pasadas'] = 99999;
    expect(
      await credencial.desenvolverClave(
        conClave.copiar(claveEnvuelta: envueltaMala),
        'contrasena-larga-1',
      ),
      isNull,
    );
    expect(
      CredencialLocal.parametrosValidos(19456, 2, 16),
      isTrue,
    );
    expect(CredencialLocal.parametrosValidos(19455, 2, 16), isFalse);
  });

  test('RA-14 cota de importación: archivo enorme y adjuntos', () async {
    final servicio = ServicioCopias(
      almacen: AlmacenDocumentosMemoria(),
      cifrador: _CifradorIdentidad(),
      canal: _CanalNulo(),
    );
    final enorme = Uint8List(ServicioCopias.maxBytesArchivoCopia + 1);
    final r = await servicio.abrir(enorme, 'contrasena-larga-1');
    expect(r.esValido, isFalse);
    expect(r.errores.first.mensaje, contains('demasiado grande'));

    // Demasiados documentos (validación incremental).
    final docs = {
      for (var i = 0; i <= ServicioCopias.maxDocumentosCopia; i++)
        'plan_2026_01_v$i': <String, Object?>{},
    };
    final paquete = utf8.encode(jsonEncode({
      'app': 'NUTRIAPP',
      'formato': 2,
      'creada': '2026-12-20T00:00:00.000Z',
      'documentos': docs,
      'adjuntos': <String, String>{},
    }));
    final r2 = await servicio.abrir(paquete, 'contrasena-larga-1');
    expect(r2.esValido, isFalse);

    // Adjunto individual por encima de 80 MiB (base64 sin decodificar).
    final paquete2 = utf8.encode(jsonEncode({
      'app': 'NUTRIAPP',
      'formato': 2,
      'creada': '2026-12-20T00:00:00.000Z',
      'documentos': <String, Object?>{},
      'adjuntos': {
        'clinico_original_x': 'A' * ((80 * 1024 * 1024 * 4 ~/ 3) + 8),
      },
    }));
    final r3 = await servicio.abrir(paquete2, 'contrasena-larga-1');
    expect(r3.esValido, isFalse);
    expect(r3.errores.first.mensaje, contains('tamaño máximo'));
  });

  test('RA-16 borrar Drive elimina todos los duplicados', () async {
    final drive = _DriveQueFalla();
    for (final nombre in [
      ServicioCopiaDrive.nombreCopia,
      ServicioCopiaDrive.nombreSobre,
      ServicioCopiaDrive.nombreSobrePendiente,
    ]) {
      for (var i = 0; i < 3; i++) {
        await drive.subir(nombre: nombre, bytes: Uint8List.fromList([i]));
      }
    }
    final almacen = AlmacenDocumentosMemoria();
    final e = await _servicioDrive(almacen, drive).borrarCopiaDrive();
    expect(e.fase, FaseCopiaDrive.lista, reason: e.mensaje);
    expect(drive.archivos, isEmpty);
  });

  test('RA-17 cliente Drive: timeout clasificado y cota de descarga', () async {
    final lento = ClienteDriveAppDataHttp(
      tokenAcceso: () async => 'token',
      limitePeticion: const Duration(milliseconds: 30),
      cliente: MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response('{"files":[]}', 200);
      }),
    );
    await expectLater(
      lento.buscar('nutriapp.copia'),
      throwsA(
        isA<ErrorDrive>().having((e) => e.sinRed, 'sinRed', isTrue),
      ),
    );

    final grande = ClienteDriveAppDataHttp(
      tokenAcceso: () async => 'token',
      maxBytesDescarga: 10,
      cliente: MockClient(
        (_) async => http.Response.bytes(List<int>.filled(100, 1), 200),
      ),
    );
    await expectLater(
      grande.descargar('id1'),
      throwsA(
        isA<ErrorDrive>()
            .having((e) => e.mensaje, 'mensaje', contains('demasiado grande')),
      ),
    );
  });

  test('RA-20 un documento en error no bloquea la cola', () async {
    // El primer documento devuelve basura no-JSON siempre (error tras
    // reintentos); el segundo debe analizarse igualmente.
    final ia = MotorIaFalso(respuestas: ['no es json']);
    var lecturas = 0;
    final s = clinicoPrueba(ia: _IaPorDocumento(ia, () => lecturas++));
    await s.adjuntar([
      ArchivoAdjunto('malo_1.pdf', Uint8List.fromList([1])),
      ArchivoAdjunto('bueno_1.pdf', Uint8List.fromList([2])),
    ]);
    await s.esperar();
    final docs = await s.documentos();
    expect(
      docs.where((d) => d.estado == EstadoAnalisis.error).length,
      1,
    );
    expect(
      docs.where((d) => d.estado == EstadoAnalisis.analizado).length,
      1,
      reason: 'el segundo documento avanzó tras el error del primero',
    );
  });

  test('RA-21 reanalizar/reanudar no resucitan un documento borrado', () async {
    final repo = RepositorioClinicoMemoria();
    final doc = DocumentoClinico(
      id: 'doc1',
      nombre: 'informe.pdf',
      subido: DateTime(2026, 12, 1),
      paginas: 1,
      estado: EstadoAnalisis.error,
    );
    await repo.guardar(doc);
    final s = clinicoPrueba(repo: repo);
    // Borrado encolado en el bloqueo del documento antes que reanalizar:
    // al releer dentro, ya no existe y no debe resucitar.
    final borrado = s.borrar('doc1');
    final reanalisis = s.reanalizar('doc1');
    await Future.wait([borrado, reanalisis]);
    expect(await repo.listar(), isEmpty);

    await repo.guardar(doc);
    final borrado2 = s.borrar('doc1');
    final reanudado = s.reanudarError('doc1');
    await Future.wait([borrado2, reanudado]);
    expect(await repo.listar(), isEmpty);
  });

  test('IA-44/SEG-07 cambio de cuenta cancela y no guarda en la nueva',
      () async {
    final repo = RepositorioClinicoMemoria();
    final bloqueo = Completer<String>();
    final ia = _IaBloqueante(bloqueo);
    final s = clinicoPrueba(ia: ia, repo: repo);
    await s.adjuntar([
      ArchivoAdjunto('informe_1.pdf', Uint8List.fromList([1]))
    ]);
    // Esperar a que el análisis esté dentro de la IA.
    await ia.enCurso.future;
    s.invalidarPorCambioCuenta();
    bloqueo.complete(
      '{"tipo":"analitica","fecha":null,"resumen":"x","resultados":[],'
      '"diagnosticos":["Diabetes"],"medicacion":[],"alergias":[],'
      '"intolerancias":[],"recomendaciones":[]}',
    );
    await s.esperar();
    final docs = await repo.listar();
    // Nada del análisis de la cuenta anterior se guardó como analizado.
    expect(docs.single.estado, isNot(EstadoAnalisis.analizado));
    expect(docs.single.hallazgos, isEmpty);
  });

  test('RA-22 DOCX/ODT: texto borrado en control de cambios no es vigente', () {
    const docx = '<w:document><w:body><w:p>'
        '<w:r><w:t>Alergia al pistacho</w:t></w:r>'
        '<w:del w:id="1"><w:r><w:delText>Diabetes tipo 2</w:delText></w:r></w:del>'
        '</w:p></w:body></w:document>';
    final textoDocx = xmlOfficeATexto(docx, esDocx: true);
    expect(textoDocx, contains('Alergia al pistacho'));
    expect(textoDocx, isNot(contains('Diabetes')));

    const odt = '<office:document-content><office:body><office:text>'
        '<text:tracked-changes><text:changed-region text:id="c1">'
        '<text:deletion><text:p>Hipertensión arterial</text:p></text:deletion>'
        '</text:changed-region></text:tracked-changes>'
        '<text:p>Sin alergias conocidas</text:p>'
        '</office:text></office:body></office:document-content>';
    final textoOdt = xmlOfficeATexto(odt, esDocx: false);
    expect(textoOdt, contains('Sin alergias conocidas'));
    expect(textoOdt, isNot(contains('Hipertensión')));
  });

  test('RA-24 sondeo de descarga sin progreso termina con error', () async {
    final carpeta = await Directory.systemTemp.createTemp('ra24');
    addTearDown(() => carpeta.delete(recursive: true));
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DescargaModeloAndroid.canal, (
      call,
    ) async {
      if (call.method == 'iniciar') return null;
      return <Object?, Object?>{
        'listo': false,
        'solicitada': false,
        'bytes': 10,
        'tamano': 100,
        'verificando': false,
      };
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        DescargaModeloAndroid.canal,
        null,
      ),
    );
    final descarga = DescargaModeloAndroid(
      url: 'https://example.invalid/modelo',
      destino: File('${carpeta.path}/modelo.litertlm'),
      tamano: 100,
      sha256: 'a' * 64,
      limiteSinProgreso: const Duration(milliseconds: 60),
      intervaloSondeo: const Duration(milliseconds: 10),
    );
    await expectLater(
      descarga.ejecutar((_) {}),
      throwsA(isA<StateError>()),
    );
    expect(DescargaModeloAndroid.codigo, 'sin_progreso');
  });

  test('ARQ-32 cambio de día: rotación por fecha absoluta', () {
    // Misma opción todo el día; al cruzar medianoche avanza una.
    final antes = DateTime(2026, 12, 27, 23, 59);
    final despues = DateTime(2026, 12, 28, 0, 1);
    expect(PlanMensual.opcionEnFecha(antes, 3),
        PlanMensual.opcionEnFecha(DateTime(2026, 12, 27, 0, 1), 3));
    expect(
      PlanMensual.opcionEnFecha(despues, 3),
      (PlanMensual.opcionEnFecha(antes, 3) + 1) % 3,
    );
    // Cambio de mes y de año sin saltos ni repeticiones.
    expect(
      PlanMensual.opcionEnFecha(DateTime(2027, 1, 1), 4),
      (PlanMensual.opcionEnFecha(DateTime(2026, 12, 31), 4) + 1) % 4,
    );
    expect(
      PlanMensual.opcionEnFecha(DateTime(2028, 3, 1), 5),
      (PlanMensual.opcionEnFecha(DateTime(2028, 2, 29), 5) + 1) % 5,
    );
    // Compra y vista del plan coinciden para el mismo día.
    expect(
      opcionDelDia(28, 3, anio: 2026, mes: 12),
      PlanMensual.opcionEnFecha(DateTime(2026, 12, 28), 3),
    );
    expect(PlanMensual.opcionEnFecha(despues, 0), 0);
  });

  test('UX-11 checklist de dieta acoplado a las puertas de generación',
      () async {
    final perfiles = RepositorioPerfilMemoria();
    final dietas = servicioDietasPrueba(perfiles, RepositorioPlanesMemoria());
    final sinPerfil = await dietas.estadoPreparacion();
    expect(sinPerfil.listo, isFalse);
    expect(
      sinPerfil.items.any(
        (i) => i.estado == EstadoPreparacionItem.bloqueante,
      ),
      isTrue,
    );
    await perfiles.guardar(perfilCompletoPrueba);
    final listo = await dietas.estadoPreparacion();
    expect(listo.listo, isTrue, reason: listo.items.map((i) => i.texto).join());
    expect(
      listo.items.map((i) => i.texto),
      containsAll(['Alergias e intolerancias', 'Informes clínicos']),
    );
  });

  testWidgets('UX2-01 recuperación de clave: error con reintento, no spinner',
      (tester) async {
    final gestor = _GestorQueFalla();
    await tester.pumpWidget(
      MaterialApp(
        home: Arranque(gestor: gestor, app: const Text('APP')),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('error_recuperar_acceso')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    gestor.fallar = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('APP'), findsOneWidget);
  });

  testWidgets('UX-10 sin chip de pendientes; confirmar/descartar revisión',
      (tester) async {
    final repo = RepositorioClinicoMemoria();
    await repo.guardar(
      DocumentoClinico(
        id: 'doc1',
        nombre: 'analitica.pdf',
        subido: DateTime(2026, 12, 1),
        paginas: 2,
        estado: EstadoAnalisis.pendiente,
        hallazgos: const [
          Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Diabetes tipo 2',
            pagina: 1,
            pendienteRevision: true,
            motivoRevision: 'sin fundamentar',
          ),
          Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Hipertensión',
            pagina: 2,
            pendienteRevision: true,
          ),
        ],
      ),
    );
    final s = clinicoPrueba(repo: repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PantallaInformesClinicos(servicio: s)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('pendientes_informes')), findsNothing);
    expect(find.textContaining('En cola'), findsNothing);
    expect(find.byKey(const Key('revision_pendiente_titulo')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('confirmar_doc1_0')));
    await tester.tap(find.byKey(const Key('confirmar_doc1_0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    var docs = await repo.listar();
    expect(
      docs.single.hallazgos
          .firstWhere((h) => h.texto == 'Diabetes tipo 2')
          .confirmado,
      isTrue,
    );
    await tester.ensureVisible(
      find.byKey(const Key('descartar_revision_doc1_0')),
    );
    await tester.tap(find.byKey(const Key('descartar_revision_doc1_0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    docs = await repo.listar();
    expect(
      docs.single.hallazgos
          .firstWhere((h) => h.texto == 'Hipertensión')
          .descartado,
      isTrue,
    );
  });
  testWidgets('UX2-03 portada: error del plan no anuncia pendiente',
      (tester) async {
    await tester.pumpWidget(appPrueba(planes: _PlanesQueFallan()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('estado_dieta_error')), findsOneWidget);
    expect(find.byKey(const Key('estado_dieta_pendiente')), findsNothing);
    expect(find.text('Pendiente de generar'), findsNothing);
  });

  testWidgets('UX2-02 hoja de sustitución: error con reintento y cierre',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1194, 4200);
    addTearDown(tester.view.reset);
    final perfiles = RepositorioPerfilMemoria();
    await perfiles.guardar(perfilCompletoPrueba);
    final planes = RepositorioPlanesMemoria();
    final dietas = _DietasSustitutosFallan(perfiles, planes);
    await dietas.generar(noviembre2026());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PantallaDietaActual(
            servicio: dietas,
            informes: ServicioInformes(
              renderizar: (_) async => Uint8List(0),
              renderizarInforme: (_) async => Uint8List(0),
              exportador: ExportadorFalso(),
            ),
            reloj: noviembre2026,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('alt_almuerzo_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sustituir_almuerzo_0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('error_sustitucion')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.byKey(const Key('reintentar_sustitucion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sin_sustitutos')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cerrar_sustitucion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hoja_sustitucion')), findsNothing);
  });
}

/// IA que responde según el documento: el primero siempre basura.
class _IaPorDocumento extends MotorIaFalso {
  _IaPorDocumento(this.base, this.contar);
  final MotorIaFalso base;
  final void Function() contar;
  int _llamadas = 0;

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    if (instruccion.startsWith('Redacta')) return narrativa;
    contar();
    _llamadas++;
    // Primer documento: reintentos con basura; después, válido.
    if (_llamadas <= 3) return 'no es json';
    return '{"tipo":"analitica","fecha":null,"resumen":"ok","resultados":[],'
        '"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],'
        '"recomendaciones":[]}';
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) =>
      redactar(instruccion, casoUso: casoUso);
}

class _IaBloqueante extends MotorIaFalso {
  _IaBloqueante(this.bloqueo);
  final Completer<String> bloqueo;
  final Completer<void> enCurso = Completer<void>();

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    if (instruccion.startsWith('Redacta')) return narrativa;
    if (!enCurso.isCompleted) enCurso.complete();
    return bloqueo.future;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) =>
      redactar(instruccion, casoUso: casoUso);
}

class _GestorQueFalla implements GestorClave {
  bool fallar = true;
  @override
  Future<EstadoClave> estado() async {
    if (fallar) throw StateError('Keystore no responde');
    return EstadoClave.lista;
  }

  @override
  Future<bool> protegida() async => false;
  @override
  Future<void> proteger(String contrasena) async {}
  @override
  Future<bool> recuperar(String contrasena) async => false;
  @override
  Future<void> empezarDeCero() async {}
  @override
  Future<void> borrarDefinitivamente() async {}
}

class _PlanesQueFallan implements RepositorioPlanes {
  @override
  Future<List<PlanMensual>> listar() async => const [];
  @override
  Future<void> guardar(PlanMensual plan) async {}
  @override
  Future<List<ResumenPlan>> indice() async => const [];
  @override
  Future<PlanMensual?> ultimoDelMes(int anio, int mes) async =>
      throw StateError('almacén no responde');
}

class _DietasSustitutosFallan extends ServicioDietas {
  _DietasSustitutosFallan(RepositorioPerfil perfiles, RepositorioPlanes planes)
      : super(
          perfiles: perfiles,
          planes: planes,
          cargarBase: () async => basePrueba,
        );
  int _intentos = 0;
  @override
  Future<List<PropuestaSustitucion>> sustitutos(
    PlanMensual plan,
    int comida,
    int alternativa,
    int indice,
  ) async {
    if (_intentos++ == 0) throw StateError('fallo inyectado');
    return const [];
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/application/copias/compresion_copia.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/copias/instantaneas.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/application/identidad/servicio_acceso_local.dart';
import 'package:nutriapp/application/identidad/servicio_cuenta.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/data/identidad/almacen_credencial_local.dart';
import 'package:nutriapp/data/identidad/almacen_sesion.dart';
import 'package:nutriapp/data/identidad/autenticacion_google_firebase.dart';
import 'package:nutriapp/data/identidad/contexto_almacen.dart';
import 'package:nutriapp/data/identidad/migracion_almacen_local.dart';
import 'package:nutriapp/data/plataforma/almacen_clave_seguro.dart';
import 'package:nutriapp/domain/identidad/politica_copia.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';

class _CanalNulo implements CanalCopias {
  @override
  Future<bool> exportar(Uint8List bytes, String nombreArchivo) async => true;
  @override
  Future<Uint8List?> importar() async => null;
}

class _ClavePorIdentidad implements AlmacenClave {
  _ClavePorIdentidad(this.identidad);
  final String Function() identidad;
  final claves = <String, List<int>>{};
  bool fallarEscribir = false;

  @override
  Future<List<int>?> leer() async => claves[identidad()];
  @override
  Future<void> escribir(List<int> clave) async {
    if (fallarEscribir) throw StateError('keystore caído');
    claves[identidad()] = List.of(clave);
  }

  @override
  Future<void> borrar() async => claves.remove(identidad());
}

class _DriveTokenFijo extends ClienteDriveAppDataMemoria {
  String? tokenFijo;
  var buscarRemotoNuevo = false;

  @override
  ClienteDriveAppData conToken(String token) {
    tokenFijo = token;
    return this;
  }
}

void main() {
  group('RA3-SEG-27/26 identidad e importación estrictas', () {
    test('uid «.» y variantes se rechazan; sesión corrupta declarada', () {
      for (final uid in ['.', '..', '.algo', '-x', '_x', 'a/b', 'a' * 129]) {
        expect(
          () => RutasCopia.uidGoogleSeguro(uid),
          throwsArgumentError,
          reason: uid,
        );
      }
      expect(RutasCopia.uidGoogleSeguro('uid_abc-1'), 'uid_abc-1');
      final s = SesionCuenta.deJson({'tipo': 'google', 'uid': '.'});
      expect(s.corrupta, isTrue);
      expect(s.esGoogle, isFalse);
    });

    test('manifiesto con tipos/puerto/fragmento manipulados: null', () {
      final base = <String, Object?>{
        'build': 400,
        'apk': 'https://github.com/x/nutriapp-400.apk',
        'tamano': 1000,
        'sha256': 'a' * 64,
        'firma_sha256': 'b' * 64,
      };
      expect(VersionDisponible.deJson(base), isNotNull);
      expect(
        VersionDisponible.deJson({...base, 'build': '400'}),
        isNull,
      );
      expect(
        VersionDisponible.deJson({
          ...base,
          'apk': 'https://github.com:8443/x.apk',
        }),
        isNull,
      );
      expect(
        VersionDisponible.deJson(
            {...base, 'apk': 'https://github.com/x.apk#f'}),
        isNull,
      );
      expect(
        VersionDisponible.deJson({...base, 'notas': 42})?.notas,
        isNull,
      );
    });

    test('paquete manipulado no lanza TypeError: CopiaNoValida', () {
      final casos = <Map<String, Object?>>[
        {'app': 'NUTRIAPP', 'formato': 3, 'creada': 'x', 'documentos': {}},
        {
          'app': 'NUTRIAPP',
          'formato': 2,
          'creada': '2026-01-01T00:00:00Z',
          'documentos': {'perfil': 42},
        },
        {
          'app': 'NUTRIAPP',
          'formato': 2,
          'creada': '2026-01-01T00:00:00Z',
          'documentos': {'drive_dek': <String, Object?>{}},
        },
        {
          'app': 'NUTRIAPP',
          'formato': 2,
          'creada': '2026-01-01T00:00:00Z',
          'documentos': {'perfil': <String, Object?>{}},
          'adjuntos': {'original_x': '!!!no-base64!!!'},
        },
        {
          'app': 'NUTRIAPP',
          'formato': 3, // exige comprimido y va en claro
          'creada': '2026-01-01T00:00:00Z',
          'documentos': {'perfil': <String, Object?>{}},
        },
      ];
      for (final c in casos) {
        expect(
          () => parsearPaqueteCopia(
            Uint8List.fromList(utf8.encode(jsonEncode(c))),
          ),
          throwsA(isA<CopiaNoValida>()),
        );
      }
    });
  });

  group('RA3-SEG-18/20 compresión señalizada y cotas', () {
    test('formato 3 comprimido, señal exterior y legado legible', () async {
      final paquete = empaquetarCopia(
        {
          'perfil': {'peso': 80, 'nota': 'x' * 5000}
        },
        const {},
        '2026-01-01T00:00:00Z',
      );
      final j = jsonDecode(utf8.decode(descomprimirPaquete(paquete))) as Map;
      expect(j['formato'], 3);
      expect(senalCompresionDe(paquete), senalCompresionGzip);
      expect(senalCompresionValida(senalCompresionGzip, paquete), isTrue);
      expect(senalCompresionValida(null, paquete), isTrue); // legado
      expect(senalCompresionValida('otra', paquete), isFalse);
      // Legado sin señal exterior: se sigue leyendo por prefijo NGZ1.
      final contenido = parsearPaqueteCopia(paquete);
      expect((contenido.documentos['perfil'] as Map)['peso'], 80);
      // Cota: un paquete por encima del máximo se rechaza sin descomprimir.
      expect(
        () => descomprimirPaquete(
          Uint8List(maxBytesPaqueteComprimido + 1),
        ),
        throwsA(anything),
      );
      expect(maxBytesPaqueteDescomprimido, lessThan(512 * 1024 * 1024));
    });

    test('sobre de copia con señal contradictoria se rechaza', () async {
      const cifrador = CifradorCopiasArgon2();
      final paquete = empaquetarCopia(
        {
          'perfil': {'peso': 80, 'nota': 'x' * 5000}
        },
        const {},
        '2026-01-01T00:00:00Z',
      );
      final sobre = await cifrador.cifrar(paquete, 'contrasena-segura-1');
      final j = jsonDecode(utf8.decode(sobre)) as Map<String, Object?>;
      expect(j['compresion'], senalCompresionGzip);
      j['compresion'] = 'inventada';
      await expectLater(
        cifrador.descifrar(
          Uint8List.fromList(utf8.encode(jsonEncode(j))),
          'contrasena-segura-1',
        ),
        throwsA(anything),
      );
    });
  });

  group('RA3-SEG-16 restauración estricta', () {
    test('copia vacía no sustituye los datos actuales', () async {
      final almacen = AlmacenDocumentosMemoria();
      await almacen.guardar('perfil', {'peso': 80});
      final copias = ServicioCopias(
        almacen: almacen,
        cifrador: const CifradorCopiasArgon2(),
        canal: _CanalNulo(),
      );
      await expectLater(
        copias.restaurar(ContenidoCopia(DateTime.utc(2026), const {})),
        throwsA(isA<CopiaNoValida>()),
      );
      expect(await almacen.leer('perfil'), {'peso': 80});
    });
  });

  group('RA3-SEG-03/04/17 cliente Drive', () {
    test('precondiciones: esperarAusente, versión y 404 al borrar', () async {
      final drive = ClienteDriveAppDataMemoria();
      final a = await drive.subir(
          nombre: 'nutriapp.copia',
          bytes: Uint8List.fromList([1]),
          esperarAusente: true);
      await expectLater(
        drive.subir(
            nombre: 'nutriapp.copia',
            bytes: Uint8List.fromList([2]),
            esperarAusente: true),
        throwsA(
          isA<ErrorDrive>().having((e) => e.codigo, 'codigo', 412),
        ),
      );
      await expectLater(
        drive.subir(
            nombre: 'nutriapp.copia',
            bytes: Uint8List.fromList([2]),
            idExistente: a.id,
            versionEsperada: 'otra'),
        throwsA(
          isA<ErrorDrive>().having((e) => e.codigo, 'codigo', 412),
        ),
      );
      await expectLater(
        drive.borrar('no-existe'),
        throwsA(
          isA<ErrorDrive>().having((e) => e.codigo, 'codigo', 404),
        ),
      );
      // La copia original sigue intacta tras los 412.
      expect(await drive.descargar(a.id), [1]);
    });
  });

  group('RA3-SEG-01/02/07/11/12/25 almacén cifrado', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('ra3seg');
    });
    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('registro diferido se cifra con la clave de su cuenta', () async {
      var identidad = 'google:uidA';
      final dirs = {
        'google:uidA': Directory('${tmp.path}/a'),
        'google:uidB': Directory('${tmp.path}/b'),
      };
      final clave = _ClavePorIdentidad(() => identidad);
      final almacen = AlmacenCifrado(
        clave: clave,
        directorio: () async => dirs[identidad]!..createSync(recursive: true),
        identidadEspacio: () => identidad,
      );
      await almacen.guardar('perfil', {'peso': 80});
      // Cambio de cuenta con el registro de A aún pendiente de volcar.
      identidad = 'google:uidB';
      await almacen.guardar('perfil', {'peso': 60});
      await almacen.esperarRegistroPendiente();
      identidad = 'google:uidA';
      final registroA = await almacen.registroCambios();
      expect(registroA, isNotEmpty);
      expect(
        registroA.every((e) => e['documento'] == 'perfil'),
        isTrue,
      );
      expect(await almacen.leer('perfil'), {'peso': 80});
      identidad = 'google:uidB';
      expect(await almacen.leer('perfil'), {'peso': 60});
      expect(await almacen.registroCambios(), isNotEmpty);
    });

    test('operación encolada aborta si la identidad cambió', () async {
      var identidad = 'local';
      final dir = Directory('${tmp.path}/x')..createSync(recursive: true);
      final almacen = AlmacenCifrado(
        clave: _ClavePorIdentidad(() => identidad),
        directorio: () async => dir,
        identidadEspacio: () => identidad,
      );
      await almacen.guardar('perfil', {'peso': 80});
      final pendiente = almacen.guardar('perfil', {'peso': 81});
      identidad = 'google:uidB';
      await expectLater(pendiente, throwsA(isA<SesionCambiada>()));
    });

    test('clave no queda en memoria si el Keystore falla al escribir',
        () async {
      final clave = _ClavePorIdentidad(() => 'local')..fallarEscribir = true;
      final almacen = AlmacenCifrado(
        clave: clave,
        directorio: () async =>
            Directory('${tmp.path}/y')..createSync(recursive: true),
        identidadEspacio: () => 'local',
      );
      await expectLater(
        almacen.guardar('perfil', {'peso': 80}),
        throwsA(anything),
      );
      // Sin clave fijada: al arreglar el Keystore, estrena y guarda.
      clave.fallarEscribir = false;
      await almacen.guardar('perfil', {'peso': 80});
      expect(await almacen.leer('perfil'), {'peso': 80});
    });

    test('empezar de cero estrena clave y hay-datos ve binarios', () async {
      final clave = _ClavePorIdentidad(() => 'local');
      final dir = Directory('${tmp.path}/z');
      final almacen = AlmacenCifrado(
        clave: clave,
        directorio: () async => dir,
        identidadEspacio: () => 'local',
      );
      await almacen.guardarAdjuntoCopia('original_foto', Uint8List(0));
      // RA3-SEG-25: binario vacío v2 (31 bytes) se lee como vacío.
      expect(await almacen.leerAdjuntoCopia('original_foto'), Uint8List(0));
      // RA3-SEG-12: solo hay un adjunto y aun así «hay datos».
      expect(await almacen.hayDatosUsuario(), isTrue);
      final claveAntes = await almacen.claveActualBytes();
      await almacen.empezarDeCero();
      expect(await almacen.hayDatosUsuario(), isFalse);
      await almacen.guardar('perfil', {'peso': 70});
      final claveDespues = await almacen.claveActualBytes();
      expect(claveDespues, isNot(claveAntes));
    });

    test('respaldo de clave: ida y vuelta y clave antigua rechazada', () async {
      final clave = _ClavePorIdentidad(() => 'local');
      final dir = Directory('${tmp.path}/w')..createSync(recursive: true);
      final almacen = AlmacenCifrado(
        clave: clave,
        directorio: () async => dir,
        cifradorRespaldo: const CifradorCopiasArgon2(),
        identidadEspacio: () => 'local',
      );
      await almacen.guardar('perfil', {'peso': 80});
      await almacen.proteger('contrasena-segura-1');
      expect(await almacen.protegida(), isTrue);
      // Respaldo manipulado en estructura: ya no se declara protegida.
      final respaldo = File('${dir.path}/llave_respaldo.json');
      final original = await respaldo.readAsString();
      await respaldo.writeAsString('{"app":"NUTRIAPP"}');
      expect(await almacen.protegida(), isFalse);
      await respaldo.writeAsString(original);
      expect(await almacen.recuperar('contrasena-segura-1'), isTrue);
      expect(await almacen.leer('perfil'), {'peso': 80});
    });
  });

  group('RA3-SEG-06/08 acceso local y borrado de cuenta', () {
    test('puerta local no actúa en sesión Google', () async {
      final servicio = ServicioAccesoLocal(
        almacen: AlmacenCredencialLocalMemoria(),
        esSesionLocal: () => false,
      );
      await expectLater(
        servicio.crear('usuario', 'contrasena-segura-1'),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        servicio.entrar('usuario', 'contrasena-segura-1'),
        throwsA(isA<StateError>()),
      );
      await expectLater(
          servicio.borrarCredencial(), throwsA(isA<StateError>()));
    });

    test('orden de borrado: datos locales antes que eliminar la cuenta',
        () async {
      final orden = <String>[];
      final auth = AutenticacionGoogleFalsa()
        ..usuario = const UsuarioGoogle(uid: 'uidA', correo: 'a@x.test');
      final contexto = ContextoAlmacen(raizFija: Directory.systemTemp);
      final cuenta = ServicioCuenta(
        auth: auth,
        sesiones: AlmacenSesionMemoria(),
        contexto: contexto,
      );
      await cuenta.eliminarCuentaGoogle(
        antesDeCambiarSesion: () async => orden.add('datos'),
      );
      orden.add('fin');
      expect(orden.first, 'datos');
      expect(cuenta.sesion.esLocal, isTrue);
    });
  });

  group('RA3-SEG-09/01 instantáneas verificadas', () {
    test('verificar parsea y valida propietario; ajena no se abre', () async {
      final datos = AlmacenDocumentosMemoria();
      await datos.guardar('perfil', {'peso': 80});
      var propietario = 'google:uidA';
      final servicio = ServicioInstantaneas(
        datos: datos,
        destino: AlmacenInstantaneasMemoria(),
        propietario: () => propietario,
        identidadEspacio: () => propietario,
      );
      final creada = await servicio.crear(motivo: 'manual');
      expect(creada.verificada, isTrue);
      expect(await servicio.verificar(creada.id), isTrue);
      propietario = 'google:uidB';
      expect(await servicio.verificar(creada.id), isFalse);
      expect(await servicio.contenido(creada.id), isNull);
    });
  });

  group('RA3-SEG-04/01 Drive: dedupe estricto y token fijado', () {
    test('sin sobre emparejado no declara «al día»: resube', () async {
      final almacen = AlmacenDocumentosMemoria();
      await almacen.guardar('perfil', {'peso': 80});
      final drive = _DriveTokenFijo();
      final auth = AutenticacionGoogleFalsa()
        ..usuario = const UsuarioGoogle(uid: 'uidA', correo: 'a@x.test')
        ..alcanceDrive = true;
      var sesion = const SesionCuenta.google(uid: 'uidA', correo: 'a@x.test');
      ServicioCopiaDrive servicio() => ServicioCopiaDrive(
            almacen: almacen,
            copias: ServicioCopias(
              almacen: almacen,
              cifrador: const CifradorCopiasArgon2(),
              canal: _CanalNulo(),
              identidadEspacio: () => 'google:uidA',
            ),
            auth: auth,
            drive: drive,
            sesion: () => sesion,
            hayRed: () => true,
            reloj: () => DateTime.utc(2026, 12, 21, 12),
          );
      final s = servicio();
      final e1 = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
      expect(e1.fase, FaseCopiaDrive.lista, reason: e1.mensaje);
      expect(drive.tokenFijo, isNotNull);
      final subidas1 = drive.subidas;
      // Segunda vez sin cambios: dedupe válido, no resube la copia.
      final e2 = await s.hacerCopiaAhora();
      expect(e2.fase, FaseCopiaDrive.lista, reason: e2.mensaje);
      expect(drive.subidas, subidas1);
      // Se rompe el emparejamiento: fuera el sobre. Ya no puede
      // declarar «al día» sin copia válida emparejada.
      final sobre = drive.archivos.entries
          .firstWhere((e) => e.value.nombre == 'nutriapp.sobre');
      drive.archivos.remove(sobre.key);
      final e3 = await s.hacerCopiaAhora();
      // Sin sobre emparejado NO declara «al día»: pide la frase.
      expect(e3.mensaje, isNot(contains('ya está al día')));
      expect(e3.requiereFrase, isTrue, reason: e3.mensaje);
      final e4 = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
      expect(e4.fase, FaseCopiaDrive.lista, reason: e4.mensaje);
      expect(drive.subidas, greaterThan(subidas1));
      sesion = const SesionCuenta.local();
      expect(sesion.esLocal, isTrue);
    });
  });

  group('RA3-SEG-14 migración local reanudable', () {
    test('marca previa con legado, conflicto apartado y credencial', () async {
      final tmp = await Directory.systemTemp.createTemp('ra3mig');
      addTearDown(() => tmp.delete(recursive: true));
      final local = Directory('${tmp.path}/cuentas/local');
      await local.create(recursive: true);
      await File('${tmp.path}/.migracion_local_v1').writeAsString('hecha');
      await File('${tmp.path}/perfil.cifrado').writeAsString('legado');
      await File('${tmp.path}/credencial_acceso.json')
          .writeAsString('{"usuario":"u"}');
      await File('${local.path}/perfil.cifrado').writeAsString('actual');
      await MigracionAlmacenLocal.aplicar(tmp);
      // El destino no se pisa; el legado queda apartado, no huérfano.
      expect(
        await File('${local.path}/perfil.cifrado').readAsString(),
        'actual',
      );
      expect(await File('${tmp.path}/perfil.cifrado').exists(), isFalse);
      final apartados = await local
          .list()
          .where((e) => e.path.contains('.conflicto_'))
          .length;
      expect(apartados, 1);
      expect(
        await File('${local.path}/credencial_acceso.json').exists(),
        isTrue,
      );
    });
  });

  group('RA3-SEG-29 migración secure storage verificada', () {
    test('legado se conserva si la verificación nativa falla', () async {
      FlutterSecureStorage.setMockInitialValues({
        'nutriapp_clave_datos_v1': base64Encode(List.filled(32, 7)),
      });
      final canal = _CanalKeystoreFalso(fallarRelectura: true);
      final almacen = AlmacenClaveSeguro(
        const FlutterSecureStorage(),
        null,
        canal,
      );
      expect(await almacen.leer(), List.filled(32, 7));
      // No se borró el legado: sigue legible sin canal nativo.
      final soloLegado = AlmacenClaveSeguro(const FlutterSecureStorage());
      expect(await soloLegado.leer(), List.filled(32, 7));
    });

    test('migración verificada borra el legado y lee de nativo', () async {
      FlutterSecureStorage.setMockInitialValues({
        'nutriapp_clave_datos_v1': base64Encode(List.filled(32, 9)),
      });
      final canal = _CanalKeystoreFalso();
      final almacen = AlmacenClaveSeguro(
        const FlutterSecureStorage(),
        null,
        canal,
      );
      expect(await almacen.leer(), List.filled(32, 9));
      expect(canal.valores['nutriapp_clave_datos_v1'], isNotNull);
      final soloLegado = AlmacenClaveSeguro(const FlutterSecureStorage());
      expect(await soloLegado.leer(), isNull);
      expect(await almacen.leer(), List.filled(32, 9));
    });
  });

  group('RA3-SEG-22 estado nativo desfasado', () {
    test('cambio de publicada emite aunque la fase no cambie', () async {
      final instalador = _InstaladorNativoFalso();
      final servicio = ServicioActualizacion(
        buildInstalado: 366,
        fuente: _FuenteNula(),
        instalador: instalador,
      );
      var emisiones = 0;
      final sub = servicio.cambios.listen((_) => emisiones++);
      addTearDown(sub.cancel);
      instalador.estado = {
        'publicada': 367,
        'permiso': true,
        'descargada': false,
      };
      await servicio.refrescarEstadoNativo();
      expect(servicio.fase, FaseActualizacion.descargando);
      instalador.estado = {
        'publicada': 368,
        'permiso': true,
        'descargada': false,
      };
      await servicio.refrescarEstadoNativo();
      await Future<void>.delayed(Duration.zero);
      expect(servicio.disponible?.build, 368);
      expect(emisiones, greaterThanOrEqualTo(2));
      instalador.estado = {
        'publicada': 368,
        'permiso': true,
        'descargada': true,
      };
      await servicio.refrescarEstadoNativo();
      expect(servicio.fase, FaseActualizacion.lista);
    });
  });

  group('RA3-SEG-15/10/19 vínculo, purga y foto consistente', () {
    test('token de otra cuenta Google se rechaza aunque el correo coincida',
        () {
      expect(
        vinculoTokenGoogleValido(
          proveedores: [(providerId: 'google.com', uid: 'subA')],
          idCuentaGoogle: 'subB',
          correoCuenta: 'a@x.test',
          correoEsperado: 'a@x.test',
        ),
        isFalse,
      );
      expect(
        vinculoTokenGoogleValido(
          proveedores: [(providerId: 'password', uid: 'subA')],
          idCuentaGoogle: 'subA',
        ),
        isFalse,
      );
      expect(
        vinculoTokenGoogleValido(
          proveedores: [(providerId: 'google.com', uid: 'subA')],
          idCuentaGoogle: 'subA',
          correoCuenta: 'nuevo@x.test',
          correoEsperado: 'nuevo@x.test',
        ),
        isTrue,
      );
    });

    test('purga clínica alcanza apartado, registro e índice', () async {
      final tmp = await Directory.systemTemp.createTemp('ra3purga');
      addTearDown(() => tmp.delete(recursive: true));
      final dir = Directory('${tmp.path}/local')..createSync(recursive: true);
      final almacen = AlmacenCifrado(
        clave: _ClavePorIdentidad(() => 'local'),
        directorio: () async => dir,
        identidadEspacio: () => 'local',
      );
      await almacen.guardar('clinico_doc_abc', {'diagnostico': 'x'});
      await almacen.guardar('perfil', {'peso': 80});
      // Apartado con copia del documento clínico dentro.
      final apartado = Directory('${dir.path}/apartado_1')
        ..createSync(recursive: true);
      final original = File('${dir.path}/clinico_doc_abc.cifrado');
      await original.copy('${apartado.path}/clinico_doc_abc.cifrado');
      await almacen.purgarDocumentoClinico('abc');
      expect(await almacen.leer('clinico_doc_abc'), isNull);
      expect(
        await File('${apartado.path}/clinico_doc_abc.cifrado').exists(),
        isFalse,
      );
      expect(await almacen.leer('perfil'), {'peso': 80});
      final registro = await almacen.registroCambios();
      expect(
        registro.any((e) => '${e['documento']}'.contains('abc')),
        isFalse,
      );
    });

    test('foto consistente reintenta si el contenido cambia a mitad', () async {
      final almacen = _AlmacenQueCambia();
      await almacen.guardar('perfil', {'peso': 80});
      final copias = ServicioCopias(
        almacen: almacen,
        cifrador: const CifradorCopiasArgon2(),
        canal: _CanalNulo(),
        identidadEspacio: () => 'local',
      );
      final foto = await copias.fotoConsistente('local');
      expect(foto.$1['perfil'], isNotNull);
      expect(almacen.lecturas, greaterThan(1));
    });
  });
}

class _AlmacenQueCambia extends AlmacenDocumentosMemoria {
  var lecturas = 0;
  var _cambiado = false;

  @override
  Future<List<String>> nombres() async {
    lecturas++;
    if (!_cambiado) {
      _cambiado = true;
      // Mutación a mitad de foto: la versión cambia y debe reintentar.
      await guardar('perfil', {'peso': 81});
    }
    return super.nombres();
  }
}

class _CanalKeystoreFalso implements CanalClaveKeystore {
  _CanalKeystoreFalso({this.fallarRelectura = false});
  final bool fallarRelectura;
  final valores = <String, String>{};

  @override
  Future<String?> leer(String nombre) async {
    if (!valores.containsKey(nombre)) return null;
    return fallarRelectura ? 'distinto' : valores[nombre];
  }

  @override
  Future<void> escribir(String nombre, String valor) async =>
      valores[nombre] = valor;
  @override
  Future<void> borrar(String nombre) async => valores.remove(nombre);
}

class _FuenteNula implements FuenteActualizaciones {
  @override
  Future<VersionDisponible?> ultima() async => null;
}

class _InstaladorNativoFalso implements InstaladorApk {
  Map<String, Object?> estado = const {};

  @override
  bool get nativo => true;
  @override
  Future<void> comprobarNativo() async {}
  @override
  Future<bool> permisoConcedido() async => true;
  @override
  Future<void> pedirPermiso() async {}
  @override
  Future<bool> silenciosa() async => true;
  @override
  Future<String> descargar(
    VersionDisponible v,
    void Function(int porcentaje) progreso,
  ) async =>
      '';
  @override
  Future<void> instalar(String ruta) async {}
  @override
  Future<String?> diagnostico() async => null;
  @override
  Future<Map<String, Object?>?> estadoNativo() async => estado;
  @override
  Future<void> instalarAhoraNativo() async {}
}

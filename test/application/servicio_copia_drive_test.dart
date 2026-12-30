import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/data/copias/cifrador_drive.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';

class _CanalNulo implements CanalCopias {
  @override
  Future<bool> exportar(Uint8List bytes, String nombreArchivo) async => true;
  @override
  Future<Uint8List?> importar() async => null;
}

void main() {
  late AlmacenDocumentosMemoria almacen;
  late ClienteDriveAppDataMemoria drive;
  late AutenticacionGoogleFalsa auth;
  var sesion = const SesionCuenta.google(
    uid: 'uid_abc-1',
    correo: 'a@ejemplo.test',
  );
  var hayRed = true;

  ServicioCopiaDrive servicio() => ServicioCopiaDrive(
        almacen: almacen,
        copias: ServicioCopias(
          almacen: almacen,
          cifrador: _CifradorNoUsado(),
          canal: _CanalNulo(),
        ),
        auth: auth,
        drive: drive,
        sesion: () => sesion,
        hayRed: () => hayRed,
        reloj: () => DateTime.utc(2026, 12, 21, 12),
      );

  setUp(() {
    almacen = AlmacenDocumentosMemoria();
    drive = ClienteDriveAppDataMemoria();
    auth = AutenticacionGoogleFalsa()
      ..usuario =
          const UsuarioGoogle(uid: 'uid_abc-1', correo: 'a@ejemplo.test')
      ..alcanceDrive = true;
    sesion = const SesionCuenta.google(
      uid: 'uid_abc-1',
      correo: 'a@ejemplo.test',
    );
    hayRed = true;
  });

  test(
    'sube cifrado, no deja texto clínico en Drive y restaura en otro almacén',
    () async {
      await almacen.guardar('perfil', {'peso': 80, 'nota': 'secreto-clinico'});
      final s = servicio();
      final e = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
      expect(e.fase, FaseCopiaDrive.lista);
      expect(drive.archivos, isNotEmpty);
      for (final a in drive.archivos.values) {
        expect(
          utf8.decode(a.bytes, allowMalformed: true),
          isNot(contains('secreto-clinico')),
        );
      }

      // Otro dispositivo: almacén vacío, misma cuenta, mismo Drive.
      final otro = AlmacenDocumentosMemoria();
      final s2 = ServicioCopiaDrive(
        almacen: otro,
        copias: ServicioCopias(
          almacen: otro,
          cifrador: _CifradorNoUsado(),
          canal: _CanalNulo(),
        ),
        auth: auth,
        drive: drive,
        sesion: () => sesion,
        hayRed: () => true,
      );
      final r = await s2.restaurarDesdeDrive(frase: 'frase-de-copia-segura');
      expect(r.fase, FaseCopiaDrive.lista);
      expect(await otro.leer('perfil'), {
        'peso': 80,
        'nota': 'secreto-clinico',
      });
    },
  );

  test(
    'sin red encola y al volver la conexión reintenta sin perder datos locales',
    () async {
      await almacen.guardar('perfil', {'peso': 77});
      hayRed = false;
      final s = servicio();
      final e = await s.hacerCopiaAhora();
      expect(e.fase, FaseCopiaDrive.pendiente);
      expect(e.pendiente, isTrue);
      expect(await almacen.leer('perfil'), {'peso': 77});
      expect(drive.subidas, 0);

      hayRed = true;
      await s.alVolverLaRed();
      expect(s.estado.value.requiereFrase, isTrue);
      expect(drive.subidas, 0);
      final e2 = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
      expect(e2.fase, FaseCopiaDrive.lista);
      expect(drive.subidas, greaterThan(0));
    },
  );

  test('fallo temporal de Drive encola y el reintento sube', () async {
    await almacen.guardar('perfil', {'peso': 66});
    final s = servicio();
    final creada = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(creada.fase, FaseCopiaDrive.lista);
    drive.fallarSiguiente = true;
    final e = await s.hacerCopiaAhora();
    expect(e.pendiente, isTrue);
    await s.alVolverLaRed();
    expect(s.estado.value.fase, FaseCopiaDrive.lista);
  });

  test('copia alterada no restaura nada', () async {
    await almacen.guardar('perfil', {'peso': 80});
    final s = servicio();
    final hecha = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(hecha.fase, FaseCopiaDrive.lista, reason: hecha.mensaje);
    final copia = drive.archivos.entries.firstWhere(
      (e) => e.value.nombre == 'nutriapp.copia',
    );
    final roto = Uint8List.fromList(copia.value.bytes);
    roto[roto.length - 5] ^= 0xff;
    drive.archivos[copia.key] = (
      nombre: copia.value.nombre,
      bytes: roto,
      modificado: copia.value.modificado,
      version: copia.value.version,
      propiedades: copia.value.propiedades,
    );

    final otro = AlmacenDocumentosMemoria();
    await otro.guardar('perfil', {'peso': 1});
    final s2 = ServicioCopiaDrive(
      almacen: otro,
      copias: ServicioCopias(
        almacen: otro,
        cifrador: _CifradorNoUsado(),
        canal: _CanalNulo(),
      ),
      auth: auth,
      drive: drive,
      sesion: () => sesion,
    );
    final r = await s2.restaurarDesdeDrive(frase: 'frase-de-copia-segura');
    expect(r.fase, FaseCopiaDrive.error);
    expect(await otro.leer('perfil'), {'peso': 1});
  });

  test('Drive vacío informa y no toca el almacén', () async {
    await almacen.guardar('perfil', {'peso': 50});
    final r = await servicio().restaurarDesdeDrive();
    expect(r.mensaje, contains('No hay ninguna copia'));
    expect(await almacen.leer('perfil'), {'peso': 50});
  });

  test(
    'la cola de Drive se detiene tras 5 reintentos y pide acción manual',
    () async {
      await almacen.guardar('perfil', {'peso': 70});
      final s = servicio();
      await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
      hayRed = false;
      await s.hacerCopiaAhora();
      expect(s.estado.value.pendiente, isTrue);
      hayRed = true;
      for (var i = 0; i < ServicioCopiaDrive.maxReintentosCola; i++) {
        drive.fallarSiguiente = true;
        await s.alVolverLaRed();
      }
      await s.alVolverLaRed();
      expect(s.estado.value.fase, FaseCopiaDrive.error);
      expect(s.estado.value.mensaje, contains('5 intentos'));
      expect(await almacen.leer('perfil'), {'peso': 70});
    },
  );

  test('SEG-02 sin frase no se sube nada en formato autodescifrable', () async {
    await almacen.guardar('perfil', {'peso': 80});
    final e = await servicio().hacerCopiaAhora();
    expect(e.requiereFrase, isTrue);
    expect(drive.archivos, isEmpty);
  });

  test('SEG-02 sobre v1: pausa, migra con frase y rota la DEK', () async {
    await almacen.guardar('perfil', {'peso': 80});
    final cifrador = CifradorDriveAesGcm();
    final dekVieja = cifrador.nuevaDek();
    await drive.subir(
      nombre: ServicioCopiaDrive.nombreSobre,
      bytes:
          await cifrador.envolverDekLegadoV1(uid: 'uid_abc-1', dek: dekVieja),
    );
    await drive.subir(
      nombre: ServicioCopiaDrive.nombreCopia,
      bytes: await cifrador.cifrarCopia(
        uid: 'uid_abc-1',
        dek: dekVieja,
        claro: utf8.encode(
            '{"app":"NUTRIAPP","formato":2,"creada":"2026-12-20T00:00:00.000Z","documentos":{"perfil":{"peso":79}},"adjuntos":{}}'),
        creada: DateTime.utc(2026, 12, 20),
      ),
    );
    final s = servicio();
    // SEG-09: dispositivo sin copia local previa: primero avisa del
    // conflicto con la copia remota; al repetir pide la frase (SEG-02).
    final aviso = await s.hacerCopiaAhora();
    expect(aviso.fase, FaseCopiaDrive.conflicto);
    final pausa = await s.hacerCopiaAhora();
    expect(pausa.requiereFrase, isTrue);
    expect(pausa.sobreLegado, isTrue);
    final e = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(e.fase, FaseCopiaDrive.lista);
    final sobre = drive.archivos.values
        .firstWhere((a) => a.nombre == ServicioCopiaDrive.nombreSobre)
        .bytes;
    expect(cifrador.versionSobre(sobre), 2);
    final dekNueva = await cifrador.desenvolverDek(
      uid: 'uid_abc-1',
      sobre: sobre,
      frase: 'frase-de-copia-segura',
    );
    expect(dekNueva, isNot(dekVieja));
  });

  test(
      'SEG-05/06/08 DEK no viaja, token ajeno se rechaza y borrar Drive limpia',
      () async {
    await almacen.guardar('perfil', {'peso': 80});
    await almacen.guardar('drive_dek', {
      'dek': base64Encode(List<int>.filled(32, 9)),
    });
    final s = servicio();
    final hecha = await s.hacerCopiaAhora(frase: 'frase-de-copia-segura');
    expect(hecha.fase, FaseCopiaDrive.lista, reason: hecha.mensaje);
    final copia = drive.archivos.values
        .firstWhere((a) => a.nombre == ServicioCopiaDrive.nombreCopia)
        .bytes;
    expect(utf8.decode(copia), isNot(contains('drive_dek')));
    auth.correoToken = 'otra@ejemplo.test';
    final rechazada = await s.hacerCopiaAhora();
    expect(rechazada.fase, FaseCopiaDrive.error);
    auth.correoToken = null;
    final borrada = await s.borrarCopiaDrive();
    expect(borrada.fase, FaseCopiaDrive.lista);
    expect(drive.archivos, isEmpty);
    expect(await almacen.leer('drive_dek'), isNull);
  });

  test('en modo local no copia a Drive', () async {
    sesion = const SesionCuenta.local();
    final e = await servicio().hacerCopiaAhora();
    expect(e.fase, FaseCopiaDrive.error);
    expect(drive.subidas, 0);
  });
}

class _CifradorNoUsado implements CifradorCopias {
  @override
  Future<Uint8List> cifrar(List<int> claro, String contrasena) async =>
      Uint8List.fromList(claro);
  @override
  Future<Uint8List> descifrar(List<int> archivo, String contrasena) async =>
      Uint8List.fromList(archivo);
}

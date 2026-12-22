import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';

class _CanalNulo implements CanalCopias {
  @override
  Future<void> exportar(Uint8List bytes, String nombreArchivo) async {}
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
    auth = AutenticacionGoogleFalsa();
    sesion = const SesionCuenta.google(uid: 'uid_abc-1');
    hayRed = true;
  });

  test(
    'sube cifrado, no deja texto clínico en Drive y restaura en otro almacén',
    () async {
      await almacen.guardar('perfil', {'peso': 80, 'nota': 'secreto-clinico'});
      final s = servicio();
      final e = await s.hacerCopiaAhora();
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
      final r = await s2.restaurarDesdeDrive();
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
      expect(s.estado.value.fase, FaseCopiaDrive.lista);
      expect(drive.subidas, greaterThan(0));
    },
  );

  test('fallo temporal de Drive encola y el reintento sube', () async {
    await almacen.guardar('perfil', {'peso': 66});
    drive.fallarSiguiente = true;
    final s = servicio();
    final e = await s.hacerCopiaAhora();
    expect(e.pendiente, isTrue);
    await s.alVolverLaRed();
    expect(s.estado.value.fase, FaseCopiaDrive.lista);
  });

  test('copia alterada no restaura nada', () async {
    await almacen.guardar('perfil', {'peso': 80});
    final s = servicio();
    await s.hacerCopiaAhora();
    final copia = drive.archivos.entries.firstWhere(
      (e) => e.value.nombre == 'nutriapp.copia',
    );
    final roto = Uint8List.fromList(copia.value.bytes);
    roto[roto.length - 5] ^= 0xff;
    drive.archivos[copia.key] = (
      nombre: copia.value.nombre,
      bytes: roto,
      modificado: copia.value.modificado,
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
    final r = await s2.restaurarDesdeDrive();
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
      hayRed = false;
      final s = servicio();
      await s.hacerCopiaAhora();
      expect(s.estado.value.pendiente, isTrue);
      hayRed = true;
      drive.fallarSiguiente = true;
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

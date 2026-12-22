import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/application/identidad/servicio_cuenta.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/identidad/almacen_sesion.dart';
import 'package:nutriapp/data/identidad/contexto_almacen.dart';
import 'package:nutriapp/data/identidad/rutas_almacen.dart';
import 'package:nutriapp/data/plataforma/almacen_clave_seguro.dart';

void main() {
  late Directory raiz;

  setUp(() => raiz = Directory.systemTemp.createTempSync('nutriapp_cuentas'));
  tearDown(() => raiz.deleteSync(recursive: true));

  test(
    'local y Google no se filtran al entrar, cambiar de cuenta ni salir',
    () async {
      final contexto = ContextoAlmacen(raizFija: raiz);
      final almacen = AlmacenCifrado(
        clave: AlmacenClavePorCuentaMemoria(contexto),
        directorio: contexto.directorioActivo,
        respaldoAutomatico: true,
      );
      final auth = AutenticacionGoogleFalsa(
        usuario: const UsuarioGoogle(uid: 'uid_aaa', correo: 'a@ejemplo.test'),
      );
      final cuenta = ServicioCuenta(
        auth: auth,
        sesiones: AlmacenSesionMemoria(),
        contexto: contexto,
        almacen: almacen,
      );

      await cuenta.iniciar();
      await almacen.guardar('perfil', {'quien': 'local', 'peso': 70});
      expect(await almacen.leer('perfil'), {'quien': 'local', 'peso': 70});

      await cuenta.continuarConGoogle();
      expect(await almacen.leer('perfil'), isNull);
      await almacen.guardar('perfil', {'quien': 'google-a', 'peso': 81});

      await cuenta.continuarSinCuenta();
      expect(await almacen.leer('perfil'), {'quien': 'local', 'peso': 70});

      auth.usuario = const UsuarioGoogle(
        uid: 'uid_bbb',
        correo: 'b@ejemplo.test',
      );
      await cuenta.continuarConGoogle();
      expect(await almacen.leer('perfil'), isNull);
      await almacen.guardar('perfil', {'quien': 'google-b'});

      await cuenta.continuarSinCuenta();
      auth.usuario = const UsuarioGoogle(
        uid: 'uid_aaa',
        correo: 'a@ejemplo.test',
      );
      await cuenta.continuarConGoogle();
      expect(await almacen.leer('perfil'), {'quien': 'google-a', 'peso': 81});

      final local = RutasAlmacen.directorioLocal(raiz);
      final ga = RutasAlmacen.directorioGoogle(raiz, 'uid_aaa');
      final gb = RutasAlmacen.directorioGoogle(raiz, 'uid_bbb');
      expect(File('${local.path}/perfil.cifrado').existsSync(), isTrue);
      expect(File('${ga.path}/perfil.cifrado').existsSync(), isTrue);
      expect(File('${gb.path}/perfil.cifrado').existsSync(), isTrue);
    },
  );
}

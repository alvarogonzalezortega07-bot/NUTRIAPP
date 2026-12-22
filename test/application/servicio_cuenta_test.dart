import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/application/identidad/servicio_cuenta.dart';
import 'package:nutriapp/data/identidad/almacen_sesion.dart';
import 'package:nutriapp/data/identidad/contexto_almacen.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';

void main() {
  test(
      'Continuar con Google cambia la sesión y no toca el modo local persistido al salir',
      () async {
    final auth = AutenticacionGoogleFalsa(
      usuario: const UsuarioGoogle(uid: 'uid_abc-1', correo: 'a@ejemplo.test'),
    );
    final sesiones = AlmacenSesionMemoria();
    final contexto = ContextoAlmacen();
    final cuenta = ServicioCuenta(
      auth: auth,
      sesiones: sesiones,
      contexto: contexto,
    );

    expect((await cuenta.iniciar()).esLocal, isTrue);
    final g = await cuenta.continuarConGoogle();
    expect(g.esGoogle, isTrue);
    expect(g.uid, 'uid_abc-1');
    expect((await sesiones.leer()).uid, 'uid_abc-1');
    expect(contexto.directorioActivo, isNotNull);

    final local = await cuenta.continuarSinCuenta();
    expect(local.esLocal, isTrue);
    expect((await sesiones.leer()).esLocal, isTrue);
    expect(auth.salidas, 1);
  });

  test(
      'sin Firebase, Continuar con Google no está disponible y el modo local sigue',
      () async {
    final auth = AutenticacionGoogleFalsa(configurada: false);
    final cuenta = ServicioCuenta(
      auth: auth,
      sesiones: AlmacenSesionMemoria(),
      contexto: ContextoAlmacen(),
    );
    expect(await cuenta.googleDisponible(), isFalse);
    expect((await cuenta.iniciar()).esLocal, isTrue);
    expect(() => cuenta.continuarConGoogle(), throwsStateError);
  });

  test('sesión Google persistida sin Firebase vuelve a modo local', () async {
    final sesiones = AlmacenSesionMemoria(
      const SesionCuenta.google(uid: 'uid_abc-1'),
    );
    final cuenta = ServicioCuenta(
      auth: AutenticacionGoogleFalsa(configurada: false),
      sesiones: sesiones,
      contexto: ContextoAlmacen(),
    );
    expect((await cuenta.iniciar()).esLocal, isTrue);
    expect(cuenta.googleNoRestaurado, isTrue);
    expect((await sesiones.leer()).esGoogle, isTrue);
  });

  test('AutenticacionGoogleNoDisponible no abre sesión', () async {
    const auth = AutenticacionGoogleNoDisponible();
    expect(await auth.disponible(), isFalse);
    expect(await auth.sesionActual(), isNull);
    expect(await auth.entrarSilencioso(), isNull);
  });
}

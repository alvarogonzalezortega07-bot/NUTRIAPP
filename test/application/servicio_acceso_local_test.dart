import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/identidad/servicio_acceso_local.dart';
import 'package:nutriapp/data/identidad/almacen_credencial_local.dart';
import 'package:nutriapp/data/identidad/credencial_local.dart';

void main() {
  ServicioAccesoLocal servicio() => ServicioAccesoLocal(
        almacen: AlmacenCredencialLocalMemoria(),
        credencial: const CredencialLocal(
          memoriaKiB: 32,
          pasadas: 1,
          enAislado: false,
        ),
      );

  test(
    'crea usuario local, no guarda la contraseña y exige verificarla',
    () async {
      final s = servicio();
      expect(await s.hayCredencial(), isFalse);
      await s.crear('alvaro', 'clave-segura');
      expect(await s.hayCredencial(), isTrue);
      expect(s.desbloqueado, isTrue);
      expect(await s.usuario(), 'alvaro');
      final registro = await s.almacen.leer();
      expect(registro!.contieneContrasena, isFalse);
      expect(registro.aJson().toString(), isNot(contains('clave-segura')));

      s.bloquear();
      expect(s.desbloqueado, isFalse);
      expect(await s.entrar('alvaro', 'otra-clave'), isFalse);
      expect(await s.entrar('otro', 'clave-segura'), isFalse);
      expect(await s.entrar('alvaro', 'clave-segura'), isTrue);
      expect(s.desbloqueado, isTrue);
    },
  );

  test('rechaza usuario vacío o contraseña corta', () async {
    final s = servicio();
    expect(() => s.crear('  ', 'clave-segura'), throwsArgumentError);
    expect(() => s.crear('alvaro', 'corta'), throwsArgumentError);
  });

  test('SEG-04 la contraseña envuelve la clave y el bloqueo la olvida',
      () async {
    final clave = GestorClaveMemoria(estadoInicial: EstadoClave.sinDatos);
    final s = ServicioAccesoLocal(
      almacen: AlmacenCredencialLocalMemoria(),
      credencial: const CredencialLocal(
        memoriaKiB: 32,
        pasadas: 1,
        enAislado: false,
      ),
      claveDatos: clave,
    );
    await s.crear('alvaro', 'clave-segura');
    final registro = await s.almacen.leer();
    expect(registro!.claveEnvuelta, isNotNull);
    expect(clave.requiereContrasenaParaClave, isTrue);
    s.bloquear();
    expect(await s.entrar('alvaro', 'otra-clave'), isFalse);
    expect(await s.entrar('alvaro', 'clave-segura'), isTrue);
  });

  test('SEG-04 freno de intentos persistido', () async {
    var ahora = DateTime.utc(2026, 12, 25, 12);
    final s = ServicioAccesoLocal(
      almacen: AlmacenCredencialLocalMemoria(),
      credencial: const CredencialLocal(
        memoriaKiB: 32,
        pasadas: 1,
        enAislado: false,
      ),
      reloj: () => ahora,
    );
    await s.crear('alvaro', 'clave-segura');
    s.bloquear();
    for (var i = 0; i < 5; i++) {
      expect(await s.entrar('alvaro', 'mala-clave'), isFalse);
    }
    await expectLater(
      s.entrar('alvaro', 'clave-segura'),
      throwsA(isA<AccesoBloqueadoTemporalmente>()),
    );
    ahora = ahora.add(const Duration(minutes: 1));
    expect(await s.entrar('alvaro', 'clave-segura'), isTrue);
  });

  test('SEG-04 no crear acceso sobre datos sin confirmación', () async {
    final clave = GestorClaveMemoria();
    final s = ServicioAccesoLocal(
      almacen: AlmacenCredencialLocalMemoria(),
      credencial: const CredencialLocal(
        memoriaKiB: 32,
        pasadas: 1,
        enAislado: false,
      ),
      claveDatos: clave,
    );
    expect(
      () => s.crear('alvaro', 'clave-segura'),
      throwsA(isA<DatosExistentesSinCredencial>()),
    );
    await s.crear(
      'alvaro',
      'clave-segura',
      confirmarDatosExistentes: true,
    );
    expect(s.desbloqueado, isTrue);
  });
}

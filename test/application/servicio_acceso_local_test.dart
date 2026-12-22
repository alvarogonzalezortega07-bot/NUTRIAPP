import 'package:flutter_test/flutter_test.dart';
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
}

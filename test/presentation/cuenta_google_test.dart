import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/identidad/autenticacion_google.dart';
import 'package:nutriapp/application/identidad/servicio_cuenta.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/data/identidad/almacen_sesion.dart';
import 'package:nutriapp/data/identidad/contexto_almacen.dart';

import '../apoyo.dart';

void main() {
  testWidgets(
    'Ajustes muestra Continuar con Google y el modo local sigue disponible',
    (tester) async {
      await tamanoPrueba(tester, const Size(390, 2200));
      final auth = AutenticacionGoogleFalsa(
        usuario: const UsuarioGoogle(
          uid: 'uid_abc-1',
          correo: 'a@ejemplo.test',
        ),
      );
      final contexto = ContextoAlmacen();
      final cuenta = ServicioCuenta(
        auth: auth,
        sesiones: AlmacenSesionMemoria(),
        contexto: contexto,
      );
      final almacen = AlmacenDocumentosMemoria();
      final drive = ClienteDriveAppDataMemoria();
      final copiaDrive = ServicioCopiaDrive(
        almacen: almacen,
        copias: copiasPrueba(almacen, CanalCopiasFalso()),
        auth: auth,
        drive: drive,
        sesion: () => contexto.sesion,
      );

      await tester.pumpWidget(
        appPrueba(cuenta: cuenta, copiaDrive: copiaDrive),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('boton_ajustes')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('continuar_con_google')));
      await tester.pumpAndSettle();
      expect(find.text('Continuar con Google'), findsOneWidget);
      expect(find.byKey(const Key('continuar_sin_cuenta')),
          findsNothing); // UX-14: en local no se ofrece

      await tester.tap(find.byKey(const Key('continuar_con_google')));
      await tester.pumpAndSettle();
      expect(find.textContaining('No se pide permiso de'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirmar_google_ajustes')));
      await tester.pumpAndSettle();
      expect(cuenta.sesion.esGoogle, isTrue);
      expect(auth.pedidosAlcance, 0); // SEG-16: Drive no se pide al entrar
      expect(find.byKey(const Key('estado_sesion')), findsOneWidget);
      expect(find.textContaining('a@ejemplo.test'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('boton_copia_drive')));
      await tester.pumpAndSettle();
      expect(find.text('Hacer copia ahora'), findsOneWidget);
      expect(find.text('Restaurar desde Google Drive'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('continuar_sin_cuenta')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('continuar_sin_cuenta')));
      await tester.pumpAndSettle();
      expect(find.textContaining('no borra la copia de Drive'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirmar_cerrar_sesion')));
      await tester.pumpAndSettle();
      expect(cuenta.sesion.esLocal, isTrue);
    },
  );

  testWidgets('sin Firebase el botón informa y no bloquea el modo local', (
    tester,
  ) async {
    await tamanoPrueba(tester, const Size(390, 2200));
    final cuenta = ServicioCuenta(
      auth: AutenticacionGoogleFalsa(configurada: false),
      sesiones: AlmacenSesionMemoria(),
      contexto: ContextoAlmacen(),
    );
    await tester.pumpWidget(appPrueba(cuenta: cuenta));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_ajustes')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('continuar_con_google')));
    await tester.tap(find.byKey(const Key('continuar_con_google')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no está configurado'), findsOneWidget);
    expect(cuenta.sesion.esLocal, isTrue);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/identidad/servicio_acceso_local.dart';
import 'package:nutriapp/data/identidad/almacen_credencial_local.dart';
import 'package:nutriapp/data/identidad/credencial_local.dart';
import 'package:nutriapp/presentation/pantallas/acceso_local.dart';

void main() {
  ServicioAccesoLocal servicio() => ServicioAccesoLocal(
        almacen: AlmacenCredencialLocalMemoria(),
        credencial: const CredencialLocal(
          memoriaKiB: 32,
          pasadas: 1,
          enAislado: false,
        ),
      );

  testWidgets('sin credencial pide crear usuario y contraseña en español', (
    tester,
  ) async {
    final acceso = servicio();
    var entro = false;
    await tester.pumpWidget(
      MaterialApp(
        home: PuertaAcceso(
          acceso: acceso,
          app: const Scaffold(body: Text('ARMAZON')),
          omitir: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ARMAZON'), findsNothing);
    expect(find.byKey(const Key('titulo_acceso_local')), findsOneWidget);
    expect(find.text('Crea tu usuario y contraseña'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('campo_usuario_local')),
      'alvaro',
    );
    await tester.enterText(
      find.byKey(const Key('campo_contrasena_local')),
      'clave-segura',
    );
    await tester.enterText(
      find.byKey(const Key('campo_confirmacion_local')),
      'clave-segura',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_acceso_local')));
    await tester.pumpAndSettle();
    expect(find.text('ARMAZON'), findsOneWidget);
    expect(acceso.desbloqueado, isTrue);
    entro = acceso.desbloqueado;
    expect(entro, isTrue);
  });

  testWidgets('con credencial exige la contraseña correcta', (tester) async {
    final acceso = servicio();
    await acceso.crear('alvaro', 'clave-segura');
    acceso.bloquear();
    await tester.pumpWidget(
      MaterialApp(
        home: PuertaAcceso(
          acceso: acceso,
          app: const Scaffold(body: Text('ARMAZON')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Entra en NUTRIAPP'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('campo_usuario_local')),
      'alvaro',
    );
    await tester.enterText(
      find.byKey(const Key('campo_contrasena_local')),
      'incorrecta',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_acceso_local')));
    await tester.pumpAndSettle();
    expect(find.text('Usuario o contraseña incorrectos.'), findsOneWidget);
    expect(find.text('ARMAZON'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('campo_contrasena_local')),
      'clave-segura',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_acceso_local')));
    await tester.pumpAndSettle();
    expect(find.text('ARMAZON'), findsOneWidget);
  });

  testWidgets('omitir en E2E abre el armazón sin pedir acceso', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PuertaAcceso(
          acceso: servicio(),
          omitir: true,
          app: const Scaffold(body: Text('ARMAZON')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ARMAZON'), findsOneWidget);
  });
}

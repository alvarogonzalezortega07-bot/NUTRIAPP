import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';
import 'package:nutriapp/application/sistema/servicio_sistema.dart';

import 'apoyo.dart';

class _SistemaFalso implements ServicioSistema {
  bool instalar = false;
  bool bateria = false;
  final pedidos = <String>[];
  @override
  Future<EstadoSistema> estado() async => EstadoSistema(
        permisoInstalar: instalar,
        bateriaLibre: bateria,
        esXiaomi: true,
      );
  @override
  Future<void> pedirInstalar() async {
    pedidos.add('instalar');
    instalar = true;
  }

  @override
  Future<void> pedirBateria() async {
    pedidos.add('bateria');
    bateria = true;
  }

  @override
  Future<void> abrirInicioAutomatico() async => pedidos.add('inicio');
}

void main() {
  testWidgets('PREPARACIÓN: solo solicita permiso de instalación al faltar', (
    tester,
  ) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    final sistema = _SistemaFalso();
    final ajustes = ServicioAjustes(RepositorioAjustesMemoria());
    await tester.pumpWidget(appPrueba(sistema: sistema, ajustes: ajustes));
    await tester.pumpAndSettle();
    expect(find.text('ACTUALIZACIONES AUTOMÁTICAS'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('prep_instalar')),
        matching: find.text('ACTIVAR'),
      ),
    );
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(sistema.pedidos, ['instalar']);
    expect(find.byKey(const Key('prep_bateria')), findsNothing);
    expect(find.byKey(const Key('prep_inicio')), findsNothing);
    expect(find.text('PERMISO ACTIVADO ✅'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prep_listo')));
    await tester.pumpAndSettle();
    expect(find.text('ACTUALIZACIONES AUTOMÁTICAS'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PREPARACIÓN: no exige quitar límites de batería ni inicio automático',
    (tester) async {
      await tamanoPrueba(tester, const Size(390, 1600));
      final sistema = _SistemaFalso()..instalar = true;
      final ajustes = ServicioAjustes(RepositorioAjustesMemoria());
      await tester.pumpWidget(appPrueba(sistema: sistema, ajustes: ajustes));
      await tester.pumpAndSettle();
      expect(find.text('ACTUALIZACIONES AUTOMÁTICAS'), findsNothing);
      expect(sistema.pedidos, isEmpty);
    },
  );
}

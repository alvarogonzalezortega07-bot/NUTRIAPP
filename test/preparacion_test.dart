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
  Future<EstadoSistema> estado() async =>
      EstadoSistema(permisoInstalar: instalar, bateriaLibre: bateria, esXiaomi: true);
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
  testWidgets('PREPARACIÓN: se muestra al abrir si falta algo y deja todo listo', (tester) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    final sistema = _SistemaFalso();
    final ajustes = ServicioAjustes(RepositorioAjustesMemoria());
    await tester.pumpWidget(appPrueba(sistema: sistema, ajustes: ajustes));
    await tester.pumpAndSettle();
    expect(find.text('PREPARACIÓN AUTOMÁTICA'), findsOneWidget);
    for (final k in ['prep_instalar', 'prep_bateria', 'prep_inicio']) {
      await tester.tap(find.descendant(of: find.byKey(Key(k)), matching: find.text('ACTIVAR')));
      await tester.pump(const Duration(seconds: 3));
    }
    await tester.pumpAndSettle();
    expect(sistema.pedidos, ['instalar', 'bateria', 'inicio']);
    expect(ajustes.inicioAutomaticoHecho.value, isTrue);
    expect(find.text('TODO LISTO ✅'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prep_listo')));
    await tester.pumpAndSettle();
    expect(find.text('PREPARACIÓN AUTOMÁTICA'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PREPARACIÓN: no aparece si ya está todo activado', (tester) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    final sistema = _SistemaFalso()
      ..instalar = true
      ..bateria = true;
    final ajustes = ServicioAjustes(RepositorioAjustesMemoria());
    await ajustes.marcarInicioAutomatico();
    await tester.pumpWidget(appPrueba(sistema: sistema, ajustes: ajustes));
    await tester.pumpAndSettle();
    expect(find.text('PREPARACIÓN AUTOMÁTICA'), findsNothing);
  });
}

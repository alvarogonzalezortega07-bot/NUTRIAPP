/// UX-24 sin barra Guardar+PDF, UX-25 solo castellano/inglés,
/// UX-26 IA visible con actividad real y sin espacio reservado.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_superior.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/presentation/pantallas/perfil.dart';
import 'package:nutriapp/presentation/widgets/insignia_ia.dart';

import '../apoyo.dart';

void main() {
  test('UX-25 idiomas exactamente castellano (España) e inglés', () {
    expect(PreferenciasGenerales.idiomas, {
      'es': 'Castellano (España)',
      'en': 'English',
    });
    expect(
      PreferenciasGenerales.deJson({'idioma': 'fr'}).idioma,
      'es',
      reason: 'un idioma eliminado no se acepta al leer ajustes',
    );
    expect(PreferenciasGenerales.deJson({'idioma': 'en'}).idioma, 'en');
  });

  testWidgets('UX-26 insignia IA en toda carpeta interior, sin reserva',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final servicio = clinicoPrueba();
    for (final c in Carpeta.values.where((c) => c != Carpeta.inicio)) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BarraSuperior(
              carpeta: c,
              alInicio: () {},
              alAtras: () {},
              alAjustes: () {},
              insignia: InsigniaIa(servicio: servicio),
            ),
          ),
        ),
      );
      await tester.pump();
      // En reposo no hay texto de estado ni espacio reservado.
      expect(find.byKey(const Key('insignia_ia')), findsNothing,
          reason: c.name);
      expect(find.byType(InsigniaIa), findsOneWidget, reason: c.name);
    }
  });

  testWidgets('UX-24 error autoguardado visible sin scroll y reintenta',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _RepoFalla();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: PantallaPerfil(repositorio: repo))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('boton_guardar')), findsNothing);
    await tester.enterText(find.byKey(const Key('campo_edad')), '41');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byKey(const Key('estado_guardado')), findsOneWidget);
    repo.falla = false;
    await tester.tap(find.text('Reintentar').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('estado_guardado')), findsNothing);
    expect((await repo.cargar())!.edad, 41);
  });
}

class _RepoFalla extends RepositorioPerfilMemoria {
  bool falla = true;
  @override
  Future<void> guardar(PerfilNutricional p) async {
    if (falla) throw StateError('disco lleno');
    return super.guardar(p);
  }
}

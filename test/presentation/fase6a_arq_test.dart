/// Guardas de regresión Fase 6 bloque A (presentación):
/// ARQ-12/24/26/29/30/32/35.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/alimentos/buscador.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/presentation/pantallas/alimentos.dart';
import 'package:nutriapp/presentation/pantallas/compra.dart';
import 'package:nutriapp/presentation/widgets/vista_plan.dart';

import '../apoyo.dart';

PlanMensual _plan() => PlanMensual(
      anio: 2026,
      mes: 11,
      version: 1,
      creado: DateTime(2026, 11, 1),
      kcalObjetivo: 2000,
      pctProteina: 30,
      pctGrasa: 30,
      pctCarbohidratos: 40,
      comidas: [
        ComidaPlan(
          tipo: TipoComida.almuerzo,
          kcalObjetivo: 700,
          alternativas: [
            for (var k = 0; k < 4; k++)
              Alternativa(raciones: [
                Racion(
                  alimentoId: 'alimento_$k',
                  nombre: 'Opción alimento $k',
                  gramos: 100,
                  nutrientes: const Nutrientes(
                    kcal: 200,
                    proteinaG: 20,
                    grasaG: 5,
                    carbohidratosG: 20,
                  ),
                ),
              ]),
          ],
        ),
      ],
      avisos: const [],
      fuenteDatos: 'prueba',
      modo: 'inteligente',
    );

void main() {
  testWidgets('ARQ-24 VistaPlan preselecciona la opción de hoy',
      (tester) async {
    final fecha = DateTime(2026, 11, 26);
    final esperada = PlanMensual.opcionEnFecha(fecha, 4);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VistaPlan(plan: _plan(), fecha: fecha),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Opción alimento $esperada'), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(
      find.byKey(Key('alt_almuerzo_$esperada')),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('ARQ-30 texto inválido no sobrescribe el peso guardado',
      (tester) async {
    tester.view.physicalSize = const Size(1194, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = RepositorioPerfilMemoria(
      const PerfilNutricional(edad: 35, alturaCm: 180, pesoKg: 80),
    );
    await tester.pumpWidget(appPrueba(perfil: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_peso')), '8a');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Peso entre 20 y 400'), findsOneWidget);
    expect((await repo.cargar())!.pesoKg, 80);
    // La barra no dice «Guardado» con el campo en error.
    expect(find.textContaining('Revisa los campos'), findsOneWidget);
  });

  testWidgets('ARQ-12 perfil restaurado con 6 comidas no rompe la UI',
      (tester) async {
    tester.view.physicalSize = const Size(1194, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = RepositorioPerfilMemoria(
      PerfilNutricional.deJson({'numeroComidas': 6, 'sesionesSemana': 99}),
    );
    await tester.pumpWidget(appPrueba(perfil: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ARQ-29 un Error en compra muestra error con reintento',
      (tester) async {
    final perfiles = RepositorioPerfilMemoria();
    final dietas = servicioDietasPrueba(perfiles, RepositorioPlanesMemoria());
    final compra = _CompraQueFalla(dietas);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PantallaCompra(
            servicio: compra,
            reloj: () => DateTime(2026, 11, 26),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // StateError (un Error, no Exception) ya no deja la pantalla colgada.
    expect(find.textContaining('No se pudo calcular la lista'), findsWidgets);
  });

  testWidgets('ARQ-26 analizador avisa del alérgeno del perfil',
      (tester) async {
    final salmon = basePrueba.porId('salmon')!;
    final completa = BaseCompleta(
      fuente: 'prueba',
      nutrientes: const ['kcal'],
      alimentos: [
        AlimentoCompleto(
          fdcId: salmon.fdcId,
          descripcion: 'Salmon, raw',
          categoria: 'Pescado',
          nombreEs: 'Salmón',
          valores: const [200],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PantallaAlimentos(
          cargarBase: () async => BuscadorAlimentos(completa),
          cargarBase326: () async => basePrueba,
          alergenosPerfil: () async => {Alergeno.pescado},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('campo_buscar_alimento')),
      'salmon',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('excluido en tu perfil'), findsOneWidget);
  });

  testWidgets('ARQ-35 el estado de una carpeta se conserva al volver',
      (tester) async {
    tester.view.physicalSize = const Size(1194, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appPrueba());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_edad')), '35');
    await tester.pumpAndSettle();
    // Ir a otra carpeta y volver: lo tecleado sigue (antes se remontaba).
    await tester.tap(find.byKey(const Key('barra_informes')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '35'), findsOneWidget);
  });
}

class _CompraQueFalla extends ServicioCompra {
  _CompraQueFalla(ServicioDietas dietas)
      : super(dietas: dietas, marcas: RepositorioMarcasCompraMemoria());

  @override
  Future<ListaCompra?> lista(DateTime fecha, String clavePeriodoMes) =>
      Future.error(StateError('fallo interno'));
}

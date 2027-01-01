import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/app.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/informes/exportador_pdf.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/presentation/pantallas/inicio.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';

import 'apoyo.dart';

DateTime _noviembre2026() => noviembre2026();
final BaseAlimentos _base = basePrueba;
typedef _ExportadorFalso = ExportadorFalso;
ServicioDietas _servicioDietas(
  RepositorioPerfil perfiles,
  RepositorioPlanes planes,
) =>
    servicioDietasPrueba(perfiles, planes);
NutriApp _app({
  RepositorioPerfil? perfil,
  RepositorioPlanes? planes,
  ExportadorPdf? exportador,
  ServicioActualizacion? actualizacion,
}) =>
    appPrueba(
      perfil: perfil,
      planes: planes,
      exportador: exportador,
      actualizacion: actualizacion,
    );

class _InstaladorContador implements InstaladorApk {
  int comprobaciones = 0;
  @override
  bool get nativo => true;
  @override
  Future<void> comprobarNativo() async => comprobaciones++;
  @override
  Future<Map<String, Object?>?> estadoNativo() async => null;
  @override
  Future<void> instalarAhoraNativo() async {}
  @override
  Future<bool> permisoConcedido() async => true;
  @override
  Future<void> pedirPermiso() async {}
  @override
  Future<bool> silenciosa() async => true;
  @override
  Future<String> descargar(
    VersionDisponible v,
    void Function(int) progreso,
  ) async =>
      '/tmp/x.apk';
  @override
  Future<void> instalar(String ruta) async {}
  @override
  Future<String?> diagnostico() async => null;
}

class _FuenteNula implements FuenteActualizaciones {
  @override
  Future<VersionDisponible?> ultima() async => null;
}

const _perfilCompleto = perfilCompletoPrueba;
Future<void> _tamano(WidgetTester tester, Size logico) =>
    tamanoPrueba(tester, logico);

void main() {
  test('título de la dieta según el mes local', () {
    expect(tituloDietaDelMes(DateTime(2026, 11, 1)), 'DIETA - NOVIEMBRE 2026');
    expect(tituloDietaDelMes(DateTime(2027, 1, 31)), 'DIETA - ENERO 2027');
  });

  testWidgets('portada en tableta: tres zonas, mes vigente y barra ligera', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);
    expect(find.text('DIETA - NOVIEMBRE 2026'), findsOneWidget);
    // Las siete carpetas de la portada y sus accesos en la barra inferior.
    for (final c in [...Carpeta.barraIzquierda, ...Carpeta.barraDerecha]) {
      expect(
        find.byKey(Key('portada_${c.name}')),
        findsOneWidget,
        reason: c.name,
      );
      expect(
        find.byKey(Key('barra_${c.name}')),
        findsOneWidget,
        reason: c.name,
      );
    }
    // Sin botón «Más» en la barra inferior.
    expect(find.text('Más'), findsNothing);
    expect(find.byKey(const Key('barra_mas')), findsNothing);
    // Evolución y progreso sigue en la portada.
    expect(find.byKey(const Key('portada_evolucion')), findsOneWidget);
    expect(find.byKey(const Key('portada_compra')), findsOneWidget);
    expect(find.byKey(const Key('portada_escaner')), findsNothing);
    expect(find.byKey(const Key('boton_inicio')), findsOneWidget);
    expect(find.byKey(const Key('boton_atras')), findsNothing);
  });

  testWidgets('ACT-07: al entrar, la app comprueba la última versión', (
    tester,
  ) async {
    // Requisito de Álvaro (2027-01-01): según entra en la app debe
    // pedir actualizar sola hasta la última versión. La comprobación
    // arranca en initState sin ningún toque.
    final instalador = _InstaladorContador();
    await _tamano(tester, const Size(390, 844));
    await tester.pumpWidget(
      _app(
        actualizacion: ServicioActualizacion(
          buildInstalado: 366,
          fuente: _FuenteNula(),
          instalador: instalador,
        ),
      ),
    );
    await tester.pump();
    expect(instalador.comprobaciones, greaterThanOrEqualTo(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('portada en móvil sin desbordamientos', (tester) async {
    await _tamano(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('NUTRIAPP IA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('menú Más, botón Atrás y botón Inicio', (tester) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('portada_compra')));
    await tester.pumpAndSettle();
    expect(find.text(Carpeta.compra.tituloPortada), findsWidgets);
    expect(find.byKey(const Key('boton_atras')), findsOneWidget);

    await tester.tap(find.byKey(const Key('boton_atras')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);

    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_informes')));
    await tester.pumpAndSettle();
    expect(find.text(Carpeta.informes.tituloPortada), findsWidgets);
    await tester.tap(find.byKey(const Key('boton_atras')));
    await tester.pumpAndSettle();
    expect(find.text(Carpeta.perfil.tituloPortada), findsWidgets);

    await tester.tap(find.byKey(const Key('boton_inicio')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);
    expect(find.byKey(const Key('boton_atras')), findsNothing);
  });

  testWidgets('el botón central abre DIETA ACTUAL', (tester) async {
    await _tamano(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    expect(find.text(Carpeta.dietaActual.tituloPortada), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('perfil: calcula IMC, TMB y GET con el motor autónomo', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aviso_faltan_datos')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('campo_edad')), '35');
    await tester.enterText(find.byKey(const Key('campo_altura')), '180');
    await tester.enterText(find.byKey(const Key('campo_peso')), '80');
    await tester.tap(find.byKey(const Key('campo_sexo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hombre').last);
    await tester.pumpAndSettle();

    expect(find.text('24,7 · Normopeso'), findsOneWidget);
    expect(find.text('1755 kcal'), findsOneWidget);
    expect(find.text('2720 kcal'), findsOneWidget);
  });

  testWidgets('perfil: muestra errores de validación sin calcular', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('campo_edad')), '15');
    await tester.enterText(find.byKey(const Key('campo_altura')), '180');
    await tester.enterText(find.byKey(const Key('campo_peso')), '80');
    await tester.tap(find.byKey(const Key('campo_sexo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mujer').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('resultado_tmb')), findsNothing);
    expect(find.textContaining('adultos de 18 a 100 años'), findsOneWidget);
  });

  testWidgets('perfil: guarda y recupera los datos al volver a abrir', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    final repo = RepositorioPerfilMemoria();
    await tester.pumpWidget(_app(perfil: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('campo_edad')), '35');
    await tester.enterText(find.byKey(const Key('campo_peso')), '80');
    await tester.pump();
    expect(find.text('Guardando cambios…'), findsNothing);
    await tester.tap(find.byKey(const Key('boton_guardar')));
    await tester.pumpAndSettle();
    expect(find.text('Guardado en este dispositivo'), findsNothing);

    final guardado = await repo.cargar();
    expect(guardado!.edad, 35);
    expect(guardado.pesoKg, 80);

    await tester.tap(find.byKey(const Key('boton_inicio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '35'), findsOneWidget);
  });

  testWidgets('perfil: añade y elimina instrucciones con confirmación', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('OBSERVACIONES'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OBSERVACIONES'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sin_instrucciones')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('campo_instruccion')),
      'No me gustan las alcachofas',
    );
    await tester.tap(find.byKey(const Key('boton_anadir_instruccion')));
    await tester.pumpAndSettle();
    expect(find.text('No me gustan las alcachofas'), findsOneWidget);
    expect(find.text('Gusto · Permanente'), findsOneWidget);

    await tester.tap(find.byTooltip('Eliminar instrucción'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sin_instrucciones')), findsOneWidget);
  });

  testWidgets('DIETA ACTUAL sin perfil: pendiente y botón inactivo', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('estado_pendiente')), findsOneWidget);
    expect(find.text('Perfil incompleto'), findsOneWidget);
    await tester.tap(find.byKey(const Key('boton_generar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_plan')), findsNothing);
  });

  testWidgets('GENERAR DIETA crea el plan, lo archiva y versiona', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 4200));
    final planes = RepositorioPlanesMemoria();
    await tester.pumpWidget(
      _app(perfil: RepositorioPerfilMemoria(_perfilCompleto), planes: planes),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    expect(find.text('Perfil con datos esenciales'), findsOneWidget);

    await tester.tap(find.byKey(const Key('boton_generar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_plan')), findsOneWidget);
    expect(find.text('DIETA - NOVIEMBRE 2026'), findsOneWidget);
    expect(find.text('Desayuno'), findsOneWidget);
    expect(find.text('Cena'), findsOneWidget);
    expect((await planes.listar()).single.id, '2026_11_v1');

    await tester.tap(find.byKey(const Key('alt_desayuno_2')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('boton_regenerar')));
    await tester.tap(find.byKey(const Key('boton_regenerar')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Generar'));
    await tester.pumpAndSettle();
    expect(find.text('Versión 2 · modo autónomo'), findsOneWidget);

    await tester.tap(find.byKey(const Key('barra_misDietas')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('archivo_2026_11_v1')), findsOneWidget);
    expect(find.byKey(const Key('archivo_2026_11_v2')), findsOneWidget);
  });

  testWidgets('MIS DIETAS vacío muestra estado vacío', (tester) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_misDietas')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('archivo_vacio')), findsOneWidget);
  });

  testWidgets('buscador: encuentra y analiza un alimento para 50 g', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_buscar_alimentos')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('campo_buscar_alimento')),
      'salmón',
    );
    await tester.pumpAndSettle();
    expect(find.text('Salmón (crudo)'), findsOneWidget);
    await tester.tap(find.text('Salmón (crudo)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ficha_nombre')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarjeta_valoracion')), findsOneWidget);
    expect(find.textContaining('Recomendable'), findsWidgets);
    expect(find.text('208 kcal'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('campo_gramos')), '50');
    await tester.pumpAndSettle();
    expect(find.text('104 kcal'), findsOneWidget);
  });

  testWidgets('buscador de la portada sin resultados', (tester) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_buscar_alimentos')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('campo_buscar_alimento')),
      'merluza',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sin_resultados')), findsOneWidget);
  });

  testWidgets('alergia marcada en el perfil se aplica al generar la dieta', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 2400));
    final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
    final planes = RepositorioPlanesMemoria();
    await tester.pumpWidget(_app(perfil: perfiles, planes: planes));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('PREFERENCIAS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PREFERENCIAS'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('alergia_pescado')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_guardar')));
    await tester.pumpAndSettle();
    expect((await perfiles.cargar())!.alergias, {Alergeno.pescado});

    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    expect(find.text('Se excluirán: Pescado'), findsOneWidget);
    await tester.tap(find.byKey(const Key('boton_generar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan_sin_alergenos')), findsOneWidget);
    expect(find.byKey(const Key('aviso_etiquetas')), findsOneWidget);

    final plan = (await planes.listar()).single;
    for (final c in plan.comidas) {
      for (final alt in c.alternativas) {
        for (final r in alt.raciones) {
          expect(
            _base.porId(r.alimentoId)!.alergenos,
            isNot(contains(Alergeno.pescado)),
            reason: r.alimentoId,
          );
        }
      }
    }
  });

  testWidgets('COMPRA sin plan muestra estado vacío', (tester) async {
    await _tamano(tester, const Size(1194, 1600));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('portada_compra')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compra_vacia')), findsOneWidget);
  });

  testWidgets('COMPRA desde el plan vigente: lista semanal y marcas', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 3000));
    final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
    final planes = RepositorioPlanesMemoria();
    final r = await _servicioDietas(perfiles, planes).generar(_noviembre2026());
    expect(r.esValido, isTrue);
    await tester.pumpWidget(_app(perfil: perfiles, planes: planes));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('portada_compra')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resumen_compra')), findsOneWidget);
    bool clave(Widget w, String p) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(p);
    final ficha = find
        .byWidgetPredicate((w) => w is InkWell && clave(w, 'compra_'))
        .first;
    expect(find.byWidgetPredicate((w) => clave(w, 'marcado_')), findsNothing);
    await tester.tap(ficha);
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => clave(w, 'marcado_')), findsOneWidget);
    await tester.ensureVisible(find.text('Mes completo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes completo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mes completo (días 1–30)'), findsOneWidget);
  });

  testWidgets('PDF: ver y descargar desde DIETA ACTUAL', (tester) async {
    await _tamano(tester, const Size(1194, 3000));
    final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
    final planes = RepositorioPlanesMemoria();
    await _servicioDietas(perfiles, planes).generar(_noviembre2026());
    final exportador = _ExportadorFalso();
    await tester.pumpWidget(
      _app(perfil: perfiles, planes: planes, exportador: exportador),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('boton_ver_pdf')));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(exportador.vistos.single.$1, 'NUTRIAPP_DIETA_NOVIEMBRE_2026_v1.pdf');
    expect(
      String.fromCharCodes(exportador.vistos.single.$2.sublist(0, 5)),
      '%PDF-',
    );

    await tester.tap(find.byKey(const Key('boton_compartir_pdf')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no va cifrado'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirmar_descargar_pdf')));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(exportador.compartidos.length, 1);
  });

  testWidgets(
    'móvil 360 px: DIETA ACTUAL con plan y botones PDF sin desbordes',
    (tester) async {
      await _tamano(tester, const Size(360, 780));
      final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
      final planes = RepositorioPlanesMemoria();
      await _servicioDietas(perfiles, planes).generar(_noviembre2026());
      await tester.pumpWidget(_app(perfil: perfiles, planes: planes));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('barra_dietaActual')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boton_ver_pdf')), findsOneWidget);
      expect(find.byKey(const Key('boton_compartir_pdf')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SUSTITUCIÓN: elige una equivalencia y archiva la versión 2', (
    tester,
  ) async {
    // RA-09: los avisos de validación ahora se guardan y se muestran
    // en el plan; la vista es más alta y el panel de micronutrientes
    // queda más abajo.
    await _tamano(tester, const Size(1194, 4200));
    final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
    final planes = RepositorioPlanesMemoria();
    await _servicioDietas(perfiles, planes).generar(_noviembre2026());
    await tester.pumpWidget(_app(perfil: perfiles, planes: planes));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_dietaActual')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('panel_micronutrientes')), findsOneWidget);
    expect(find.byKey(const Key('cobertura_vitamina_c_mg')), findsOneWidget);
    final v1 = (await planes.listar()).single;
    final original = v1.comidas
        .firstWhere((c) => c.tipo == TipoComida.almuerzo)
        .alternativas[0]
        .raciones[0];
    // ARQ-24 preselecciona la opción según la fecha absoluta: se fija
    // la Opción 1 para que la prueba no dependa del día de ejecución.
    await tester.tap(find.byKey(const Key('alt_almuerzo_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sustituir_almuerzo_0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hoja_sustitucion')), findsOneWidget);
    expect(find.text('Sustituir ${original.nombre}'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sustituto_0')));
    await tester.pumpAndSettle();
    // UX-21: la sustitución se confirma antes de crear la versión 2.
    expect(find.byKey(const Key('confirmar_sustitucion')), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirmar_sustitucion')));
    await tester.pumpAndSettle();
    final lista = await planes.listar();
    expect(lista.length, 2);
    final v2 = lista.firstWhere((p) => p.version == 2);
    final nueva = v2.comidas
        .firstWhere((c) => c.tipo == TipoComida.almuerzo)
        .alternativas[0]
        .raciones[0];
    expect(nueva.alimentoId, isNot(original.alimentoId));
    expect(v2.cambios.single, contains('sustituido por'));
    expect(find.byKey(const Key('plan_cambios')), findsOneWidget);
    expect(find.text('Versión 2 · modo autónomo'), findsOneWidget);
    // La versión 1 sigue intacta en el archivo.
    expect(
      lista
          .firstWhere((p) => p.version == 1)
          .comidas
          .firstWhere((c) => c.tipo == TipoComida.almuerzo)
          .alternativas[0]
          .raciones[0]
          .alimentoId,
      original.alimentoId,
    );
  });

  testWidgets('PERFIL: botón inferior DESCARGAR INFORME NUTRICIONAL COMPLETO', (
    tester,
  ) async {
    await _tamano(tester, const Size(390, 844));
    final exportador = ExportadorFalso();
    await tester.pumpWidget(
      appPrueba(
        perfil: RepositorioPerfilMemoria(_perfilCompleto),
        exportador: exportador,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    final boton = find.byKey(const Key('boton_informe_completo'));
    expect(boton, findsOneWidget);
    // Está en la barra inferior de la carpeta, junto al botón Guardar.
    expect(
      (tester.getCenter(boton).dy -
              tester.getCenter(find.byKey(const Key('boton_guardar'))).dy)
          .abs(),
      lessThan(30),
    );
    await tester.runAsync(() async {
      await tester.tap(boton);
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(
      exportador.compartidos.single.$1,
      'NUTRIAPP_INFORME_COMPLETO_2026-11-26.pdf',
    );
    // Ya no está en la portada.
    await tester.tap(find.byKey(const Key('boton_inicio')));
    await tester.pumpAndSettle();
    expect(find.text('DESCARGAR INFORME NUTRICIONAL COMPLETO'), findsNothing);
  });

  testWidgets('perfil: lo escrito se guarda SOLO, sin pulsar Guardar', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    final repo = RepositorioPerfilMemoria();
    await tester.pumpWidget(_app(perfil: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_edad')), '41');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect((await repo.cargar())!.edad, 41);
    expect(find.text('Guardado en este dispositivo'), findsNothing);
  });

  testWidgets(
    'perfil: al cambiar de carpeta enseguida, lo escrito NO se pierde',
    (tester) async {
      await _tamano(tester, const Size(1194, 1600));
      final repo = RepositorioPerfilMemoria();
      await tester.pumpWidget(_app(perfil: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('barra_perfil')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('campo_edad')), '52');
      await tester.enterText(find.byKey(const Key('campo_altura')), '176');
      // Sin esperar al guardado automático: se sale a otra carpeta.
      await tester.tap(find.byKey(const Key('barra_dietaActual')));
      await tester.pumpAndSettle();
      final p = (await repo.cargar())!;
      expect(p.edad, 52);
      expect(p.alturaCm, 176);
      // Al volver, el dato sigue ahí.
      await tester.tap(find.byKey(const Key('barra_perfil')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '52'), findsOneWidget);
    },
  );

  testWidgets('perfil: al ir a otra app (segundo plano) se guarda al momento', (
    tester,
  ) async {
    await _tamano(tester, const Size(1194, 1600));
    final repo = RepositorioPerfilMemoria();
    await tester.pumpWidget(_app(perfil: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_edad')), '33');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect((await repo.cargar())!.edad, 33);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'perfil: si la lectura falla NO se sobrescriben los datos guardados',
    (tester) async {
      await _tamano(tester, const Size(1194, 1600));
      final repo = _PerfilQueFalla(
        const PerfilNutricional(edad: 60, pesoKg: 90),
      );
      await tester.pumpWidget(_app(perfil: repo));
      await tester.pumpAndSettle();
      repo.fallar = true;
      await tester.tap(find.byKey(const Key('barra_perfil')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reintentar_perfil')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('campo_edad')), '20');
      await tester.pump(const Duration(seconds: 1));
      repo.fallar = false;
      await tester.tap(find.byKey(const Key('barra_dietaActual')));
      await tester.pumpAndSettle();
      expect(
        repo.guardados,
        0,
        reason: 'con la carga fallida no se guarda nada',
      );
      // Al volver, con la lectura ya bien, aparecen los datos reales.
      await tester.tap(find.byKey(const Key('barra_perfil')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '60'), findsOneWidget);
    },
  );

  testWidgets('PERFIL: deslizar cambia de pestaña', (tester) async {
    await _tamano(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('campo_edad')), findsOneWidget);
    // Se desliza desde el margen lateral (fuera de los campos de texto).
    final y = tester.getCenter(find.byKey(const Key('deslizar_perfil'))).dy;
    await tester.flingFrom(Offset(384, y), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('campo_edad')), findsNothing);
    await tester.flingFrom(Offset(6, y), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('campo_edad')), findsOneWidget);
  });

  testWidgets('AJUSTES: crear copia cifrada y restaurarla', (tester) async {
    await _tamano(tester, const Size(390, 1400));
    final almacen = AlmacenDocumentosMemoria();
    await almacen.guardar('perfil', perfilCompletoPrueba.aJson());
    final canal = CanalCopiasFalso();
    final copias = copiasPrueba(almacen, canal);
    await tester.pumpWidget(appPrueba(copias: copias));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aviso_copia')), findsNothing);
    await tester.tap(find.byKey(const Key('boton_ajustes')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('seccion_copias')), findsOneWidget);
    expect(find.text('Aún no has hecho ninguna copia.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('boton_crear_copia')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_crear_copia')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contrasena_copia')), 'corta');
    await tester.enterText(
      find.byKey(const Key('contrasena_copia_2')),
      'corta',
    );
    await tester.tap(find.byKey(const Key('confirmar_contrasena')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('error_contrasena')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('contrasena_copia')),
      'contraseña-segura',
    );
    await tester.enterText(
      find.byKey(const Key('contrasena_copia_2')),
      'contraseña-segura',
    );
    await tester.tap(find.byKey(const Key('confirmar_contrasena')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 3)),
    );
    await tester.pumpAndSettle();
    expect(
      canal.exportados.single.$1,
      'NUTRIAPP_COPIA_2026-11-26_0000.nutriapp',
    );
    await tester.ensureVisible(find.byKey(const Key('seccion_copias')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Última copia: 26/11/2026'), findsOneWidget);

    // Se pierde el perfil y se restaura desde la copia.
    almacen.documentos.remove('perfil');
    canal.paraImportar = canal.exportados.single.$2;
    await tester.ensureVisible(find.byKey(const Key('boton_restaurar_copia')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_restaurar_copia')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('contrasena_copia')),
      'contraseña-segura',
    );
    await tester.tap(find.byKey(const Key('confirmar_contrasena')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 3)),
    );
    await tester.pumpAndSettle();
    expect(find.text('¿Restaurar esta copia?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirmar_restaurar')));
    await tester.pumpAndSettle();
    expect(almacen.documentos['perfil'], perfilCompletoPrueba.aJson());
  });

  testWidgets('ARRANQUE: datos restaurados piden la contraseña de copias', (
    tester,
  ) async {
    await _tamano(tester, const Size(390, 844));
    final gestor = GestorClaveMemoria(
      estadoInicial: EstadoClave.requiereContrasena,
      contrasena: 'contraseña-segura',
    );
    await tester.pumpWidget(appPrueba(gestorClave: gestor));
    await tester.pumpAndSettle();
    expect(find.text('Recupera tus datos'), findsOneWidget);
    expect(find.byKey(const Key('titulo_mes_portada')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('contrasena_recuperar')),
      'mala',
    );
    await tester.tap(find.byKey(const Key('boton_recuperar')));
    await tester.pumpAndSettle();
    expect(find.text('Contraseña incorrecta.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('contrasena_recuperar')),
      'contraseña-segura',
    );
    await tester.tap(find.byKey(const Key('boton_recuperar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);
  });

  testWidgets(
    'AJUSTES: el modo local explica qué se recupera si se pierde el móvil',
    (tester) async {
      await _tamano(tester, const Size(390, 1400));
      final gestor = GestorClaveMemoria();
      final almacen = AlmacenDocumentosMemoria();
      final copias = ServicioCopias(
        almacen: almacen,
        cifrador: copiasPrueba(almacen, CanalCopiasFalso()).cifrador,
        canal: CanalCopiasFalso(),
        reloj: noviembre2026,
        gestor: gestor,
      );
      await tester.pumpWidget(appPrueba(copias: copias, gestorClave: gestor));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('aviso_copia')), findsNothing);
      await tester.tap(find.byKey(const Key('boton_ajustes')));
      await tester.pumpAndSettle();
      expect(find.text('Acceso local en este dispositivo'), findsOneWidget);
      expect(find.byKey(const Key('aviso_recuperacion_local')), findsOneWidget);
      expect(find.textContaining('copia cifrada .nutriapp'), findsWidgets);
      expect(find.text('☁️ Copia automática: ACTIVA'), findsNothing);
      expect(find.byKey(const Key('boton_activar_auto')), findsNothing);
      expect(find.byKey(const Key('version_instalada')), findsOneWidget);
    },
  );

  testWidgets('EVOLUCIÓN: añadir medición, gráfica e indicadores', (
    tester,
  ) async {
    await _tamano(tester, const Size(390, 1800));
    final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
    await tester.pumpWidget(_app(perfil: perfiles));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_perfil')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('perfil_evolucion')),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('deslizar_perfil')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('perfil_evolucion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('evolucion_vacia')), findsOneWidget);
    await tester.tap(find.byKey(const Key('boton_anadir_medicion')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_peso_medicion')), '800');
    await tester.tap(find.byKey(const Key('guardar_medicion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('error_medicion_0')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('campo_peso_medicion')),
      '78,5',
    );
    await tester.enterText(find.byKey(const Key('campo_cintura')), '90');
    await tester.enterText(find.byKey(const Key('campo_cadera')), '100');
    await tester.tap(find.byKey(const Key('guardar_medicion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('grafica_peso')), findsOneWidget);
    expect(find.byKey(const Key('indicadores_evolucion')), findsOneWidget);
    expect(find.text('0,50 · Riesgo aumentado'), findsOneWidget); // 90/180
    expect(find.text('0,90 · Riesgo alto'), findsOneWidget); // 90/100, hombre
    expect((await perfiles.cargar())!.pesoKg, 78.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HIDRATACIÓN: dentro de DIETA ACTUAL (ya no en la portada)', (
    tester,
  ) async {
    await _tamano(tester, const Size(390, 1600));
    await tester.pumpWidget(
      _app(perfil: RepositorioPerfilMemoria(_perfilCompleto)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarjeta_hidratacion')), findsNothing);
    await tester.tap(find.byKey(const Key('portada_dietaActual')));
    await tester.pumpAndSettle();
    expect(find.text('0 / 2000 ml'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mas_250')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mas_500')));
    await tester.pumpAndSettle();
    expect(find.text('750 / 2000 ml'), findsOneWidget);
    await tester.tap(find.byKey(const Key('menos_250')));
    await tester.pumpAndSettle();
    expect(find.text('500 / 2000 ml'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ajustes_hidratacion')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ejercicio_60')));
    await tester.tap(find.byKey(const Key('interruptor_calor')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guardar_hidratacion')));
    await tester.pumpAndSettle();
    expect(find.text('500 / 3000 ml'), findsOneWidget);
  });

  testWidgets('SUPLEMENTACIÓN: evaluación mensual con fichas desplegables', (
    tester,
  ) async {
    await _tamano(tester, const Size(390, 2400));
    final perfiles = RepositorioPerfilMemoria(_perfilCompleto);
    final planes = RepositorioPlanesMemoria();
    await tester.pumpWidget(_app(perfil: perfiles, planes: planes));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('portada_suplementacion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('suplementos_sin_plan')), findsOneWidget);
    await tester.tap(find.byKey(const Key('boton_atras')));
    await tester.pumpAndSettle();
    await _servicioDietas(perfiles, planes).generar(_noviembre2026());
    await tester.tap(find.byKey(const Key('portada_suplementacion')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('suplemento_creatina')), findsOneWidget);
    await tester.tap(find.text('Omega 3 (EPA + DHA)'));
    await tester.pumpAndSettle();
    expect(find.text('📏 DOSIS ESTUDIADA'), findsOneWidget);
    expect(find.textContaining('250 mg/día'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BARRA INFERIOR: botón Inicio central con la casa', (
    tester,
  ) async {
    await _tamano(tester, const Size(390, 1400));
    await tester.pumpWidget(
      _app(perfil: RepositorioPerfilMemoria(_perfilCompleto)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('barra_inicio')), findsOneWidget);
    expect(find.byKey(const Key('barra_dietaActual')), findsOneWidget);
    // Orden del diseño: Perfil, Informes, Suplementación, INICIO, Dieta,
    // Mis dietas y Evolución; todos con al menos 48 dp de ancho.
    final claves = [
      'barra_perfil',
      'barra_informes',
      'barra_suplementacion',
      'barra_inicio',
      'barra_dietaActual',
      'barra_misDietas',
      'barra_evolucion',
    ];
    final xs = [
      for (final k in claves) tester.getCenter(find.byKey(Key(k))).dx,
    ];
    expect(xs, orderedEquals([...xs]..sort()));
    for (final k in claves) {
      expect(
        tester.getSize(find.byKey(Key(k))).width,
        greaterThanOrEqualTo(48),
        reason: k,
      );
    }
    await tester.tap(find.byKey(const Key('barra_misDietas')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('barra_inicio')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('titulo_mes_portada')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _PerfilQueFalla extends RepositorioPerfilMemoria {
  _PerfilQueFalla(PerfilNutricional super.p);
  bool fallar = false;
  int guardados = 0;
  @override
  Future<PerfilNutricional?> cargar() async {
    if (fallar) throw StateError('Keystore no disponible');
    return super.cargar();
  }

  @override
  Future<void> guardar(PerfilNutricional perfil) async {
    guardados++;
    await super.guardar(perfil);
  }
}

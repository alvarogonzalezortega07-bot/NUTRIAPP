/// Guardas de regresión Fase 5: UX-01…05, UX-10, UX-11, UX-19, IA-47.
library;

import 'package:flutter_test/flutter_test.dart';
import 'dart:ui' show SemanticsFlag;

import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/errores_ia.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/tema/tema.dart';
import 'package:nutriapp/presentation/widgets/errores_usuario.dart';
import 'package:nutriapp/presentation/widgets/estado_async.dart';

void main() {
  testWidgets('UX-01 Material localizado a español', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es', 'ES'),
        supportedLocales: const [Locale('es', 'ES')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(Localizations.localeOf(ctx), const Locale('es', 'ES'));
    expect(MaterialLocalizations.of(ctx).cancelButtonLabel, 'Cancelar');
    expect(MaterialLocalizations.of(ctx).okButtonLabel, 'ACEPTAR');
  });

  test('UX-03 degradado accesible AA en ambos extremos', () {
    for (final c in Carpeta.values) {
      for (final color in c.degradadoAccesible.colors) {
        expect(
          contrasteWcag(Colors.white, color),
          greaterThanOrEqualTo(4.5),
          reason: c.name,
        );
      }
    }
    final oscuro = temaOscuro();
    expect(
      contrasteWcag(
        oscuro.colorScheme.onSurface,
        oscuro.colorScheme.surface,
      ),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('UX-05/IA-47 errores humanos sin jerga ni inglés', () {
    final casos = [
      Exception('PlatformException(denied, Permission denied)'),
      StateError('Bad state: Failed to load model'),
      Exception('SocketException: Connection failed'),
      Exception('Argon2id Keystore llave_auto.json appDataFolder'),
      Exception('SHA-256 AES JobScheduler'),
    ];
    for (final e in casos) {
      final m = mensajeErrorUsuario(e, 'No se pudo completar la copia');
      expect(contieneJergaTecnica(m), isFalse, reason: m);
      expect(m, contains('No se pudo completar la copia'));
      final ia = mensajeIaParaUsuario(e);
      expect(contieneJergaNativaIa(ia), isFalse, reason: ia);
      expect(ia.toLowerCase(), isNot(contains('failed')));
      expect(ia.toLowerCase(), isNot(contains('exception')));
    }
    // Mensaje propio en español se conserva.
    expect(
      mensajeIaParaUsuario(StateError('La IA local aún se está preparando.')),
      'La IA local aún se está preparando.',
    );
  });

  testWidgets('UX-04/UX-19 carga anunciada y error con reintento ≥48dp',
      (tester) async {
    var reintentos = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EstadoError(
            accion: 'No se pudo cargar la lista',
            error: Exception('SocketException: failed'),
            alReintentar: () => reintentos++,
          ),
        ),
      ),
    );
    expect(find.textContaining('SocketException'), findsNothing);
    final boton = find.widgetWithText(FilledButton, 'Reintentar');
    expect(boton, findsOneWidget);
    expect(tester.getSize(boton).height, greaterThanOrEqualTo(48));
    await tester.tap(boton);
    expect(reintentos, 1);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EstadoCarga(mensaje: 'Cargando tu dieta…')),
      ),
    );
    expect(find.text('Cargando tu dieta…'), findsOneWidget);
    final nodo = tester.getSemantics(find.byType(EstadoCarga));
    expect(nodo.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
  });

  testWidgets('UX-02 escala de texto grande sin desborde en estado vacío',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: const Scaffold(
          body: EstadoVacio(
            mensaje: 'Aún no hay dietas archivadas en este dispositivo.',
            etiquetaAccion: 'Generar mi primera dieta',
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/presentation/widgets/oferta_actualizacion.dart';

class _Fuente implements FuenteActualizaciones {
  _Fuente(this.v);
  VersionDisponible? v;
  @override
  Future<VersionDisponible?> ultima() async => v;
}

class _Instalador implements InstaladorApk {
  _Instalador({this.nativo = false});
  @override
  final bool nativo;
  int comprobacionesNativas = 0;
  @override
  Future<void> comprobarNativo() async => comprobacionesNativas++;
  bool permiso = true;
  bool propia = true;
  int descargas = 0;
  final instaladas = <String>[];
  bool pidioPermiso = false;

  @override
  Future<bool> permisoConcedido() async => permiso;
  @override
  Future<void> pedirPermiso() async => pidioPermiso = true;
  @override
  Future<bool> silenciosa() async => propia;
  @override
  Future<String> descargar(
    VersionDisponible v,
    void Function(int) progreso,
  ) async {
    descargas++;
    progreso(50);
    progreso(100);
    return '/tmp/nutriapp-${v.build}.apk';
  }

  @override
  Future<void> instalar(String ruta) async => instaladas.add(ruta);
  @override
  Future<String?> diagnostico() async => null;
  Map<String, Object?>? estado;
  int instalacionesNativas = 0;
  @override
  Future<Map<String, Object?>?> estadoNativo() async => estado;
  @override
  Future<void> instalarAhoraNativo() async => instalacionesNativas++;
}

VersionDisponible _v(int b) => VersionDisponible(
      version: '0.1.$b',
      build: b,
      url: 'https://x/app.apk',
      tamano: 100,
      sha256: 'a' * 64,
    );

void main() {
  test('versión a partir de NUTRIAPP_VERSION', () {
    expect(buildDeVersion('0.1.62'), 62);
    expect(buildDeVersion('desarrollo'), 0);
  });

  test('manifiesto: host fijado, firma y huella completas (QA-10)', () {
    final ok = {
      'version': '0.1.70',
      'build': 70,
      'apk': 'https://github.com/x/y/releases/download/actual/app.apk',
      'tamano': 9,
      'sha256': 'b' * 64,
      'firma_sha256': 'c' * 64,
    };
    expect(VersionDisponible.deJson(ok)!.build, 70);
    expect(
      VersionDisponible.deJson({...ok, 'apk': 'http://github.com/a.apk'}),
      isNull,
    );
    expect(VersionDisponible.deJson({...ok, 'sha256': 'corta'}), isNull);
    expect(VersionDisponible.deJson({...ok}..remove('firma_sha256')), isNull);
  });

  test('misma versión o anterior: no descarga nada', () async {
    final i = _Instalador();
    final s = ServicioActualizacion(
      buildInstalado: 61,
      fuente: _Fuente(_v(61)),
      instalador: i,
    );
    await s.comprobar();
    expect(s.fase, FaseActualizacion.alDia);
    expect(i.descargas, 0);
  });

  test(
    'versión nueva: descarga y se instala sola al salir de la app',
    () async {
      final i = _Instalador();
      final s = ServicioActualizacion(
        buildInstalado: 61,
        fuente: _Fuente(_v(62)),
        instalador: i,
      );
      await s.comprobar();
      expect(s.fase, FaseActualizacion.lista);
      expect(i.instaladas, isEmpty); // nunca interrumpe mientras se usa
      await s.alPasarASegundoPlano();
      expect(i.instaladas, ['/tmp/nutriapp-62.apk']);
    },
  );

  test(
      'primera vez (instalada desde el navegador): sin avisos propios, Android confirma',
      () async {
    final i = _Instalador()
      ..permiso = false
      ..propia = false;
    final s = ServicioActualizacion(
      buildInstalado: 61,
      fuente: _Fuente(_v(62)),
      instalador: i,
    );
    await s.comprobar();
    expect(s.fase, FaseActualizacion.requiereToque);
    // Se lanza la instalación directamente: el diálogo es el del sistema.
    expect(i.instaladas, ['/tmp/nutriapp-62.apk']);
    // No se repite al salir de la app ni al volver a comprobar.
    await s.alPasarASegundoPlano();
    await s.comprobar();
    expect(i.instaladas.length, 1);
  });

  test('desarrollo y web: desactivada', () async {
    final i = _Instalador();
    final s = ServicioActualizacion(
      buildInstalado: 0,
      fuente: _Fuente(_v(99)),
      instalador: i,
    );
    await s.comprobar();
    expect(s.fase, FaseActualizacion.desactivada);
    expect(i.descargas, 0);
  });

  test(
    'si la descarga acaba con la app cerrada, se instala en el acto',
    () async {
      final i = _Instalador();
      final s = ServicioActualizacion(
        buildInstalado: 64,
        fuente: _Fuente(_v(65)),
        instalador: i,
      );
      await s
          .alPasarASegundoPlano(); // el usuario sale antes de que haya versión
      await s.comprobar();
      expect(i.instaladas, ['/tmp/nutriapp-65.apk']);
    },
  );

  test(
      'Android: la actualización la gestiona el sistema (también con la app cerrada)',
      () async {
    final i = _Instalador(nativo: true);
    final f = _Fuente(_v(80));
    final s = ServicioActualizacion(
      buildInstalado: 70,
      fuente: f,
      instalador: i,
    );
    await s.comprobar();
    await s.comprobar();
    await s.alPasarASegundoPlano();
    expect(i.comprobacionesNativas, 2); // cada apertura o regreso
    expect(i.descargas, 0); // Flutter no descarga: lo hace Android
    expect(i.instaladas, isEmpty);
  });

  test(
    'ACT-01 nativo: versión nueva visible y botón instala por vía nativa',
    () async {
      final i = _Instalador(nativo: true)
        ..estado = {
          'publicada': 364,
          'permiso': true,
          'necesitaConfirmar': true,
          'confirmacionPendiente': true,
        };
      final s = ServicioActualizacion(
        buildInstalado: 363,
        fuente: _Fuente(null),
        instalador: i,
      );
      await s.comprobar();
      // Antes: fase alDia y sin disponible; el botón nunca aparecía.
      expect(s.fase, FaseActualizacion.requiereToque);
      expect(s.disponible?.build, 364);
      await s.actualizarAhora();
      expect(i.instalacionesNativas, 1);
    },
  );

  test('ACT-06 nativo: publicada sin descargar no es lista', () async {
    final i = _Instalador(nativo: true)
      ..estado = {'publicada': 365, 'permiso': true, 'descargada': false};
    final s = ServicioActualizacion(
      buildInstalado: 364,
      fuente: _Fuente(null),
      instalador: i,
    );
    await s.comprobar();
    expect(s.fase, FaseActualizacion.descargando);
  });

  testWidgets(
    'ACT-07 al entrar ofrece la última versión y Actualizar instala',
    (tester) async {
      final i = _Instalador(nativo: true)
        ..estado = {'publicada': 367, 'permiso': true, 'descargada': true};
      final s = ServicioActualizacion(
        buildInstalado: 366,
        fuente: _Fuente(null),
        instalador: i,
      );
      await s.comprobar(); // comprobación de arranque
      expect(s.fase, FaseActualizacion.lista);
      await tester.pumpWidget(
        MaterialApp(
          home: OfertaActualizacionAlEntrar(
            servicio: s,
            child: const Scaffold(body: Text('Inicio')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Se le pide al entrar, sin pasar por Ajustes.
      expect(find.byKey(const Key('oferta_actualizacion')), findsOneWidget);
      expect(find.textContaining('0.1.367'), findsOneWidget);
      await tester.tap(find.byKey(const Key('actualizacion_actualizar_ahora')));
      await tester.pumpAndSettle();
      expect(i.instalacionesNativas, 1);
      expect(find.byKey(const Key('oferta_actualizacion')), findsNothing);
    },
  );

  testWidgets('ACT-07 Ahora no no persigue en la misma sesión', (tester) async {
    final i = _Instalador(nativo: true)
      ..estado = {'publicada': 367, 'permiso': true, 'descargada': true};
    final s = ServicioActualizacion(
      buildInstalado: 366,
      fuente: _Fuente(null),
      instalador: i,
    );
    await s.comprobar();
    await tester.pumpWidget(
      MaterialApp(
        home: OfertaActualizacionAlEntrar(
          servicio: s,
          child: const Scaffold(body: Text('Inicio')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('actualizacion_ahora_no')));
    await tester.pumpAndSettle();
    await s.comprobar();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('oferta_actualizacion')), findsNothing);
    expect(i.instalacionesNativas, 0);
  });

  testWidgets('ACT-07 al día no ofrece nada al entrar', (tester) async {
    final i = _Instalador(nativo: true)
      ..estado = {'publicada': 366, 'permiso': true, 'descargada': false};
    final s = ServicioActualizacion(
      buildInstalado: 366,
      fuente: _Fuente(null),
      instalador: i,
    );
    await s.comprobar();
    await tester.pumpWidget(
      MaterialApp(
        home: OfertaActualizacionAlEntrar(
          servicio: s,
          child: const Scaffold(body: Text('Inicio')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('oferta_actualizacion')), findsNothing);
  });

  test('ACT-01 nativo: al día limpia disponible', () async {
    final i = _Instalador(nativo: true)
      ..estado = {'publicada': 364, 'permiso': true};
    final s = ServicioActualizacion(
      buildInstalado: 364,
      fuente: _Fuente(null),
      instalador: i,
    );
    await s.comprobar();
    expect(s.fase, FaseActualizacion.alDia);
    expect(s.disponible, isNull);
  });
}

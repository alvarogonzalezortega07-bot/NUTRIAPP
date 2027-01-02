/// Guardas de regresión Fase 6C: SEG-09,13,14,17,18,19,20 y
/// UX-06,07,08,12,13,14,15,16,17,18,20,21. Cada test nombra su ID.
library;

import 'dart:convert';
import 'dart:ui' show Tristate;
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/identidad/servicio_acceso_local.dart';
import 'package:nutriapp/data/identidad/almacen_credencial_local.dart';
import 'package:nutriapp/data/identidad/credencial_local.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';
import 'package:nutriapp/data/identidad/contexto_almacen.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/presentation/pantallas/acceso_local.dart';
import 'package:nutriapp/presentation/pantallas/ajustes_extra.dart';
import 'package:nutriapp/presentation/pantallas/evolucion.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/tema/tokens.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';
import 'package:nutriapp/presentation/widgets/estilo.dart';
import 'package:nutriapp/presentation/widgets/portada/holograma_ia.dart';

import '../apoyo.dart';

String leer(String ruta) => leerFuente(ruta);

void main() {
  group('SEG-09 Drive determinista y precondición', () {
    test('SEG-09 duplicados: gana el más reciente, luego versión, luego id',
        () {
      final a = ArchivoDrive(
          id: 'b',
          nombre: 'x',
          modificado: DateTime.utc(2026, 1, 1),
          version: '9');
      final b = ArchivoDrive(
          id: 'a',
          nombre: 'x',
          modificado: DateTime.utc(2026, 1, 2),
          version: '1');
      expect(elegirArchivoDrive([a, b])!.id, 'a');
      final c = ArchivoDrive(
          id: 'c',
          nombre: 'x',
          modificado: DateTime.utc(2026, 1, 2),
          version: '3');
      expect(elegirArchivoDrive([b, c])!.id, 'c');
      expect(elegirArchivoDrive(const []), isNull);
    });

    test('SEG-09 subir con versión caducada rechaza 412', () async {
      final drive = ClienteDriveAppDataMemoria();
      final f = await drive.subir(nombre: 'n', bytes: Uint8List.fromList([1]));
      await drive.subir(
          nombre: 'n',
          bytes: Uint8List.fromList([2]),
          idExistente: f.id,
          versionEsperada: f.version);
      expect(
        () => drive.subir(
            nombre: 'n',
            bytes: Uint8List.fromList([3]),
            idExistente: f.id,
            versionEsperada: f.version),
        throwsA(isA<ErrorDrive>().having((e) => e.codigo, 'codigo', 412)),
      );
    });
  });

  group('SEG-13 residuos', () {
    test('SEG-13 sesion.json sin correo ni nombre; legado se lee', () {
      const s = SesionCuenta.google(
          uid: 'u1', correo: 'a@ejemplo.test', nombre: 'Ana');
      final j = s.aJson();
      expect(j.keys, unorderedEquals(['metodo', 'uid']));
      final legado = SesionCuenta.deJson(
          {'metodo': 'google', 'uid': 'u1', 'correo': 'a@ejemplo.test'});
      expect(legado.esGoogle, isTrue);
    });

    test('SEG-13 diagnóstico sanea archivos, correos y rutas', () {
      final t = sanitizarDiagnostico(
          'fallo en analitica_2026.pdf de ana@ejemplo.test en /data/user/0/x');
      expect(t, isNot(contains('analitica')));
      expect(t, isNot(contains('@ejemplo')));
      expect(t, isNot(contains('/data')));
    });

    test('SEG-13 cancelar compartir no marca la copia como hecha', () async {
      final almacen = AlmacenDocumentosMemoria();
      await almacen.guardar('perfil', {'edad': 40});
      final canal = CanalCopiasFalso()..completada = false;
      final s = copiasPrueba(almacen, canal);
      final r = await s.crearYExportar('contraseña-larga-12');
      expect(r.esValido, isFalse);
      expect(await s.ultimaCopia(), isNull);
    });

    test('SEG-13 notificaciones sin kcal y visibilidad privada', () {
      expect(leer('lib/application/avisos/servicio_avisos.dart'),
          isNot(contains('kcalObjetivo} kcal')));
      expect(leer('android/app/src/main/kotlin/es/nutriapp/nutriapp/Avisos.kt'),
          contains('VISIBILITY_PRIVATE'));
    });
  });

  group('SEG-14/17/18/19/20', () {
    test('SEG-14 privacidad visual persiste y hay canal FLAG_SECURE', () {
      const v = PreferenciasVisuales(privacidadVisual: true);
      expect(PreferenciasVisuales.deJson(v.aJson()).privacidadVisual, isTrue);
      expect(
          leer(
              'android/app/src/main/kotlin/es/nutriapp/nutriapp/MainActivity.kt'),
          contains('FLAG_SECURE'));
      expect(leer('lib/presentation/pantallas/acceso_local.dart'),
          contains('ojo_contrasena_local'));
    });

    test('SEG-17 AAD v2: trasplantar documento no descifra; v1 se lee',
        () async {
      final dir = Directory.systemTemp.createTempSync('seg17');
      addTearDown(() => dir.deleteSync(recursive: true));
      final clave = AlmacenClaveMemoria();
      final a = AlmacenCifrado(clave: clave, directorio: () async => dir);
      await a.guardar('perfil', {'edad': 41});
      final f = File('${dir.path}/perfil.cifrado');
      final envoltorio = jsonDecode(await f.readAsString()) as Map;
      expect(envoltorio['v'], 2);
      await f.copy('${dir.path}/clinico.cifrado');
      final b = AlmacenCifrado(clave: clave, directorio: () async => dir);
      await expectLater(b.leer('clinico'), throwsA(anything));
      // v1 legado sin AAD con la misma clave.
      final k = await clave.leer();
      final caja = await AesGcm.with256bits().encrypt(
        utf8.encode(jsonEncode({'edad': 42})),
        secretKey: SecretKeyData(k!),
      );
      await File('${dir.path}/ajustes.cifrado').writeAsString(jsonEncode({
        'v': 1,
        'nonce': base64Encode(caja.nonce),
        'mac': base64Encode(caja.mac.bytes),
        'datos': base64Encode(caja.cipherText),
      }));
      expect((await b.leer('ajustes'))?['edad'], 42);
    });

    test('SEG-17 clave en memoria caduca a los 15 min', () async {
      final dir = Directory.systemTemp.createTempSync('seg17b');
      addTearDown(() => dir.deleteSync(recursive: true));
      var ahora = DateTime(2026, 12, 26, 10);
      final clave = AlmacenClaveMemoria();
      final a = AlmacenCifrado(
        clave: clave,
        directorio: () async => dir,
        reloj: () => ahora,
      );
      await a.guardar('perfil', {'edad': 41});
      a.requiereContrasenaParaClave = true;
      ahora = ahora.add(const Duration(minutes: 16));
      await expectLater(a.leer('perfil'), throwsA(isA<ClaveNoDisponible>()));
    });

    test('SEG-17 contraseñas nuevas de 12; opciones seguras explícitas', () {
      expect(ServicioCopias.minimoContrasena, 12);
      final t = leer('lib/data/plataforma/almacen_clave_seguro.dart');
      expect(t, contains('resetOnError: false'));
      expect(File('docs/SEGURIDAD.md').existsSync(), isTrue);
    });

    test('SEG-18 receptores validados y exportados mínimos', () {
      final manifiesto = leer('android/app/src/main/AndroidManifest.xml');
      final exportados =
          RegExp(r'android:exported="true"').allMatches(manifiesto).length;
      // MainActivity + alias Health + 2 receptores de arranque.
      expect(exportados, 4);
      for (final f in ['Avisos.kt', 'Actualizador.kt', 'MainActivity.kt']) {
        final t = leer('android/app/src/main/kotlin/es/nutriapp/nutriapp/$f');
        expect(t, contains('SEG-18'), reason: f);
      }
    });

    test('SEG-20 sin Log en release y propietario real', () {
      final kt = Directory('android/app/src/main/kotlin/es/nutriapp/nutriapp')
          .listSync()
          .whereType<File>()
          .map((f) => leer(f.path))
          .join('\n');
      final lineas = kt.split('\n');
      for (var i = 0; i < lineas.length; i++) {
        final linea = lineas[i];
        if (linea.contains('Log.') && !linea.trim().startsWith('//')) {
          final puerta = linea.contains('esDebug') ||
              (i > 0 && lineas[i - 1].contains('FLAG_DEBUGGABLE'));
          expect(puerta, isTrue, reason: 'Log sin puerta debug: $linea');
        }
      }
      final ctx = ContextoAlmacen(
          inicial: const SesionCuenta.google(uid: 'uid-secreto'));
      expect(ctx.propietarioRegistro, startsWith('google_'));
      expect(ctx.propietarioRegistro, isNot(contains('uid-secreto')));
      expect(ContextoAlmacen().propietarioRegistro, 'perfil_local');
    });
  });

  group('UX-06/07 navegación y portada', () {
    testWidgets('UX-06 compra y evolución marcan solo su estado activo',
        (tester) async {
      await tamanoPrueba(tester, const Size(800, 400));
      for (final activa in [Carpeta.compra, Carpeta.evolucion]) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            bottomNavigationBar:
                BarraInferior(activa: activa, alSeleccionar: (_) {}),
          ),
        ));
        final nodo =
            tester.getSemantics(find.byKey(Key('barra_${activa.name}')));
        expect(nodo.flagsCollection.isSelected, Tristate.isTrue,
            reason: activa.name);
        final perfil =
            tester.getSemantics(find.byKey(const Key('barra_perfil')));
        expect(perfil.flagsCollection.isSelected, isNot(Tristate.isTrue));
      }
      expect({...Carpeta.barraIzquierda, ...Carpeta.barraDerecha}.length, 7);
    });

    testWidgets('UX-07 rótulo visible buscar alimentos', (tester) async {
      var pulsado = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 200,
            child: HologramaIa(alPulsar: () => pulsado = true),
          ),
        ),
      ));
      expect(find.byKey(const Key('rotulo_buscar_alimentos')), findsOneWidget);
      expect(find.text('BUSCAR ALIMENTOS'), findsOneWidget);
      await tester.tap(find.byKey(const Key('boton_buscar_alimentos')));
      expect(pulsado, isTrue);
      expect(leer('lib/presentation/pantallas/inicio.dart'),
          contains('ACCESO RÁPIDO AL APARTADO'));
    });
  });

  group('UX-08/12/13/14/15/16', () {
    testWidgets('UX-08 acceso con requisitos, ojo y explicación',
        (tester) async {
      await tamanoPrueba(tester, const Size(420, 1400));
      final acceso = ServicioAccesoLocal(
        almacen: AlmacenCredencialLocalMemoria(),
        credencial: const CredencialLocal(enAislado: false),
      );
      await tester.pumpWidget(MaterialApp(
        home: PantallaAccesoLocal(acceso: acceso, crear: true, alEntrar: () {}),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('explicacion_acceso')), findsOneWidget);
      expect(find.byKey(const Key('requisitos_acceso')), findsOneWidget);
      expect(find.byKey(const Key('ojo_contrasena_local')), findsOneWidget);
      expect(find.textContaining('3,66 GB'), findsOneWidget);
    });

    test('UX-12 periodos con nombre y CTA en vacíos', () {
      final compra = leer('lib/presentation/pantallas/compra.dart');
      expect(compra, contains('Semana '));
      expect(compra, contains('cta_compra_dieta'));
      expect(compra, contains('conAdquiridos')); // optimista
      expect(leer('lib/presentation/pantallas/mis_dietas.dart'),
          contains('cta_misdietas_dieta'));
      expect(leer('lib/presentation/pantallas/suplementacion.dart'),
          contains('cta_suple_dieta'));
    });

    test('UX-13 color según objetivo y edición conserva id', () async {
      expect(colorVariacionPeso(-2, Objetivo.bajarPeso), Tokens.colorOk);
      expect(colorVariacionPeso(-2, Objetivo.subirPeso), Tokens.colorAviso);
      expect(colorVariacionPeso(2, Objetivo.ganarMusculo), Tokens.colorOk);
      final repo = RepositorioMedicionesMemoria();
      final s = ServicioEvolucion(
          mediciones: repo, perfiles: RepositorioPerfilMemoria());
      await s.anadir(
          Medicion(idPropio: 'm1', fecha: DateTime(2026, 12, 1), pesoKg: 80));
      await s.editar(
          Medicion(idPropio: 'm1', fecha: DateTime(2026, 12, 2), pesoKg: 79));
      final lista = await s.listar();
      expect(lista, hasLength(1));
      expect(lista.single.pesoKg, 79);
      expect(leer('lib/presentation/pantallas/evolucion.dart'),
          contains('grafica_peso_tactil'));
    });

    test('UX-14/25 menú en orden e idioma solo castellano/inglés', () {
      final t = leer('lib/presentation/pantallas/ajustes.dart');
      final menu = t.substring(t.indexOf('static const _menu'));
      final ordenMenu = [
        'GENERAL',
        'APARIENCIA',
        'CUENTA',
        'COPIA',
        'INTEGRACIONES',
        'NOTIFICACIONES',
        'IDIOMA',
        'ACCESIBILIDAD',
        'IA Y ANÁLISIS',
        'INFORMACIÓN'
      ].map(menu.indexOf).toList();
      expect(ordenMenu, orderedEquals([...ordenMenu]..sort()));
      expect(t, contains('PreferenciasGenerales.idiomas.entries'));
      expect(t, contains('1 · En este dispositivo'));
      expect(t, isNot(contains('appDataFolder')));
    });

    test('UX-15 notas del manifiesto y panel con buscar/instalar', () {
      final v = VersionDisponible.deJson({
        'build': 364,
        'apk':
            'https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app.apk',
        'tamano': 10,
        'sha256': 'a' * 64,
        'firma_sha256': 'b' * 64, // QA-10: firma obligatoria
        'notas': 'Mejoras de copia',
      });
      expect(v?.notas, 'Mejoras de copia');
      final t = leer('lib/presentation/pantallas/ajustes.dart');
      expect(t, contains('buscar_actualizacion_ahora'));
      expect(t, contains('instalar_actualizacion_ahora'));
      expect(t, contains('comprobando el permiso'));
    });

    test('UX-16 buscador con debounce, limpiar, unidad y coma', () {
      final t = leer('lib/presentation/pantallas/alimentos.dart');
      expect(t, contains('Duration(milliseconds: 250)'));
      expect(t, contains('limpiar_busqueda_alimento'));
      expect(t, contains('kcal/100 g'));
      expect(t, contains('cantidad_no_valida_aviso'));
      expect(formatoDecimalEs(1.5), '1,5');
    });
  });

  group('UX-17/18/20/21', () {
    test('UX-17 tokens y guía; literales de color no crecen sin control', () {
      expect(File('docs/GUIA_TEXTOS.md').existsSync(), isTrue);
      expect(Tokens.objetivoTactil, 48);
      var literales = 0;
      for (final f in Directory('lib/presentation')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        literales += RegExp(r'Color\(0x').allMatches(leer(f.path)).length;
      }
      // Techo Fase 6C: bajarlo al migrar a tokens, nunca subirlo.
      expect(literales, lessThanOrEqualTo(635), reason: '$literales');
    });

    testWidgets('UX-18 contenido interior con ancho máximo en tableta ancha',
        (tester) async {
      await tamanoPrueba(tester, const Size(1600, 900));
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: MarcoApartado(
            carpeta: Carpeta.compra,
            child: SizedBox.expand(key: Key('contenido_marco')),
          ),
        ),
      ));
      final ancho =
          tester.getSize(find.byKey(const Key('contenido_marco'))).width;
      expect(ancho, lessThanOrEqualTo(Tokens.anchoMaximoContenido));
    });

    test('UX-20 slider diferido, sondeo backoff y caché acotada', () {
      expect(leer('lib/presentation/pantallas/ajustes_dialogos.dart'),
          contains('onChangeEnd'));
      expect(leer('lib/presentation/pantallas/ajustes_extra.dart'),
          contains('_programarSondeo'));
      expect(leer('lib/main.dart'), contains('32 << 20'));
      expect(leer('lib/presentation/pantallas/avisos.dart'),
          contains('late final Future<InfoIa> _infoIa'));
    });

    test('UX-21 sustitución y restauración confirman con detalle', () {
      expect(leer('lib/presentation/pantallas/dieta_actual.dart'),
          contains('confirmar_sustitucion'));
      final ajustes = leer('lib/presentation/pantallas/ajustes.dart');
      expect(ajustes, contains('instantánea de tus'));
      expect(ajustes, contains('confirmar_cerrar_sesion'));
    });

    test('SEG-19 salida a modo local y guía Google', () {
      expect(leer('lib/presentation/pantallas/acceso_local.dart'),
          contains('entrar_local_puerta'));
      expect(leer('lib/presentation/pantallas/recuperar_acceso.dart'),
          contains('guia_recuperacion_google'));
    });
  });
}

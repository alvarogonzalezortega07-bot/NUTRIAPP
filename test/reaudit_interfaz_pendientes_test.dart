// Bloque interfaz limpia + pendientes de reauditoría (2026-12-29).
// Cada test nombra su hallazgo: si falla, el fallo ha vuelto.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/estado_agente.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/hidratacion/hidratacion.dart';
import 'package:nutriapp/domain/identidad/sesion_cuenta.dart';
import 'package:nutriapp/domain/micronutrientes/cobertura.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/presentation/tema/tokens.dart';
import 'package:nutriapp/presentation/widgets/errores_usuario.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/identidad/servicio_acceso_local.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/salud/servicio_salud.dart';
import 'package:nutriapp/application/suplementacion/servicio_suplementacion.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/identidad/almacen_credencial_local.dart';
import 'package:nutriapp/data/identidad/credencial_local.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';
import 'package:nutriapp/domain/suplementacion/suplementos.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_inferior.dart';
import 'package:nutriapp/presentation/widgets/estado_async.dart';

import 'apoyo.dart';

DocumentoClinico _doc(List<Hallazgo> hallazgos, {DateTime? fecha}) =>
    DocumentoClinico(
      id: 'd1',
      nombre: 'informe.pdf',
      subido: fecha ?? DateTime(2026, 11, 20),
      fecha: fecha,
      paginas: 1,
      paginasAnalizadas: 1,
      estado: EstadoAnalisis.analizado,
      hallazgos: hallazgos,
    );

Hallazgo _diag(String texto) => Hallazgo(
      tipo: TipoHallazgo.diagnostico,
      texto: texto,
      pagina: 1,
      confirmado: true,
    );

Hallazgo _med(String texto) => Hallazgo(
      tipo: TipoHallazgo.medicacion,
      texto: texto,
      pagina: 1,
      confirmado: true,
    );

Hallazgo _lab(String nombre, double valor, String unidad) => Hallazgo(
      tipo: TipoHallazgo.resultado,
      texto: nombre,
      analito: nombre,
      valor: valor,
      unidad: unidad,
      pagina: 1,
    );

double _contraste(Color a, Color b) {
  double lum(Color c) {
    double f(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) as double;
    return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
  }

  final la = lum(a);
  final lb = lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('interfaz limpia', () {
    test('resumen del agente sin modelo ni cola, con coma decimal', () {
      for (final fase in FaseAgente.values) {
        final r = EstadoAgente(fase, progreso: 40, tamanoGb: 3.66).resumen;
        expect(r, isNot(contains('Gemma')), reason: '$fase: $r');
        expect(r.toLowerCase(), isNot(contains('en cola')),
            reason: '$fase: $r');
        expect(r, isNot(contains('3.66')), reason: '$fase: $r');
      }
      expect(
        const EstadoAgente(FaseAgente.descargando, progreso: 40).resumen,
        contains('Descargando'),
      );
    });

    test('sin textos de estado positivo en la presentación', () {
      const prohibidos = [
        'Guardado en este dispositivo',
        'Guardando cambios',
        'en cola Gemma',
        'En cola ·',
        'pendiente(s) de analizar',
        'se guarda en este dispositivo',
        'IA ✓',
      ];
      for (final f in Directory('lib/presentation')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final t = leerFuente(f.path);
        for (final p in prohibidos) {
          expect(t, isNot(contains(p)), reason: '${f.path}: $p');
        }
      }
      expect(
          File('lib/presentation/widgets/aviso_sin_conexion.dart').existsSync(),
          isFalse);
    });

    test('UX2-05/06 sin jerga ni decimales con punto visibles', () {
      const jerga = ['JobScheduler', 'appDataFolder', 'USDA FDC', 'SHA-256'];
      for (final f in Directory('lib/presentation/pantallas')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final t = leerFuente(f.path);
        for (final j in jerga) {
          // El diagnóstico de Ajustes puede citar la huella; el resto no.
          if (f.path.endsWith('ajustes_extra.dart') && j == 'SHA-256') {
            continue;
          }
          expect(t, isNot(contains(j)), reason: '${f.path}: $j');
        }
      }
      expect(formatoDecimalEs(3.66, 2), '3,66');
    });

    test('UX2-07 contraste AA de tokens y píldora INICIO', () {
      expect(
          _contraste(Tokens.colorOk, Colors.white), greaterThanOrEqualTo(4.5));
      expect(_contraste(Tokens.colorAviso, Colors.white),
          greaterThanOrEqualTo(4.5));
      expect(_contraste(Tokens.colorError, Colors.white),
          greaterThanOrEqualTo(4.5));
      // Extremos del degradado de la píldora INICIO (barra_inferior.dart).
      expect(
        _contraste(const Color(0xFF0C7F39), Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contraste(const Color(0xFF076B2C), Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      final barra = leerFuente('lib/presentation/widgets/barra_inferior.dart');
      expect(barra, contains('0xFF0C7F39'));
      expect(barra, contains("key: const Key('barra_inicio')"));
      // UX2-09: foco de teclado en INICIO.
      expect(barra, contains('InkWell'));
    });

    test('UX2-09 ningún objetivo de 46 ni compacto en presentación', () {
      for (final f in Directory('lib/presentation')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final t = leerFuente(f.path);
        expect(t, isNot(contains('Size.fromHeight(46)')), reason: f.path);
        expect(t, isNot(contains('VisualDensity.compact')), reason: f.path);
      }
    });

    test('UX2-11 el modo nocturno aplica ThemeMode.dark', () {
      final app = leerFuente('lib/app.dart');
      expect(app, contains('ModoVisual.nocturno'));
      expect(app, contains('ThemeMode.dark'));
      expect(app, isNot(contains('themeMode: ThemeMode.light,')));
    });
  });

  group('QA-08 ramas de estado', () {
    test('ningún workflow escribe en ramas de estado ni force-push', () {
      for (final f in Directory('.github/workflows')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yml'))) {
        final t = leerFuente(f.path);
        for (final rama in ['ci-status', 'e2e-status', 'firebase-status']) {
          // Solo mención histórica en comentario QA-08 de ci.yml.
          final usos = t
              .split('\n')
              .where((l) => l.contains(rama) && !l.trim().startsWith('#'));
          expect(usos, isEmpty, reason: '${f.path}: $rama');
        }
        // Force-push solo a ramas generadas de recursos, nunca a
        // main ni a ramas de estado.
        for (final l in t.split('\n')) {
          if (l.contains('git push') &&
              (l.contains('--force') || l.contains(' -f'))) {
            expect(l, isNot(contains('ci-status')), reason: f.path);
            expect(l, isNot(contains('e2e-status')), reason: f.path);
            expect(l, isNot(contains('firebase-status')), reason: f.path);
            expect(l.trim().endsWith(' main'), isFalse, reason: f.path);
          }
        }
      }
    });
  });

  group('UX2-04/RA-33 errores para el usuario', () {
    test('el inglés crudo no pasa y el genérico no culpa a la conexión', () {
      for (final e in [
        'No space left on device',
        'Your plan has expired',
        'Permission denied',
        'Failed to load /data/user/0/app.db',
      ]) {
        final m = mensajeErrorUsuario(Exception(e), 'No se pudo guardar');
        expect(m, isNot(contains(e)), reason: e);
        expect(m.toLowerCase(), isNot(contains('conexión')), reason: e);
        expect(m, contains('Vuelve a intentarlo'), reason: e);
      }
      // Mensaje propio en español sí pasa.
      expect(
        mensajeErrorUsuario(
          Exception('No hay espacio suficiente en el dispositivo.'),
          'No se pudo guardar',
        ),
        contains('espacio suficiente'),
      );
    });
  });

  group('RA-11/36/38 clínica', () {
    test('RA-11 avisos de medicación conservadores', () {
      final a = avisosMedicacion([
        'Sintrom 4 mg',
        'Metformina 850 mg',
        'Levotiroxina 100 mcg',
        'Insulina glargina',
        'Litio 400 mg',
      ]).join('\n');
      expect(a, contains('vitamina K'));
      expect(a, contains('B12'));
      expect(a, contains('Levotiroxina'));
      expect(a, contains('hipoglucemia'));
      expect(a, contains('Litio'));
      expect(
          avisosMedicacion(['Paracetamol']).single, contains('no la modifica'));
      expect(avisosMedicacion(const []), isEmpty);
    });

    test('RA-36 diabetes insípida y gotas no activan por subcadena', () {
      for (final d in ['Diabetes insípida', 'Gotas oftálmicas']) {
        final p = evaluarClinica([
          _doc([_diag(d)])
        ], paraDieta: true);
        expect(p.ajustes, isEmpty, reason: d);
      }
      // Prediabetes tiene su propio ajuste por diseño.
      final pre = evaluarClinica([
        _doc([_diag('Prediabetes')])
      ], paraDieta: true);
      expect(pre.ajustes.keys, contains(AjusteDietetico.limitarAzucares));
      final p = evaluarClinica([
        _doc([_diag('Diabetes mellitus tipo 2')])
      ], paraDieta: true);
      expect(p.ajustes.keys, contains(AjusteDietetico.limitarAzucares));
    });

    test('RA-36/37 glucosa condicional e Infinity sin valorar', () {
      final alta = evaluarClinica([
        _doc([_lab('Glucosa', 140, 'mg/dL')])
      ]);
      final r = alta.resultados.single;
      expect(r.mensaje.toLowerCase(), contains('ayunas'));
      final inf = evaluarClinica([
        _doc([_lab('Glucosa', double.infinity, 'mg/dL')])
      ]);
      expect(inf.resultados, isEmpty);
      expect(inf.sinIdentificar, isNotEmpty);
    });

    test('RA-38 purinas ampliadas y nulos no verificables', () {
      const pc = PerfilClinico(
        documentos: [],
        resultados: [],
        diagnosticos: ['Gota'],
        medicaciones: [],
        alergenos: {},
        ajustes: {
          AjusteDietetico.limitarPurinas: ['gota'],
          AjusteDietetico.limitarSodio: ['hta'],
        },
        recomendaciones: [],
        sinIdentificar: [],
      );
      final excluidos = exclusionesClinicasPorNutrientes(pc, basePrueba);
      for (final id in ['caballa', 'arenque', 'boqueron']) {
        if (basePrueba.porId(id) != null) {
          expect(excluidos, contains(id), reason: id);
        }
      }
      final par = aplicarClinica(
        const ParametrosDieta(
          kcalDia: 2000,
          reparto: RepartoMacros(
            pctProteina: 30,
            pctGrasa: 30,
            pctCarbohidratos: 40,
          ),
          numeroComidas: 4,
        ),
        pc,
        basePrueba,
      );
      // Si la base tiene alimentos sin sodio, debe declararse.
      final sinSodio =
          basePrueba.alimentos.where((a) => a.micros['sodio_mg'] == null);
      if (sinSodio.isNotEmpty) {
        expect(par.personalizacion.join('\n'), contains('no es verificable'));
      }
    });
  });

  group('RA-26/27/28', () {
    test('RA-26 sodio incompleto no es cumplido', () {
      const ref =
          Referencia('sodio_mg', 'Sodio', 'mg', 2000, TipoReferencia.limite);
      const c = Cobertura(ref, 900, false, []);
      expect(c.noVerificable, isTrue);
      expect(c.atencion, isFalse);
      const completa = Cobertura(ref, 900, true, []);
      expect(completa.noVerificable, isFalse);
    });

    test('RA-28 restricción de líquidos capa el objetivo', () {
      expect(
        objetivoBebidaMl(
          sexo: Sexo.hombre,
          minutosEjercicio: 120,
          calor: true,
          restriccionLiquidos: true,
        ),
        maximoObjetivoRestriccionMl,
      );
      final pc = evaluarClinica([
        _doc([_diag('Insuficiencia cardiaca con restricción de líquidos')])
      ], paraDieta: true);
      expect(restriccionLiquidosDetectada(pc), isTrue);
    });
  });

  group('RA-50/52', () {
    test('RA-50 sesión corrupta se declara, no abre local en silencio', () {
      expect(SesionCuenta.deJson(const {'metodo': 'google'}).corrupta, isTrue);
      expect(SesionCuenta.deJson(const {'metodo': 'raro'}).corrupta, isTrue);
      expect(SesionCuenta.deJson(const {'metodo': 'local'}).corrupta, isFalse);
      expect(
        SesionCuenta.deJson(const {'metodo': 'google', 'uid': 'abc'}).esGoogle,
        isTrue,
      );
    });

    test('RA-52 cambioPct finito y avisos de ganancia/peso bajo', () {
      final r = ResumenEvolucion.de([
        Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 0, alturaCm: 170),
        Medicion(fecha: DateTime(2026, 11, 20), pesoKg: 50, alturaCm: 170),
      ]);
      expect(r, isNotNull);
      expect(r!.cambioPct.isFinite, isTrue);
      final ganancia = ResumenEvolucion.de([
        Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 70, alturaCm: 170),
        Medicion(fecha: DateTime(2026, 11, 15), pesoKg: 73, alturaCm: 170),
      ])!;
      expect(ganancia.avisos.join('\n'), contains('Ganancia rápida'));
      final bajo = ResumenEvolucion.de([
        Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 50, alturaCm: 180),
        Medicion(fecha: DateTime(2026, 11, 20), pesoKg: 50, alturaCm: 180),
      ])!;
      expect(bajo.avisos.join('\n'), contains('bajo peso'));
    });

    test('RA-52 techo kcal con aviso en parámetros', () {
      final gen = GeneradorDietas(basePrueba);
      final p = perfilCompletoPrueba.copiar(
        edad: () => 25,
        sexo: () => Sexo.hombre,
        alturaCm: () => 205,
        pesoKg: () => 140,
      );
      final r = gen.parametrosDesdePerfil(p);
      expect(r.esValido, isTrue, reason: '${r.errores}');
      expect(r.valor!.kcalDia, lessThanOrEqualTo(5000));
      if (r.valor!.kcalDia == 5000) {
        expect(r.valor!.personalizacion.join('\n'), contains('5.000'));
      }
    });
  });
  group('RA-12/15/29/31/32/51 datos', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('nutriapp_ra'));
    tearDown(() => dir.deleteSync(recursive: true));

    AlmacenCifrado almacen() => AlmacenCifrado(
          clave: AlmacenClaveMemoria(),
          directorio: () async => dir,
        );

    test('RA-15 restaurar sustituye y borra dentro de la transacción',
        () async {
      final a = almacen();
      await a.guardar('perfil', {'edad': 40});
      await a.guardar('viejo', {'x': 1});
      await a.guardarAdjuntoCopia('original_viejo', Uint8List.fromList([1]));
      await a.restaurarAtomico(
        documentos: {
          'perfil': {'edad': 41}
        },
        borrarDocumentos: {'viejo'},
        borrarAdjuntos: {'original_viejo'},
      );
      expect((await a.leer('perfil'))?['edad'], 41);
      expect(await a.leer('viejo'), isNull);
      expect(await a.leerAdjuntoCopia('original_viejo'), isNull);
      expect(await a.nombres(), isNot(contains('viejo')));
    });

    test('RA-31 envoltorio con forma inesperada no tumba la lectura', () async {
      final a = almacen();
      await a.guardar('perfil', {'edad': 40});
      await a.guardar('perfil', {'edad': 41});
      // Corromper el documento vigente con forma inesperada: debe caer
      // al historial o lanzar ErrorDescifrado, nunca TypeError.
      final vigente = File('${dir.path}/perfil.cifrado');
      expect(vigente.existsSync(), isTrue);
      vigente.writeAsStringSync('{"datos": 123, "nonce": true}');
      final b = AlmacenCifrado(
        clave: await _claveDe(a),
        directorio: () async => dir,
      );
      try {
        final v = await b.leer('perfil');
        expect(v?['edad'], anyOf(40, 41));
      } on ErrorDescifrado {
        // Aceptable: error declarado, no TypeError.
      }
    });

    test('RA-32 copia malformada lanza CopiaNoValida, no TypeError', () async {
      const cifrador = CifradorCopiasArgon2(enAislado: false);
      for (final j in [
        {'app': 'NUTRIAPP-COPIA', 'kdf': 'Argon2id', 'memoria_kib': 'x'},
        {
          'app': 'NUTRIAPP-COPIA',
          'kdf': 'Argon2id',
          'memoria_kib': 19456,
          'pasadas': 2,
          'sal': '!!',
          'datos': 'AA==',
          'nonce': 'AA==',
          'mac': 'AA==',
        },
      ]) {
        await expectLater(
          cifrador.descifrar(utf8.encode(jsonEncode(j)), 'clave'),
          throwsA(isA<CopiaNoValida>()),
        );
      }
    });

    test('RA-51 archivoEn rechaza rutas con ..', () async {
      final a = almacen();
      await expectLater(a.archivoEn('..', 'x'), throwsA(anything));
      await expectLater(a.archivoEn('ok', '../x'), throwsA(anything));
    });

    test('RA-12 estado mixto: rotar re-envuelve y el reinicio abre', () async {
      final a1 = almacen();
      await a1.guardar('perfil', {'edad': 44});
      final antigua = await a1.claveActualBytes();
      File('${dir.path}/llave_auto.json').writeAsStringSync(
        jsonEncode({'clave': base64Encode(antigua)}),
      );
      final credenciales = AlmacenCredencialLocalMemoria();
      final registro = await const CredencialLocal(enAislado: false)
          .crearConClave('alvaro', 'clave-segura', antigua);
      await credenciales.guardar(registro);

      final a2 = almacen();
      final s2 = ServicioAccesoLocal(
        almacen: credenciales,
        credencial: const CredencialLocal(enAislado: false),
        claveDatos: a2,
      );
      await s2.prepararArranque();
      expect(await s2.entrar('alvaro', 'clave-segura'), isTrue);
      expect(File('${dir.path}/llave_auto.json').existsSync(), isFalse);
      expect((await a2.leer('perfil'))?['edad'], 44);

      // Reinicio: solo contraseña, sin llave_auto ni Keystore.
      final a3 = almacen();
      final s3 = ServicioAccesoLocal(
        almacen: credenciales,
        credencial: const CredencialLocal(enAislado: false),
        claveDatos: a3,
      );
      await s3.prepararArranque();
      expect(await s3.entrar('alvaro', 'clave-segura'), isTrue);
      expect((await a3.leer('perfil'))?['edad'], 44);
    });
  });

  group('RA-35/49 preferencias y salud', () {
    test('RA-35 la instrucción 31.ª y «sin pan»/«sin uvas» se aplican',
        () async {
      InstruccionPersonal ins(int i, String texto) => InstruccionPersonal(
            id: 'i$i',
            texto: texto,
            tipo: TipoInstruccion.exclusionVoluntaria,
            permanente: true,
          );
      final perfil = perfilCompletoPrueba.copiar(instrucciones: [
        for (var i = 0; i < 30; i++) ins(i, 'sin alimento inexistente $i'),
        ins(30, 'sin pan'),
        ins(31, 'sin uvas'),
      ]);
      final planes = RepositorioPlanesMemoria();
      final dietas = servicioDietasPrueba(
        RepositorioPerfilMemoria(perfil),
        planes,
      );
      final r = await dietas.generar(noviembre2026());
      expect(r.esValido, isTrue, reason: '${r.errores}');
      final ids = {
        for (final c in r.valor!.comidas)
          for (final alt in c.alternativas)
            for (final rac in alt.raciones) rac.alimentoId,
      };
      expect(ids.where((id) => id.startsWith('pan')), isEmpty);
      expect(ids.where((id) => id.startsWith('uva')), isEmpty);
    });

    test('RA-49 futuras fuera y dos pesadas en el mismo minuto entran',
        () async {
      final ahora = DateTime(2026, 12, 29, 12);
      LecturaSalud peso(DateTime f, double v) => LecturaSalud(
            tipo: 'peso',
            fecha: f,
            valor: v,
            origen: 'bascula',
          );
      final fuente = _FuenteSaludFalsa([
        peso(DateTime(2026, 12, 29, 11, 0, 10), 80),
        peso(DateTime(2026, 12, 29, 11, 0, 50), 80.4),
        peso(DateTime(2026, 12, 30, 12), 79),
      ]);
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final salud = ServicioSalud(
        fuente: fuente,
        evolucion: ServicioEvolucion(
          mediciones: RepositorioMedicionesMemoria(),
          perfiles: perfiles,
        ),
        perfiles: perfiles,
        reloj: () => ahora,
      );
      final r = await salud.importar();
      expect(r.nuevas, 2);
      final otra = await salud.importar();
      expect(otra.nuevas, 0);
    });
  });

  group('QA2-02/03/08 accesibilidad y error', () {
    testWidgets('barra a escala 2,2 sin desborde e INICIO con semántica',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.2),
            ),
            child: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: BarraInferior(
                activa: Carpeta.inicio,
                alSeleccionar: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final h = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Inicio'), findsWidgets);
      await expectLater(
        tester,
        meetsGuideline(labeledTapTargetGuideline),
      );
      h.dispose();
    });

    testWidgets('EstadoError y EstadoVacio cumplen pautas táctiles',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EstadoError(
              accion: 'No se pudo cargar',
              error: Exception('No space left on device'),
              alReintentar: () {},
            ),
          ),
        ),
      );
      expect(find.textContaining('No space'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
      final h = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      h.dispose();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: EstadoVacio(mensaje: 'Sin documentos')),
        ),
      );
      expect(find.text('Sin documentos'), findsOneWidget);
    });

    testWidgets('UX2-10 snack de error con Reintentar y 8 s', (tester) async {
      var reintentos = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  snackErrorUsuario(
                    Exception('boom'),
                    'No se pudo guardar',
                    alReintentar: () => reintentos++,
                  ),
                ),
                child: const Text('Probar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Probar'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(reintentos, 1);
    });
  });

  group('RA-27 suplementos con analítica y medicación', () {
    test('omega 3 con TG, anticoagulante y alergia: algas + consulta',
        () async {
      final perfil = perfilCompletoPrueba.copiar(
        alergias: {Alergeno.pescado},
      );
      final dietas = servicioDietasPrueba(
        RepositorioPerfilMemoria(perfil),
        RepositorioPlanesMemoria(),
      );
      dietas.clinico = () async => evaluarClinica([
            _doc([_med('Sintrom 4 mg'), _lab('Triglicéridos', 220, 'mg/dL')]),
          ], paraDieta: true);
      await dietas.generar(noviembre2026());
      final r = await ServicioSuplementacion(dietas).evaluar(noviembre2026());
      final o = r.evaluaciones.firstWhere((e) => e.ficha.id == 'omega3');
      expect(o.estado, EstadoSuplemento.valorar);
      expect(o.motivo, contains('algas'));
      expect(o.motivo, contains('medicación registrada'));
    });

    test('analítica caducada no decide suplementar', () async {
      final dietas = servicioDietasPrueba(
        RepositorioPerfilMemoria(perfilCompletoPrueba),
        RepositorioPlanesMemoria(),
      );
      dietas.clinico = () async => evaluarClinica([
            _doc([_lab('Triglicéridos', 220, 'mg/dL')],
                fecha: DateTime(2025, 1, 1)),
          ], paraDieta: true);
      await dietas.generar(noviembre2026());
      final r = await ServicioSuplementacion(dietas).evaluar(noviembre2026());
      final o = r.evaluaciones.firstWhere((e) => e.ficha.id == 'omega3');
      // Puede valorar por pescado del plan, pero no por la analítica:
      // el motivo no debe citar triglicéridos como decisión vigente.
      if (o.motivo.contains('Triglicéridos')) {
        expect(o.estado, EstadoSuplemento.noIndicado);
        expect(o.motivo, contains('repítela'));
      }
    });
  });
}

Future<AlmacenClave> _claveDe(AlmacenCifrado a) async {
  final clave = AlmacenClaveMemoria();
  await clave.escribir(await a.claveActualBytes());
  return clave;
}

class _FuenteSaludFalsa implements FuenteSalud {
  _FuenteSaludFalsa(this.lecturas);
  final List<LecturaSalud> lecturas;
  @override
  Future<EstadoSalud> estado() async => EstadoSalud.sinPlataforma;
  @override
  Future<List<String>> pedirPermisos() async => const [];
  @override
  Future<List<LecturaSalud>> leer(DateTime desde) async => lecturas;
  @override
  Future<void> instalar() async {}
  @override
  Future<void> abrirAjustes() async {}
}

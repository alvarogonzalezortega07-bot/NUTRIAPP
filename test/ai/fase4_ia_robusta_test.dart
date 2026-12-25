/// Fase 4 · IA local robusta, concurrencia y cancelación.
/// Guardas de regresión por ID: IA-01, IA-02, IA-12, IA-13, IA-17, IA-18,
/// IA-21, IA-22, IA-23 e IA-25. Deterministas: fakes, jitter fijo y
/// temporizador inyectado; el contrato Kotlin se fija sobre su código
/// (CI no ejecuta tests Kotlin sin tocar workflows).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/cancelacion_ia.dart';
import 'package:nutriapp/ai/cola_inferencia.dart';
import 'package:nutriapp/ai/estado_agente.dart';
import 'package:nutriapp/ai/gemma/proteccion_recursos.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/prioridad_inferencia.dart';
import 'package:nutriapp/ai/reintentos_ia.dart';
import 'package:nutriapp/ai/timeouts_ia.dart';
import 'package:nutriapp/ai/validacion_narrativa.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';
import 'package:nutriapp/application/sistema/estado_red.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';

import '../apoyo.dart';

class _TemporizadorFalso implements Timer {
  _TemporizadorFalso(this.duracion, this._accion);
  final Duration duracion;
  final void Function() _accion;
  bool _activo = true;
  @override
  bool get isActive => _activo;
  @override
  int get tick => 0;
  @override
  void cancel() => _activo = false;
  void disparar() {
    if (!_activo) return;
    _activo = false;
    _accion();
  }
}

class _MotorControlado implements MotorAnalisis {
  _MotorControlado({this.estado = EstadoIa.enPausa, this.detalle});

  EstadoIa estado;
  String? detalle;
  int instalaciones = 0;
  int reanudaciones = 0;
  int consultas = 0;
  bool fallarInstalar = false;
  String respuesta = 'Texto válido en español.';
  Completer<String>? bloqueo;

  @override
  Future<InfoIa> info() async => InfoIa(
        estado,
        modelo: 'Gemma 4 E4B',
        progreso: estado == EstadoIa.lista ? 100 : 40,
        detalle: detalle,
        tamanoGb: 3.66,
        datosMoviles: true,
      );

  @override
  Stream<int> instalar() async* {
    instalaciones++;
    if (fallarInstalar) throw StateError(detalle ?? 'fallo');
    yield 100;
    estado = EstadoIa.lista;
  }

  @override
  Future<String> leerImagen(
    Uint8List imagen,
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.documento,
  }) =>
      redactar(instruccion, casoUso: casoUso);

  @override
  Future<String> redactar(
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.redaccion,
  }) async {
    consultas++;
    final b = bloqueo;
    if (b != null) return b.future;
    return respuesta;
  }

  @override
  Future<void> precalentar() async {}
  @override
  Future<void> precargar() async {}
  @override
  Future<void> pausarDescarga() async => estado = EstadoIa.enPausa;
  @override
  Future<void> reanudarDescarga() async {
    reanudaciones++;
    estado = EstadoIa.descargando;
  }

  @override
  Future<void> liberarMemoria() async {}
  @override
  Future<void> cancelarFondo() async {}
}

void main() {
  group('IA-01 pausa de descarga persistente', () {
    test('pausar y reiniciar no reanuda, tampoco con datos móviles ni red',
        () async {
      final ia = _MotorControlado(estado: EstadoIa.enPausa);
      final red = ValueNotifier(EstadoRed.conectadaMovil);
      final agente = AgenteIa(
        ia: ia,
        clinico: clinicoPrueba(ia: ia),
        red: red,
      );
      await agente.arrancar();
      expect(agente.pausadoPorUsuario, isTrue);
      expect(ia.instalaciones, 0);
      await agente.alVolver();
      red.value = EstadoRed.sinRed;
      red.value = EstadoRed.conectadaMovil;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ia.instalaciones, 0);
      await agente.refrescar();
      expect(agente.estado.fase, FaseAgente.enPausa);
      // Solo la reanudación explícita levanta la pausa.
      await agente.reanudar();
      expect(ia.reanudaciones, 1);
      expect(ia.instalaciones, 1);
      await agente.dispose();
    });

    test('contrato Kotlin/Dart: iniciar idempotente no limpia la pausa', () {
      final kt = File(
        'android/app/src/main/kotlin/es/nutriapp/nutriapp/DescargaModelo.kt',
      ).readAsStringSync();
      expect(kt, contains('mismoModelo'));
      expect(kt, contains('IA-01'));
      // La pausa solo se limpia en reanudarUsuario o con modelo distinto.
      final iniciar = kt.substring(
        kt.indexOf('fun iniciar'),
        kt.indexOf('fun reanudar(c: Context)'),
      );
      expect(iniciar, contains('CLAVE_PAUSADA, true'));
      final dart = File('lib/data/descargas/descarga_modelo_android.dart')
          .readAsStringSync();
      expect(dart, contains("previo['pausada'] == true"));
      final motor = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
      expect(motor, contains('instalar() idempotente no levanta la pausa'));
    });
  });

  group('IA-02 reintentos clasificados con backoff y tope', () {
    test('clasificación y espera exponencial con jitter fijo y tope', () {
      const p = PoliticaReintentosIa(jitter: _jitterCero);
      expect(
        clasificarFalloIa(EstadoIa.sinConexion, null),
        ClaseFalloIa.red,
      );
      expect(
        clasificarFalloIa(EstadoIa.error, 'no supera SHA-256'),
        ClaseFalloIa.terminal,
      );
      expect(
          clasificarFalloIa(EstadoIa.enPausa, null), ClaseFalloIa.pausaUsuario);
      expect(
        clasificarFalloIa(EstadoIa.sinEspacio, null),
        ClaseFalloIa.espacio,
      );
      // jitter 0 => 75 % de 20/40/80 s.
      expect(p.esperaPara(ClaseFalloIa.transitorio, 1),
          const Duration(seconds: 15));
      expect(p.esperaPara(ClaseFalloIa.transitorio, 2),
          const Duration(seconds: 30));
      expect(p.esperaPara(ClaseFalloIa.transitorio, 3),
          const Duration(seconds: 60));
      // Tope de intentos y clases sin temporizador.
      expect(p.esperaPara(ClaseFalloIa.transitorio, 7), isNull);
      expect(p.esperaPara(ClaseFalloIa.terminal, 1), isNull);
      expect(p.esperaPara(ClaseFalloIa.pausaUsuario, 1), isNull);
      expect(p.esperaPara(ClaseFalloIa.espacio, 1), isNull);
      expect(
        p.esperaPara(ClaseFalloIa.red, 1, hayEventoRed: true),
        isNull,
      );
      expect(
        p.esperaPara(ClaseFalloIa.red, 1),
        const Duration(seconds: 15),
      );
      expect(
        p.esperaPara(ClaseFalloIa.transitorio, 6)! <=
            const Duration(minutes: 10),
        isTrue,
      );
    });

    test('el agente programa backoff y se detiene en el tope', () async {
      final ia = _MotorControlado(
        estado: EstadoIa.error,
        detalle: 'fallo transitorio',
      )..fallarInstalar = true;
      final temporizadores = <_TemporizadorFalso>[];
      final agente = AgenteIa(
        ia: ia,
        clinico: clinicoPrueba(ia: ia),
        politicaReintentos: const PoliticaReintentosIa(
          maxIntentos: 2,
          jitter: _jitterCero,
        ),
        crearTemporizador: (d, a) {
          final t = _TemporizadorFalso(d, a);
          temporizadores.add(t);
          return t;
        },
      );
      await agente.arrancar();
      expect(
          temporizadores.map((t) => t.duracion), [const Duration(seconds: 15)]);
      temporizadores.last.disparar();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(temporizadores.last.duracion, const Duration(seconds: 30));
      temporizadores.last.disparar();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // Tope alcanzado: no se programa un tercer temporizador.
      expect(temporizadores.length, 2);
      expect(ia.instalaciones, 3);
      await agente.dispose();
    });

    test('sin red espera al evento, no a un temporizador', () async {
      final ia = _MotorControlado(
        estado: EstadoIa.sinConexion,
        detalle: 'Sin conexión',
      )..fallarInstalar = true;
      final temporizadores = <_TemporizadorFalso>[];
      final red = ValueNotifier(EstadoRed.sinRed);
      final agente = AgenteIa(
        ia: ia,
        clinico: clinicoPrueba(ia: ia),
        red: red,
        crearTemporizador: (d, a) {
          final t = _TemporizadorFalso(d, a);
          temporizadores.add(t);
          return t;
        },
      );
      await agente.arrancar();
      expect(temporizadores, isEmpty);
      ia
        ..fallarInstalar = false
        ..estado = EstadoIa.sinConexion;
      red.value = EstadoRed.conectada;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(ia.instalaciones, greaterThanOrEqualTo(2));
      await agente.dispose();
    });
  });

  group('IA-12 presupuesto RAM por variante/backend/visión', () {
    test('umbrales conservadores y comprobación antes/durante/después',
        () async {
      expect(
        ramRequeridaMb(variante: VarianteGemma.e4b),
        greaterThan(512),
      );
      expect(
        ramRequeridaMb(variante: VarianteGemma.e4b, vision: true),
        greaterThan(ramRequeridaMb(variante: VarianteGemma.e4b)),
      );
      expect(
        ramRequeridaMb(
          variante: VarianteGemma.e4b,
          backend: BackendIa.cpu,
        ),
        greaterThan(ramRequeridaMb(variante: VarianteGemma.e4b)),
      );
      expect(
        ramRequeridaMb(
          variante: VarianteGemma.e4b,
          modeloYaCargado: true,
        ),
        lessThan(ramRequeridaMb(variante: VarianteGemma.e4b)),
      );
      expect(
        ramRequeridaMb(variante: VarianteGemma.e2b),
        lessThan(ramRequeridaMb(variante: VarianteGemma.e4b)),
      );
      // 900 MB bastaban con el umbral antiguo y ya no para cargar E4B.
      const escasa = EstadoRecursos(
        bateria: 90,
        cargando: false,
        ramDisponibleMb: 900,
        ramBaja: false,
      );
      expect(escasa.memoriaInsuficiente, isFalse);
      expect(
        escasa.memoriaInsuficientePara(variante: VarianteGemma.e4b),
        isTrue,
      );
      final control = ProteccionRecursos(leer: () async => escasa);
      await expectLater(
        control.comprobar(variante: VarianteGemma.e4b),
        throwsA(isA<AnalisisPausadoPorRecursos>()),
      );
      // Con el modelo ya cargado, generar sí cabe en 900 MB.
      await control.comprobar(
        variante: VarianteGemma.e4b,
        modeloYaCargado: true,
      );
      final motor = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
      expect(motor, contains('antes del retroceso a CPU'));
      expect(motor, contains('modeloYaCargado: true'));
    });
  });

  group('IA-13 timeouts por fase y recuperación', () {
    test('un bloqueo nativo vence y el recurso tardío se cierra', () async {
      final tardio = Completer<String>();
      var cerradoTarde = false;
      await expectLater(
        conTimeoutFase(
          tardio.future,
          fase: 'cargar el modelo',
          limite: const Duration(milliseconds: 20),
          alCompletarTarde: (_) => cerradoTarde = true,
        ),
        throwsA(isA<TimeoutFaseIa>()),
      );
      tardio.complete('modelo');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(cerradoTarde, isTrue);
      final motor = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
      for (final fase in [
        'inicializar el motor de IA',
        'registrar el modelo',
        'cargar el modelo en la GPU',
        'abrir la sesión de IA',
        'LimitesFaseIa.tareaCompleta',
      ]) {
        expect(motor, contains(fase), reason: fase);
      }
    });
  });

  group('IA-17 sesión local a cada tarea', () {
    test('sin reiniciarSesion público ni llamadas externas', () {
      for (final ruta in [
        'lib/ai/motor_analisis.dart',
        'lib/ai/gemma/motor_gemma.dart',
        'lib/application/clinico/servicio_clinico.dart',
        'lib/application/asistente/servicio_asistente.dart',
        'lib/application/perfil/interpretacion_imc.dart',
      ]) {
        final fuente = File(ruta).readAsStringSync();
        expect(fuente, isNot(contains('.reiniciarSesion()')), reason: ruta);
        expect(
          fuente,
          isNot(contains('Future<void> reiniciarSesion')),
          reason: ruta,
        );
      }
      final motor = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
      expect(motor, contains('_cerrarSesionPropia'));
      expect(motor, contains('activa.prioridad == PrioridadInferencia.fondo'));
    });
  });

  group('IA-18 mutex nativo fail-closed con propietario', () {
    test('contrato Dart/Kotlin: timeout propaga y solo libera el dueño', () {
      final motor = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
      expect(motor, contains('fail-closed'));
      expect(motor, isNot(contains('la cola Dart sigue serializando')));
      expect(motor, contains("'propietario': propietario"));
      final kt = File(
        'android/app/src/main/kotlin/es/nutriapp/nutriapp/'
        'MutexInferenciaGemma.kt',
      ).readAsStringSync();
      expect(kt, contains('actual != propietario'));
      expect(kt, contains('IA-18'));
    });
  });

  group('IA-21 cancelación detiene reintentos y fragmentos', () {
    test('token cancelado en cola no ejecuta la tarea', () async {
      final cola = ColaInferencia();
      final token = TokenCancelacion();
      final bloqueo = Completer<void>();
      final primera = cola.ejecutar(() async {
        await bloqueo.future;
        return 'primera';
      });
      var ejecutada = false;
      final segunda = cola.ejecutar(
        () async {
          ejecutada = true;
          return 'segunda';
        },
        prioridad: PrioridadInferencia.fondo,
        token: token,
      );
      token.cancelar();
      bloqueo.complete();
      expect(await primera, 'primera');
      await expectLater(segunda, throwsA(isA<InferenciaCancelada>()));
      expect(ejecutada, isFalse);
      expect(cola.maxConcurrente, 1);
    });

    test('cancelar el fondo no reintenta el mismo bloque clínico', () async {
      final ia = _MotorControlado(estado: EstadoIa.lista)
        ..bloqueo = Completer<String>();
      final repo = RepositorioClinicoMemoria();
      final clinico = ServicioClinico(
        repositorio: repo,
        conversor: _ConversorTexto(),
        ia: ia,
        reloj: noviembre2026,
      );
      final adjunto = clinico.adjuntar([
        ArchivoAdjunto(
          'informe.txt',
          Uint8List.fromList(utf8.encode(
              'Informe de microbiota intestinal con observaciones clínicas detalladas. ' *
                  20)),
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(ia.consultas, 1);
      await clinico.cancelarAnalisis();
      // La respuesta tardía no debe provocar reintento ni guardar análisis.
      ia.bloqueo!.complete('{"tipo":"otro"}');
      await adjunto;
      await clinico.esperar();
      expect(ia.consultas, 1);
      final doc = (await clinico.documentos()).single;
      expect(doc.estado, EstadoAnalisis.pendiente,
          reason:
              '${clinico.avisos.join(' | ')} resumen=${doc.resumen} hallazgos=${doc.hallazgos.length} consultas=${ia.consultas}');
    });
  });

  group('IA-22 presupuesto de salida único por caso de uso', () {
    test('documento 1024, redacción 512, humo 8, coherente con 4096', () {
      expect(CasoUsoIa.documento.tokensSalida, tokensSalidaDocumento);
      expect(CasoUsoIa.redaccion.tokensSalida, tokensSalidaRedaccion);
      expect(CasoUsoIa.humo.tokensSalida, tokensSalidaHumo);
      for (final caso in CasoUsoIa.values) {
        expect(
          presupuestoEntrada(salida: caso.tokensSalida) + caso.tokensSalida,
          presupuestoTotalTokens,
        );
        expect(
          presupuestoTotalTokens,
          lessThanOrEqualTo(contextoMaxTokensGemma),
        );
      }
      final motor = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
      expect(motor, contains('maxOutputTokens: casoUso.tokensSalida'));
      expect(motor, isNot(contains('maxOutputTokens: tokensSalidaDocumento')));
    });
  });

  group('IA-23 truncado por secciones con prioridades', () {
    test('las instrucciones finales y reglas críticas nunca se truncan', () {
      final contexto = List.generate(
        400,
        (i) => 'Dato clínico de contexto número $i con texto suficiente.',
      ).join('\n');
      final prompt = ajustarSeccionesAlPresupuesto(
        [
          const SeccionPrompt(
            'REGLA CLÍNICA: no inventes alergias.',
            prioridad: PrioridadSeccion.critica,
            recortable: false,
          ),
          SeccionPrompt(contexto, prioridad: PrioridadSeccion.baja),
          const SeccionPrompt(
            'Instrucciones del usuario:\n- Sin pescado, me gusta el pollo.',
            prioridad: PrioridadSeccion.critica,
            recortable: false,
          ),
        ],
        casoUso: CasoUsoIa.redaccion,
      );
      expect(prompt, contains('REGLA CLÍNICA'));
      expect(prompt, contains('Sin pescado, me gusta el pollo'));
      expect(
        cabeEnPresupuesto(prompt, salida: tokensSalidaRedaccion),
        isTrue,
      );
    });

    test('ajustarPrompt conserva principio y final, descarta el centro', () {
      final lineas = [
        'REGLAS: responde solo JSON.',
        ...List.generate(400, (i) => 'Contexto intermedio $i ' * 4),
        'INSTRUCCIÓN FINAL: excluye el pescado.',
      ];
      final ajustado = ajustarPromptAlPresupuesto(lineas.join('\n'));
      expect(ajustado, contains('REGLAS'));
      expect(ajustado, contains('INSTRUCCIÓN FINAL'));
      expect(
        cabeEnPresupuesto(ajustado, salida: tokensSalidaRedaccion),
        isTrue,
      );
    });

    test('críticas que no caben lanzan en vez de truncarse', () {
      expect(
        () => ajustarSeccionesAlPresupuesto([
          SeccionPrompt(
            'Regla crítica. ' * 2000,
            prioridad: PrioridadSeccion.critica,
            recortable: false,
          ),
        ]),
        throwsStateError,
      );
    });
  });

  group('IA-25 grounding narrativo y caché versionada', () {
    const fuente = 'Plan de 2000 kcal/día. Proteína 25 %. IMC 24,7. '
        'Diagnósticos: hipotiroidismo.';

    test('acepta narrativa fundamentada y rechaza la inventada', () {
      expect(
        narrativaValida(
          'Tu plan de 2000 kcal/día con 25 % de proteína encaja contigo.',
          fuente: fuente,
        ),
        isTrue,
      );
      expect(
        narrativaValida(
          'Tu plan de 1500 kcal/día es ideal.',
          fuente: fuente,
        ),
        isFalse,
        reason: 'cifra inventada',
      );
      expect(
        narrativaValida(
          'Based on your results, this plan should help you with health.',
          fuente: fuente,
        ),
        isFalse,
        reason: 'inglés filtrado',
      );
      expect(
        narrativaValida('Debes tomar 50 mg cada mañana.', fuente: fuente),
        isFalse,
        reason: 'dosis',
      );
      expect(
        narrativaValida('Tienes diabetes y debes cuidarte.', fuente: fuente),
        isFalse,
        reason: 'diagnóstico no fundamentado',
      );
      expect(
        narrativaValida(
          'ContextLimitException: RESOURCE_EXHAUSTED',
          fuente: fuente,
        ),
        isFalse,
      );
    });

    test('huella SHA-256 y caché con versión+modelo+instrucción', () async {
      expect(huella('abc').length, 64);
      expect(huella('abc'), huella('abc'));
      expect(huella('abc'), isNot(huella('abd')));
      final ia = _MotorControlado(estado: EstadoIa.lista)
        ..respuesta = 'Tu plan de 2000 kcal/día encaja contigo.';
      final cache = CacheAsistenteMemoria();
      final asistente = ServicioAsistente(ia: ia, cache: cache);
      expect(
        await asistente.comentar('dieta', fuente),
        'Tu plan de 2000 kcal/día encaja contigo.',
      );
      expect(cache.datos.keys.single.length, 64);
      expect(cache.datos.containsKey('dieta'), isFalse);
      // Misma clave, otra instrucción: no reutiliza el comentario anterior.
      ia.respuesta = 'Otro comentario sin cifras.';
      expect(
        await asistente.comentar('dieta', 'Otra instrucción distinta.'),
        'Otro comentario sin cifras.',
      );
      expect(ia.consultas, 2);
      // Salida sin grounding: no se muestra ni se cachea.
      ia.respuesta = 'Debes tomar 50 mg cada mañana.';
      expect(
        await asistente.comentar('nueva', fuente),
        isNull,
      );
    });
  });

  test('single-flight: ciclos simultáneos del agente comparten trabajo',
      () async {
    final ia = _MotorControlado(estado: EstadoIa.descargando);
    final agente = AgenteIa(ia: ia, clinico: clinicoPrueba(ia: ia));
    await Future.wait([agente.arrancar(), agente.arrancar()]);
    expect(ia.instalaciones, 1);
    await agente.dispose();
  });
}

double _jitterCero() => 0;

class _ConversorTexto implements ConversorDocumentos {
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async =>
      DocumentoEnMemoria([
        PaginaDocumento.texto(utf8.decode(bytes, allowMalformed: true)),
      ]);
}

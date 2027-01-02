import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/estado_agente.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuestos_rendimiento.dart';
import 'package:nutriapp/ai/telemetria_ia.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';

import '../apoyo.dart';

class MotorDescargaControlada implements MotorAnalisis {
  MotorDescargaControlada();

  bool lista = false;
  bool pausada = false;
  int instalaciones = 0;
  int humos = 0;
  int inferencias = 0;
  int precargas = 0;
  int liberaciones = 0;
  final Completer<void> puedeTerminar = Completer<void>();

  @override
  Future<InfoIa> info() async => InfoIa(
        pausada
            ? EstadoIa.enPausa
            : lista
                ? EstadoIa.lista
                : EstadoIa.descargando,
        modelo: 'Gemma 4 E4B',
        progreso: lista ? 100 : 40,
        tamanoGb: 3.66,
        inferencias: inferencias,
      );

  @override
  Stream<int> instalar() async* {
    instalaciones++;
    yield 40;
    await puedeTerminar.future;
    if (pausada) return;
    lista = true;
    yield 100;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.documento}) async {
    inferencias++;
    return '{"tipo":"otro","fecha":null,"resumen":"ok","resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],"recomendaciones":[]}';
  }

  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) =>
      leerImagen(Uint8List(0), instruccion);

  @override
  Future<void> precalentar() async {
    humos++;
    inferencias++;
  }

  @override
  Future<void> precargar() async => precargas++;

  @override
  Future<void> pausarDescarga() async => pausada = true;

  @override
  Future<void> reanudarDescarga() async {
    pausada = false;
    if (!puedeTerminar.isCompleted) puedeTerminar.complete();
  }

  @override
  Future<void> liberarMemoria() async => liberaciones++;

  @override
  Future<void> cancelarFondo() async {}
}

void main() {
  test(
    'PERF3-IA-01 al entrar descarga sola; sin trabajo no hay humo',
    () async {
      final ia = MotorDescargaControlada();
      final clinico = clinicoPrueba(ia: ia);
      final agente = AgenteIa(ia: ia, clinico: clinico);
      final ciclo = agente.arrancar();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(ia.instalaciones, 1);
      expect(ia.humos, 0);
      ia.puedeTerminar.complete();
      await ciclo;
      expect(ia.humos, 0, reason: 'sin documentos no se carga Gemma');
      expect(ia.inferencias, 0);
      expect(ia.lista, isTrue);
      await agente.refrescar();
      expect(agente.estado.fase, FaseAgente.lista);
      expect(agente.estado.modelo, 'Gemma 4 E4B');
    },
  );

  test(
      'un documento adjuntado durante la descarga queda en cola y se analiza al terminar',
      () async {
    final ia = MotorDescargaControlada();
    final clinico = clinicoPrueba(ia: ia);
    final agente = AgenteIa(ia: ia, clinico: clinico);
    final ciclo = agente.arrancar();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await clinico.adjuntar([
      ArchivoAdjunto('informe_1.pdf', Uint8List.fromList([9, 9, 9])),
    ]);
    expect(
      (await clinico.documentos()).single.estado,
      isNot(EstadoAnalisis.analizado),
    );
    ia.puedeTerminar.complete();
    await ciclo;
    await clinico.esperar();
    expect(
      (await clinico.documentos()).single.estado,
      EstadoAnalisis.analizado,
    );
    expect(ia.inferencias, greaterThan(1));
  });

  test('pausar conserva el avance y reanudar no reinicia desde cero', () async {
    final ia = MotorDescargaControlada();
    final agente = AgenteIa(
      ia: ia,
      clinico: clinicoPrueba(ia: ia),
    );
    unawaited(agente.arrancar());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await agente.pausar();
    expect(ia.pausada, isTrue);
    await agente.refrescar();
    expect(agente.estado.fase, FaseAgente.enPausa);
    await agente.reanudar();
    expect(ia.lista, isTrue);
    expect(ia.instalaciones, greaterThanOrEqualTo(1));
  });

  test('abrir y consultar no incrementa inferencias si no hay tarea', () async {
    final ia = MotorIaFalso();
    final clinico = clinicoPrueba(ia: ia);
    final agente = AgenteIa(ia: ia, clinico: clinico);
    await agente.arrancar();
    expect(ia.lecturas, 0);
    await clinico.iniciar();
    await clinico.documentos();
    expect(ia.lecturas, 0);
  });

  test('cancelar el análisis no borra el documento ni el original', () async {
    final repo = RepositorioClinicoMemoria();
    final doc = DocumentoClinico(
      id: 'cancelar-1',
      nombre: 'informe_1.pdf',
      subido: noviembre2026(),
      paginas: 1,
      estado: EstadoAnalisis.pendiente,
    );
    await repo.guardarOriginal(
      doc.id,
      doc.nombre,
      Uint8List.fromList([1, 2, 3, 4]),
    );
    await repo.guardar(doc);
    final clinico = clinicoPrueba(repo: repo);
    await clinico.cancelarAnalisis();
    expect((await clinico.documentos()).single.id, 'cancelar-1');
    expect(await repo.original('cancelar-1'), isNotNull);
  });

  test('el mismo archivo adjuntado dos veces no se analiza otra vez', () async {
    final ia = MotorIaFalso(
      respuestas: [
        '{"tipo":"otro","fecha":null,"resumen":"ok","resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],"recomendaciones":[]}',
      ],
    );
    final clinico = clinicoPrueba(ia: ia);
    final bytes = Uint8List.fromList([7, 7, 7]);
    await clinico.adjuntar([ArchivoAdjunto('informe_1.pdf', bytes)]);
    await clinico.esperar();
    final lecturas = ia.lecturas;
    await clinico.adjuntar([ArchivoAdjunto('informe_1.pdf', bytes)]);
    await clinico.esperar();
    expect((await clinico.documentos()).length, 1);
    expect(ia.lecturas, lecturas);
  });

  test('presupuestos de referencia y telemetría p50/p95', () {
    expect(xiaomi18Pro.nombre, 'Xiaomi 18 Pro');
    expect(xiaomi18Pro.ramGb, 12);
    expect(xiaomiPad6sPro.ramGb, 8);
    expect(xiaomi18Pro.liberacionInactividad, const Duration(seconds: 45));
    final t = TelemetriaIa();
    t.registrar(EtapaIa.inferencia, 10);
    t.registrar(EtapaIa.inferencia, 20);
    t.registrar(EtapaIa.inferencia, 40);
    expect(t.percentil(EtapaIa.inferencia, 0.5), 20);
    expect(t.percentil(EtapaIa.inferencia, 0.95), 40);
  });
}

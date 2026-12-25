import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/estado_agente.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';

import '../apoyo.dart';

/// Motor ya verificado: instalar() termina al instante y el humo se cuenta.
class _MotorVerificado implements MotorAnalisis {
  int instalaciones = 0;
  int humos = 0;
  int inferencias = 0;
  int precargas = 0;
  bool comprobadoAntes = true;

  @override
  Future<InfoIa> info() async => InfoIa(
        humos > 0 || comprobadoAntes ? EstadoIa.lista : EstadoIa.disponible,
        modelo: 'Gemma 4 E4B',
        tamanoGb: 3.66,
        inferencias: inferencias,
      );

  @override
  Stream<int> instalar() async* {
    instalaciones++;
    yield 100;
  }

  @override
  Future<void> precalentar() async {
    if (comprobadoAntes) return;
    humos++;
    inferencias++;
  }

  @override
  Future<void> precargar() async => precargas++;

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
  Future<void> pausarDescarga() async {}

  @override
  Future<void> reanudarDescarga() async {}

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}

void main() {
  test('arrancar no bloquea: el futuro se obtiene al instante', () async {
    final ia = MotorDescargaLenta();
    final agente = AgenteIa(ia: ia, clinico: clinicoPrueba(ia: ia));
    final ciclo = agente.arrancar();
    expect(agente.estado.fase, isNot(FaseAgente.lista));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(ia.instalaciones, 1);
    ia.listo.complete();
    await ciclo;
  });

  test(
    'modelo ya comprobado: un solo humo como máximo y estado Lista',
    () async {
      final ia = _MotorVerificado();
      final clinico = clinicoPrueba(ia: ia);
      final agente = AgenteIa(ia: ia, clinico: clinico);
      await agente.arrancar();
      expect(ia.humos, 0, reason: 'si ya estaba comprobado no se re-infiere');
      expect(ia.inferencias, 0);
      await agente.refrescar();
      expect(agente.estado.fase, FaseAgente.lista);
    },
  );

  test('sin comprobación previa el humo precede a Lista', () async {
    final ia = _MotorVerificado()..comprobadoAntes = false;
    final agente = AgenteIa(ia: ia, clinico: clinicoPrueba(ia: ia));
    await agente.arrancar();
    expect(ia.humos, 1);
    await agente.refrescar();
    expect(agente.estado.fase, FaseAgente.lista);
  });

  test('consultar documentos e info no dispara inferencias', () async {
    final ia = MotorIaFalso();
    final clinico = clinicoPrueba(ia: ia);
    final agente = AgenteIa(ia: ia, clinico: clinico);
    await agente.arrancar();
    await clinico.documentos();
    await clinico.infoIa();
    await clinico.perfil();
    expect(ia.lecturas, 0);
    expect(ia.precalentamientos, 1);
  });
}

class MotorDescargaLenta implements MotorAnalisis {
  int instalaciones = 0;
  final listo = Completer<void>();

  @override
  Future<InfoIa> info() async => InfoIa(
        listo.isCompleted ? EstadoIa.lista : EstadoIa.descargando,
        modelo: 'Gemma 4 E4B',
        progreso: listo.isCompleted ? 100 : 10,
        tamanoGb: 3.66,
      );

  @override
  Stream<int> instalar() async* {
    instalaciones++;
    yield 10;
    await listo.future;
    yield 100;
  }

  @override
  Future<void> precalentar() async {}

  @override
  Future<void> precargar() async {}

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      '{"tipo":"otro","fecha":null,"resumen":"ok","resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],"intolerancias":[],"recomendaciones":[]}';

  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) =>
      leerImagen(Uint8List(0), instruccion);

  @override
  Future<void> pausarDescarga() async {}

  @override
  Future<void> reanudarDescarga() async {}

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}

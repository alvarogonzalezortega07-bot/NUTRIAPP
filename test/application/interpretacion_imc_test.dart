import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/interpretacion_imc.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';

import '../apoyo.dart';

class _Ia implements MotorAnalisis {
  _Ia(this.respuestas);
  final List<String> respuestas;
  bool lista = true;
  final List<String> instrucciones = [];
  @override
  Future<InfoIa> info() async =>
      InfoIa(lista ? EstadoIa.lista : EstadoIa.noInstalada);
  @override
  Stream<int> instalar() => const Stream.empty();
  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      '';
  @override
  Future<void> precalentar() async {}
  @override
  Future<void> precargar() async {}
  @override
  Future<void> pausarDescarga() async {}
  @override
  Future<void> reanudarDescarga() async {}
  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    instrucciones.add(instruccion);
    return respuestas[(instrucciones.length - 1) % respuestas.length];
  }
}

final _doc = DocumentoClinico(
  id: 'd1',
  nombre: 'analitica.pdf',
  subido: DateTime(2026, 11, 1),
  paginas: 2,
  estado: EstadoAnalisis.analizado,
  paginasAnalizadas: 2,
);

PerfilClinico _clinico() => const PerfilClinico(
      documentos: [],
      resultados: [],
      diagnosticos: [],
      medicaciones: [],
      alergenos: {},
      ajustes: {},
      recomendaciones: [],
      sinIdentificar: [],
    );

void main() {
  late RepositorioPerfilMemoria perfiles;
  late ServicioEvolucion evo;
  late _Ia ia;
  late PlanMensual plan;
  var conDocs = true;

  ServicioInterpretacionImc servicio() => ServicioInterpretacionImc(
        ia: ia,
        perfiles: perfiles,
        repositorio: RepositorioInterpretacionImcMemoria(),
        evolucion: evo,
        clinico: () async {
          final c = _clinico();
          return conDocs
              ? PerfilClinico(
                  documentos: [_doc],
                  resultados: c.resultados,
                  diagnosticos: c.diagnosticos,
                  medicaciones: c.medicaciones,
                  alergenos: c.alergenos,
                  ajustes: c.ajustes,
                  recomendaciones: c.recomendaciones,
                  sinIdentificar: c.sinIdentificar,
                )
              : c;
        },
        planVigente: () async => plan,
        reloj: () => DateTime(2026, 12, 5, 10),
      );

  setUp(() async {
    perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba); // 80 kg, 180 cm
    evo = ServicioEvolucion(
      mediciones: RepositorioMedicionesMemoria(),
      perfiles: perfiles,
    );
    ia = _Ia(['Tu IMC es 24,7 (normopeso). Revísalo con un profesional.']);
    conDocs = true;
    plan = (await servicioDietasPrueba(
      perfiles,
      RepositorioPlanesMemoria(),
    ).generar(noviembre2026()))
        .valor!;
  });

  test('Gemma recibe el IMC del motor y no puede cambiarlo', () async {
    final s = servicio();
    final i = await s.analizar();
    expect(i, isNotNull);
    // 80 / 1,8² = 24,691358…
    expect(i!.imc, closeTo(24.691358025, 1e-9));
    expect(ia.instrucciones.single, contains('IMC calculado: 24,7 kg/m²'));
    expect(ia.instrucciones.single, contains('NO lo recalcules'));
    expect(i.fecha, DateTime(2026, 12, 5, 10));
  });

  test(
    'un texto con otro IMC se descarta (reintento estricto y sin guardar)',
    () async {
      ia = _Ia(['Tu IMC es 31,2: obesidad.']);
      final s = servicio();
      expect(await s.analizar(), isNull);
      expect(ia.instrucciones.length, 2);
      expect(ia.instrucciones.last, contains('escribe exactamente 24,7'));
      expect((await s.estado()).interpretacion, isNull);
    },
  );

  test(
      'si cambia el peso, el análisis queda desactualizado (el IMC se recalcula al momento)',
      () async {
    final s = servicio();
    await s.analizar();
    expect((await s.estado()).actualizada, isTrue);
    await evo.anadir(Medicion(fecha: DateTime(2026, 12, 4), pesoKg: 78));
    final e = await s.estado();
    expect(e.actualizada, isFalse);
    // 78 / 3,24 = 24,074074…
    expect(e.imc.resultado!.valor, closeTo(24.074074074, 1e-9));
  });

  test(
    'requisitos: sin informes o sin IA no se analiza, pero el IMC se calcula',
    () async {
      conDocs = false;
      ia.lista = false;
      final s = servicio();
      final e = await s.estado();
      expect(e.imc.calculado, isTrue);
      expect(
        e.faltan,
        containsAll([
          RequisitoInterpretacion.documentos,
          RequisitoInterpretacion.ia,
        ]),
      );
      expect(await s.analizar(), isNull);
      expect(ia.instrucciones, isEmpty);
    },
  );

  test('dos peticiones simultáneas: una sola inferencia', () async {
    final s = servicio();
    final a = s.analizar(), b = s.analizar();
    await Future.wait([a, b]);
    expect(ia.instrucciones.length, 1);
  });

  test('respetaImc tolera el redondeo a un decimal', () {
    expect(respetaImc('IMC de 24,7', 24.6913), isTrue);
    expect(respetaImc('IMC: 24.69', 24.6913), isTrue);
    expect(respetaImc('Tu IMC actual es de 26', 24.6913), isFalse);
    expect(respetaImc('Sin cifras', 24.6913), isTrue);
  });

  test(
    'el plan mensual se calcula en otro isolate con el mismo resultado',
    () async {
      final enLinea = (await servicioDietasPrueba(
        perfiles,
        RepositorioPlanesMemoria(),
      ).generar(noviembre2026()))
          .valor!;
      final aislado = ServicioDietas(
        perfiles: perfiles,
        planes: RepositorioPlanesMemoria(),
        cargarBase: () async => basePrueba,
        ejecutor: (t) => Isolate.run(t),
      );
      final r = await aislado.generar(noviembre2026());
      expect(r.esValido, isTrue);
      expect(r.valor!.comidas.length, enLinea.comidas.length);
      expect(r.valor!.kcalObjetivo, enLinea.kcalObjetivo);
    },
  );
}

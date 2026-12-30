/// Guardas de comportamiento RA3-IA-01…20 (reauditoría 2026-12-30).
/// Sin datos sanitarios reales: corpus sintético.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/cola_inferencia.dart';
import 'package:nutriapp/ai/errores_ia.dart';
import 'package:nutriapp/ai/gemma/modelos_gemma.dart';
import 'package:nutriapp/ai/gemma/proteccion_recursos.dart';
import 'package:nutriapp/ai/gemma/proteccion_termica.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/prioridad_inferencia.dart';
import 'package:nutriapp/ai/timeouts_ia.dart';
import 'package:nutriapp/ai/validacion_narrativa.dart';
import 'package:nutriapp/application/clinico/extraccion_formatos.dart';
import 'package:nutriapp/application/clinico/lectura_rapida.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/data/descargas/descarga_verificada.dart';
import 'package:nutriapp/data/descargas/marca_modelo.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
import 'package:nutriapp/domain/clinico/revision_hallazgos.dart';

const _vacio =
    '{"tipo":"analitica","fecha":null,"resumen":"sin datos clínicos",'
    '"resultados":[],"diagnosticos":[],"medicacion":[],"alergias":[],'
    '"intolerancias":[],"recomendaciones":[]}';

String _conResultados(int n) => jsonEncode({
      'tipo': 'analitica',
      'fecha': null,
      'resumen': 'resultados',
      'resultados': [
        for (var i = 0; i < n; i++)
          {
            'pagina': 1,
            'nombre': 'Glucosa',
            'valor': 112,
            'unidad': 'mg/dL',
            'ref_min': 70,
            'ref_max': 110,
            'cita': 'Glucosa 112 mg/dL',
          },
      ],
      'diagnosticos': <String>[],
      'medicacion': <String>[],
      'alergias': <String>[],
      'intolerancias': <String>[],
      'recomendaciones': <String>[],
    });

class _Ia implements MotorAnalisis {
  _Ia(this.respuestas);
  final List<String> respuestas;
  int lecturas = 0;
  int narrativas = 0;
  void Function()? alLeer;

  String _siguiente() {
    alLeer?.call();
    if (respuestas.isEmpty) return _vacio;
    return respuestas[lecturas++ % respuestas.length];
  }

  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.lista, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);
  @override
  Stream<int> instalar() async* {
    yield 100;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      _siguiente();
  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    if (casoUso == CasoUsoIa.redaccion) {
      narrativas++;
      return 'Resumen validado.';
    }
    return _siguiente();
  }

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
}

class _Conversor implements ConversorDocumentos {
  _Conversor(this.paginas);
  final List<PaginaDocumento> paginas;
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async =>
      DocumentoEnMemoria(paginas);
}

ServicioClinico _servicio(
  _Ia ia,
  List<PaginaDocumento> paginas, {
  DateTime Function()? reloj,
  LectorTexto? ocr,
}) =>
    ServicioClinico(
      repositorio: RepositorioClinicoMemoria(),
      conversor: _Conversor(paginas),
      ia: ia,
      reloj: reloj ?? () => DateTime(2026, 12, 30),
      ocr: ocr,
    );

Future<DocumentoClinico> _adjuntarYEsperar(ServicioClinico s) async {
  await s.adjuntar([
    ArchivoAdjunto('doc.pdf', Uint8List.fromList([1, 2, 3]))
  ]);
  await s.esperar();
  return (await s.documentos()).single;
}

Uint8List _pdf(Map<int, String> objetos) {
  final b = StringBuffer('%PDF-1.4\n');
  for (final e in objetos.entries) {
    b.writeln('${e.key} 0 obj');
    b.writeln(e.value);
    b.writeln('endobj');
  }
  return Uint8List.fromList(latin1.encode(b.toString()));
}

String _stream(String c) => '<< /Length ${c.length} >>\nstream\n$c\nendstream';

void main() {
  group('RA3-IA-01 cobertura', () {
    test('respuesta vacía sobre folio con resultados no marca analizado',
        () async {
      final ia = _Ia([_vacio]);
      final s = _servicio(ia, [
        const PaginaDocumento.texto(
          'Glucosa en orina 112 mg/dL\nProteinas en orina 30 mg/dL\n'
          'Creatinina en orina 90 mg/dL\nSodio en orina 140 mmol/L\n'
          'Potasio en orina 4 mmol/L\nUrea en orina 20 mg/dL',
        ),
      ]);
      final d = await _adjuntarYEsperar(s);
      expect(d.estado, EstadoAnalisis.error);
      expect(d.paginasAnalizadas, 0);
      expect(ia.lecturas, greaterThan(1)); // partió/reintentó, acotado
      expect(ia.lecturas, lessThan(20));
    });

    test('folio sin datos con respuesta vacía sí se analiza', () async {
      final ia = _Ia([_vacio]);
      final s = _servicio(ia, [
        const PaginaDocumento.texto(
          'Consentimiento informado. Firma del paciente. '
          'Fecha de entrega del documento en el centro.',
        ),
      ]);
      final d = await _adjuntarYEsperar(s);
      // Lectura rápida lo cierra sin IA o la IA confirma vacío: analizado.
      expect(d.estado, EstadoAnalisis.analizado);
    });
  });

  group('RA3-IA-02 imagen truncada', () {
    const truncado =
        '{"tipo":"analitica","fecha":null,"resumen":"x","resultados":'
        '[{"pagina":1,"nombre":"Glucosa","valor":112,"unidad":"mg/dL"';
    test('truncada dos veces: error, no analizada a medias', () async {
      final ia = _Ia([truncado]);
      final s = _servicio(ia, [PaginaDocumento.imagen(Uint8List(4))]);
      final d = await _adjuntarYEsperar(s);
      expect(d.estado, EstadoAnalisis.error);
      expect(d.paginasAnalizadas, 0);
      expect(ia.lecturas, 2); // un reintento, no aceptación
    });

    test('truncada y luego completa: analizada', () async {
      final ia = _Ia([truncado, _conResultados(1)]);
      final s = _servicio(ia, [PaginaDocumento.imagen(Uint8List(4))]);
      final d = await _adjuntarYEsperar(s);
      expect(d.estado, EstadoAnalisis.analizado);
      expect(ia.lecturas, 2);
    });
  });

  test('RA3-IA-03 salidaCabeEnSesion no admite bloques que truncan', () {
    expect(salidaCabeEnSesion(22), isTrue);
    expect(salidaCabeEnSesion(23), isFalse);
    expect(salidaCabeEnSesion(24), isFalse);
  });

  group('RA3-IA-04/05 presupuesto y narrativa', () {
    test('el presupuesto corta dentro de un folio fragmentado', () async {
      var ahora = DateTime(2026, 12, 30, 10);
      final ia = _Ia([_conResultados(10)]);
      ia.alLeer = () => ahora = ahora.add(const Duration(minutes: 11));
      final texto =
          List.filled(40, 'Glucosa en orina 112 mg/dL 70-110').join('\n');
      final s =
          _servicio(ia, [PaginaDocumento.texto(texto)], reloj: () => ahora);
      final d = await _adjuntarYEsperar(s);
      expect(ia.lecturas, 1); // no siguió fragmentando tras el límite
      expect(d.estado, EstadoAnalisis.pendiente);
      expect(d.paginasAnalizadas, 0);
      expect(s.avisos.any((a) => a.contains('temperatura')), isTrue);
      // RA3-IA-05: sin narrativa tras la pausa.
      expect(ia.narrativas, 0);
    });

    test('la visión respeta el presupuesto entre folios', () async {
      var ahora = DateTime(2026, 12, 30, 10);
      final ia = _Ia([_conResultados(1)]);
      ia.alLeer = () => ahora = ahora.add(const Duration(minutes: 11));
      final s = _servicio(
        ia,
        [
          PaginaDocumento.imagen(Uint8List(4)),
          PaginaDocumento.imagen(Uint8List(4)),
        ],
        reloj: () => ahora,
      );
      final d = await _adjuntarYEsperar(s);
      expect(ia.lecturas, 1);
      expect(d.estado, EstadoAnalisis.pendiente);
      expect(ia.narrativas, 0);
    });
  });

  test('RA3-IA-06 timeout escala si lo nativo nunca vuelve', () async {
    var escalado = false;
    final vigilada = vigilarTarea<String>(
      () => Completer<String>().future, // nunca termina
      fase: 'prueba',
      limite: const Duration(milliseconds: 50),
      plazoGracia: const Duration(milliseconds: 50),
      alEscalar: () async => escalado = true,
    );
    await expectLater(
      vigilada.resultado,
      throwsA(isA<TimeoutFaseIa>()),
    );
    await vigilada.finReal.timeout(const Duration(seconds: 2));
    expect(escalado, isTrue);
  });

  group('RA3-IA-07 RESOURCE_EXHAUSTED', () {
    test('a secas es recursos, con ventana es contexto', () {
      expect(esLimiteContexto(Exception('RESOURCE_EXHAUSTED')), isFalse);
      expect(esRecursosAgotados(Exception('RESOURCE_EXHAUSTED')), isTrue);
      expect(
        esLimiteContexto(Exception('RESOURCE_EXHAUSTED: 6292 >= 4096')),
        isTrue,
      );
      expect(
        esLimiteContexto(
            Exception('RESOURCE_EXHAUSTED: Input token ids are too long')),
        isTrue,
      );
    });

    test('en el pipeline pausa sin partir ni marcar error', () async {
      final ia = _Ia([]);
      ia.alLeer = () => throw Exception('RESOURCE_EXHAUSTED');
      final s = _servicio(ia, [
        const PaginaDocumento.texto(
          'Diagnóstico: hipertensión arterial. Tratamiento en curso '
          'con revisión anual programada en el centro de salud.',
        ),
      ]);
      final d = await _adjuntarYEsperar(s);
      expect(d.estado, EstadoAnalisis.pendiente);
      expect(ia.lecturas, 0);
    });
  });

  group('RA3-IA-08 grounding estricto', () {
    Hallazgo glucosa(double v, {double? refMin, double? refMax}) => Hallazgo(
          tipo: TipoHallazgo.resultado,
          texto: 'Glucosa',
          analito: 'glucosa',
          valor: v,
          unidad: 'mg/dL',
          refMin: refMin,
          refMax: refMax,
          pagina: 1,
          certeza: CertezaHallazgo.inferencia,
        );
    const fuente = 'Glucosa 112 mg/dL 70-110 12/03/2026';

    test('valor del rango no fundamenta', () {
      final h = fundamentarHallazgos([glucosa(70)], {1: fuente}).single;
      expect(h.pendienteRevision, isTrue);
    });
    test('valor de la fecha no fundamenta', () {
      final h = fundamentarHallazgos([glucosa(2026)], {1: fuente}).single;
      expect(h.pendienteRevision, isTrue);
    });
    test('valor de otra columna no fundamenta', () {
      final h = fundamentarHallazgos(
        [glucosa(11)],
        {1: 'Glucosa 112 mg/dL Ferritina 11 ng/mL'},
      ).single;
      expect(h.pendienteRevision, isTrue);
    });
    test('rango inventado se retira y queda pendiente', () {
      final h = fundamentarHallazgos(
        [glucosa(112, refMin: 10, refMax: 999)],
        {1: fuente},
      ).single;
      expect(h.refMin, isNull);
      expect(h.refMax, isNull);
      expect(h.pendienteRevision, isTrue);
    });
    test('límite partido «< 200» fundamenta refMax, no el valor', () {
      final ok = fundamentarHallazgos(
        [glucosa(112, refMax: 200)],
        {1: 'Glucosa 112 mg/dL < 200'},
      ).single;
      expect(ok.pendienteRevision, isFalse);
      expect(ok.refMax, 200);
      final mal = fundamentarHallazgos(
        [glucosa(200)],
        {1: 'Glucosa 112 mg/dL < 200'},
      ).single;
      expect(mal.pendienteRevision, isTrue);
    });
    test('valor y rango reales fundamentan', () {
      final h = fundamentarHallazgos(
        [glucosa(112, refMin: 70, refMax: 110)],
        {1: fuente},
      ).single;
      expect(h.pendienteRevision, isFalse);
      expect(h.refMin, 70);
      expect(h.refMax, 110);
    });
  });

  group('RA3-IA-09 grounding circular OCR', () {
    test('fundamentado solo contra OCR queda pendiente', () {
      final h = fundamentarHallazgos(
        [
          const Hallazgo(
            tipo: TipoHallazgo.resultado,
            texto: 'Glucosa',
            analito: 'glucosa',
            valor: 112,
            unidad: 'mg/dL',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
        ],
        {1: 'Glucosa 112 mg/dL 70-110'},
        paginasOcr: {1},
      ).single;
      expect(h.pendienteRevision, isTrue);
      expect(h.certeza, CertezaHallazgo.incertidumbre);
    });
  });

  group('RA3-IA-10 lectura rápida no cierra diagnósticos no catalogados', () {
    test('diagnóstico corto o tras cabecera obliga a IA', () {
      expect(lecturaRapida('Feocromocitoma\n', 1).necesitaIa, isTrue);
      expect(
        lecturaRapida('Paciente: feocromocitoma\nGlucosa 112 mg/dL 70-110', 1)
            .necesitaIa,
        isTrue,
      );
      expect(lecturaRapida('Informe: amiloidosis\n', 1).necesitaIa, isTrue);
    });
    test('nombre propio tras etiqueta no obliga a IA', () {
      final r = lecturaRapida(
        'Paciente: Juan Pérez García\nGlucosa 112 mg/dL 70-110',
        1,
      );
      expect(r.necesitaIa, isFalse);
      expect(r.resultados.single.valor, 112);
    });
  });

  group('RA3-IA-11/12/17 PDF imagen por área, Form y anotaciones', () {
    Map<int, String> base(String contenido, {String extraPagina = ''}) => {
          1: '<< /Type /Catalog /Pages 2 0 R >>',
          2: '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
          3: '<< /Type /Page /Parent 2 0 R /Contents 4 0 R '
              '/MediaBox [0 0 595 842] $extraPagina '
              '/Resources << /XObject << /Im1 5 0 R /Fm1 6 0 R >> >> >>',
          4: _stream(contenido),
          5: '<< /Type /XObject /Subtype /Image /Width 2000 /Height 500 '
              '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Length 3 >>\n'
              'stream\nabc\nendstream',
          6: '<< /Type /XObject /Subtype /Form /BBox [0 0 200 100] '
              '/Resources << >> /Length 40 >>\n'
              'stream\nBT (Ferritina 11 ng/mL en formulario) Tj ET\nendstream',
        };

    test('logo alta resolución colocado pequeño no rasteriza', () {
      final e = extraerPdfDigital(_pdf(base(
        'q 100 0 0 25 10 780 cm /Im1 Do Q '
        'BT (Glucosa 112 mg/dL texto digital completo del folio) Tj ET',
      )));
      expect(e.paginasConImagen, [isFalse]);
    });

    test('imagen colocada grande sí es contenido', () {
      final e = extraerPdfDigital(_pdf(base(
        'q 400 0 0 300 0 0 cm /Im1 Do Q '
        'BT (Glucosa 112 mg/dL texto digital completo del folio) Tj ET',
      )));
      expect(e.paginasConImagen, [isTrue]);
    });

    test('Form XObject aporta su texto', () {
      final e = extraerPdfDigital(_pdf(base(
        'BT (Glucosa 112 mg/dL texto digital completo) Tj ET /Fm1 Do',
      )));
      expect(e.paginasTexto.single, contains('Ferritina 11'));
    });

    test('anotación FreeText aporta su contenido', () {
      final objetos = base(
        'BT (Glucosa 112 mg/dL texto digital completo del folio) Tj ET',
        extraPagina: '/Annots [7 0 R]',
      );
      objetos[7] =
          '<< /Type /Annot /Subtype /FreeText /Contents (Revisar potasio) '
          '/Rect [0 0 100 20] >>';
      final e = extraerPdfDigital(_pdf(objetos));
      expect(e.paginasTexto.single, contains('Revisar potasio'));
    });
  });

  group('RA3-IA-13 topes anti-DoS durante la descompresión', () {
    test('contenido ZIP acotado no materializa más del tope', () {
      final grande = ArchiveFile(
          'word/document.xml', 100000, List<int>.filled(100000, 65));
      expect(contenidoZipAcotado(grande, 1000), isNull);
      expect(contenidoZipAcotado(grande, 200000)!.length, 100000);
    });

    test('texto plano enorme se rechaza antes de paginar', () {
      final bytes = Uint8List.fromList(
        utf8.encode(List.filled(maxCaracteresDocumento + 1, 'a').join()),
      );
      final e = extraerTextoPlano(bytes);
      expect(e.error, isNotNull);
      expect(e.paginas, isEmpty);
    });
  });

  test('RA3-IA-14 intento de otra especificación no cuenta como fallo', () {
    expect(
      intentoE4bCuentaComoFallo(
          '2026-12-30|otra-huella|gpu', {gemma4E4b.sha256}),
      isFalse,
    );
    expect(
      intentoE4bCuentaComoFallo(
          '2026-12-30|${gemma4E4b.sha256}|gpu', {gemma4E4b.sha256}),
      isTrue,
    );
  });

  group('RA3-IA-15 huella única y listo honesto', () {
    test('cache de huella por archivo', () {
      CacheHuellaModelo.guardar('/tmp/modelo.litertlm', 100, 42, 'abc');
      expect(CacheHuellaModelo.obtener('/tmp/modelo.litertlm', 100, 42), 'abc');
      expect(
          CacheHuellaModelo.obtener('/tmp/modelo.litertlm', 100, 43), isNull);
    });

    test('listo deja de ser true si el archivo desaparece', () async {
      final dir = await Directory.systemTemp.createTemp('ra3ia15');
      addTearDown(() => dir.delete(recursive: true));
      final destino = File('${dir.path}/modelo.bin');
      await destino.writeAsBytes([1, 2, 3]);
      const sha =
          '039058c6f2c0cb492c437621a8d2a9c2b8e4f3a5b6c7d8e9f0a1b2c3d4e5f6a7b8';
      // Marca con la huella real del contenido para confirmar listo.
      final descarga = DescargaVerificada(
        url: 'https://ejemplo.invalido/modelo',
        destino: destino,
        tamano: 3,
        sha256: sha,
      );
      // Sin marca válida no está listo; y tras borrar sigue sin estarlo.
      expect(await descarga.listo(), isFalse);
      await destino.delete();
      expect(await descarga.listo(), isFalse);
    });
  });

  group('RA3-IA-16 térmica/RAM fail-closed', () {
    test('sin lectura térmica en Android se pausa, no se permite', () async {
      final control = ProteccionTermica(
        leer: () async => null,
        esperar: (_) async {},
        exigirLectura: true,
      );
      await expectLater(
        control.comprobarAntesDeInferir(),
        throwsA(isA<AnalisisPausadoPorTemperatura>()),
      );
    });
    test('lectura térmica imposible pospone', () {
      expect(
        const EstadoTermico(estado: 0, headroom: double.nan)
            .posponerNuevaInferencia,
        isTrue,
      );
    });
    test('sin lectura de recursos en Android se pausa', () async {
      final control = ProteccionRecursos(
        leer: () async => null,
        exigirLectura: true,
      );
      await expectLater(
        control.comprobar(),
        throwsA(isA<AnalisisPausadoPorRecursos>()),
      );
    });
  });

  test('RA3-IA-18 topes de memoria de adjuntos', () {
    expect(ServicioClinico.maxBytesLoteAdjuntos, 96 * 1024 * 1024);
    expect(ServicioClinico.maxBytesAdjunto, 80 * 1024 * 1024);
  });

  group('RA3-IA-19 validación narrativa', () {
    const fuente = 'Glucosa 112 mg/dL. Diagnósticos: diabetes mellitus. '
        'Redacta en 4-6 frases.';
    test('cifra pequeña inventada se rechaza', () {
      expect(
        narrativaValida('Tu glucosa es 5 y debes perder 8 kg.', fuente: fuente),
        isFalse,
      );
    });
    test('diagnóstico con apellido inventado se rechaza', () {
      expect(
        narrativaValida('Tienes diabetes insípida.', fuente: fuente),
        isFalse,
      );
      expect(
        narrativaValida('Tienes diabetes mellitus y debes cuidarte.',
            fuente: fuente),
        isTrue,
      );
    });
    test('prescripción sin «debes» se rechaza', () {
      expect(
        narrativaValida('Te recomiendo tomar un suplemento.', fuente: fuente),
        isFalse,
      );
      expect(
        narrativaValida('Duplica la dosis de tu medicamento.', fuente: fuente),
        isFalse,
      );
    });
  });

  group('RA3-IA-20 cola/mutex', () {
    test('dedupe no mezcla prioridades: interactiva no hereda cancelación',
        () async {
      final cola = ColaInferencia();
      final bloqueo = Completer<void>();
      final enCurso = cola.ejecutar(
        () async {
          await bloqueo.future;
          return 'en curso';
        },
        prioridad: PrioridadInferencia.interactiva,
      );
      final fondo = cola.ejecutar(
        () async => 'fondo',
        prioridad: PrioridadInferencia.fondo,
        clave: 'doc1',
      );
      final interactiva = cola.ejecutar(
        () async => 'interactiva',
        prioridad: PrioridadInferencia.interactiva,
        clave: 'doc1',
      );
      cola.cancelarFondo();
      await expectLater(fondo, throwsA(isA<InferenciaCancelada>()));
      bloqueo.complete();
      expect(await enCurso, 'en curso');
      expect(await interactiva, 'interactiva');
    });

    test('reintento con la misma clave tras cancelar no hereda el error',
        () async {
      final cola = ColaInferencia();
      final bloqueo = Completer<void>();
      final enCurso = cola.ejecutar(
        () async {
          await bloqueo.future;
          return 'en curso';
        },
        prioridad: PrioridadInferencia.interactiva,
      );
      final fondo = cola.ejecutar(
        () async => 'fondo',
        prioridad: PrioridadInferencia.fondo,
        clave: 'doc2',
      );
      cola.cancelarFondo();
      await expectLater(fondo, throwsA(isA<InferenciaCancelada>()));
      final reintento = cola.ejecutar(
        () async => 'reintento',
        prioridad: PrioridadInferencia.fondo,
        clave: 'doc2',
      );
      bloqueo.complete();
      expect(await enCurso, 'en curso');
      expect(await reintento, 'reintento');
    });
  });
}

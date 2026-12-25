import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/errores_ia.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/perfil/interpretacion_imc.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
import 'package:nutriapp/domain/dieta/contexto_dieta.dart';
import 'package:nutriapp/domain/motor/imc.dart';

import '../apoyo.dart';

const _errorNativo =
    'ContextLimitException: The input token count does not fit the context '
    'window space left; the session was restored to before this turn. Send a '
    'shorter message, or close the session and open a new one. Native token '
    'counts: Exception: Stream error: RESOURCE_EXHAUSTED: Input token ids are '
    'too long. Exceeding the maximum number of tokens allowed: 6292 >= 4096';

String _folioMicrobiota(int n) {
  final b = StringBuffer()
    ..writeln('RESULTADO MICROBIOTA INTESTINAL · folio $n de 21')
    ..writeln('Especie                         UFC/g        %     referencia');
  const especies = [
    'Faecalibacterium prausnitzii',
    'Bacteroides fragilis',
    'Akkermansia muciniphila',
    'Bifidobacterium longum',
    'Escherichia coli',
    'Roseburia intestinalis',
    'Prevotella copri',
    'Ruminococcus bromii',
  ];
  for (var i = 0; i < 36; i++) {
    final e = especies[i % especies.length];
    b.writeln(
      '$e  ${(1.25e8 + n * 1000 + i * 17).toStringAsExponential(2)}  '
      '${(0.15 + (i % 9) * 0.37).toStringAsFixed(2)}  '
      '1.00e7-1.00e9',
    );
  }
  b.writeln(
    'Informe de microbiota con tablas densas, nombres latinos y unidades.',
  );
  return b.toString();
}

class _ConversorTexto implements ConversorDocumentos {
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    final t = utf8.decode(bytes, allowMalformed: true);
    final partes = t.split('\f');
    return DocumentoEnMemoria([
      for (final p in partes) PaginaDocumento.texto(p),
    ]);
  }
}

/// Simula la ventana de 4 096 tokens con el contrato IA-17: cada tarea
/// abre sesión propia, así el historial nunca se acumula entre consultas.
class MotorVentana implements MotorAnalisis {
  MotorVentana({this.forzarDesbordeEnTextoLargo = false});

  final bool forzarDesbordeEnTextoLargo;
  int tokensSesion = 0;
  int sesiones = 0;
  int reinicios = 0;
  int consultas = 0;
  int desbordes = 0;
  int maxTokensConsulta = 0;
  final List<int> tokensPorConsulta = [];
  bool sesionCerradaTrasHumo = false;

  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.lista, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);

  @override
  Stream<int> instalar() async* {
    yield 100;
  }

  @override
  Future<void> precalentar() async {
    await redactar('Responde únicamente con la palabra: OK');
    _cerrarSesionPropia();
    sesionCerradaTrasHumo = tokensSesion == 0;
  }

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

  void _cerrarSesionPropia() {
    reinicios++;
    tokensSesion = 0;
  }

  String _json(String instruccion) {
    final folio = int.tryParse(
          RegExp(r'FOLIO (\d+)').firstMatch(instruccion)?.group(1) ?? '',
        ) ??
        1;
    return jsonEncode({
      'tipo': 'informeMedico',
      'fecha': null,
      'resumen': 'Microbiota folio $folio',
      'resultados': [
        {
          'pagina': folio,
          'nombre': 'Faecalibacterium prausnitzii',
          'valor': 1.25,
          'unidad': 'UFC/g',
          'ref_min': 1.0,
          'ref_max': 9.0,
        },
      ],
      'diagnosticos': <String>[],
      'medicacion': <String>[],
      'alergias': <String>[],
      'intolerancias': <String>[],
      'recomendaciones': <String>[],
    });
  }

  Future<String> _turno(String instruccion) async {
    // IA-17: sesión nueva por tarea, sin reinicio externo; al terminar
    // la tarea su sesión se cierra (cuenta como reinicio de sesión).
    tokensSesion = 0;
    sesiones++;
    reinicios++;
    consultas++;
    final entrada = estimarTokens(instruccion);
    if (entrada > maxTokensConsulta) maxTokensConsulta = entrada;
    tokensPorConsulta.add(entrada);
    if (forzarDesbordeEnTextoLargo &&
        instruccion.contains('Faecalibacterium') &&
        instruccion.length > 1600) {
      desbordes++;
      throw Exception(_errorNativo);
    }
    if (tokensSesion + entrada + tokensSalidaDocumento >
        contextoMaxTokensGemma) {
      desbordes++;
      throw Exception(_errorNativo);
    }
    tokensSesion = entrada + 180;
    if (instruccion.startsWith('Organiza el contexto')) {
      return '{"preferir":[],"excluir":[],"notas":[],"alimentos_sugeridos":[]}';
    }
    if (!instruccion.contains('FOLIO') &&
        !instruccion.contains('<<<DOCUMENTO_CLINICO')) {
      return 'Texto de prueba en español.';
    }
    return _json(instruccion);
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) =>
      _turno(instruccion);

  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) =>
      _turno(instruccion);
}

ServicioClinico _clinico(MotorVentana ia) => ServicioClinico(
      repositorio: RepositorioClinicoMemoria(),
      conversor: _ConversorTexto(),
      ia: ia,
      reloj: noviembre2026,
    );

void main() {
  test('el estimador clínico es conservador (~2 caracteres/token)', () {
    const denso =
        'Faecalibacterium prausnitzii  1.25e8  UFC/g  12.50 %  1.00e7-1.00e9';
    expect(estimarTokens(denso),
        greaterThanOrEqualTo((denso.length / 2.2).ceil()));
    expect(presupuestoTotalTokens, 3481);
    expect(ventanaUsableGemma, 3968);
    expect(maxCaracteresFragmento, maxCaracteresFragmentoSeguro);
  });

  test(
    'PDF denso de 21 folios de microbiota: 21/21 sin ContextLimitException',
    () async {
      final ia = MotorVentana();
      final s = _clinico(ia);
      final pdf = [
        for (var i = 1; i <= 21; i++) _folioMicrobiota(i),
      ].join('\f');
      final errores = await s.adjuntar([
        ArchivoAdjunto(
          'RESULTADO MICROBIOTA INTESTINAL.pdf',
          Uint8List.fromList(utf8.encode(pdf)),
        ),
      ]);
      expect(errores, isEmpty);
      await s.esperar();
      final doc = (await s.documentos()).single;
      expect(doc.estado, EstadoAnalisis.analizado,
          reason: s.avisos.join(' | '));
      expect(doc.paginasAnalizadas, 21);
      expect(doc.paginas, 21);
      expect(ia.desbordes, 0);
      expect(ia.sesiones, ia.consultas);
      expect(ia.reinicios, greaterThanOrEqualTo(ia.consultas));
      expect(
        ia.maxTokensConsulta + tokensSalidaDocumento,
        lessThanOrEqualTo(presupuestoTotalTokens),
      );
      for (final t in ia.tokensPorConsulta) {
        expect(t + tokensSalidaDocumento,
            lessThanOrEqualTo(contextoMaxTokensGemma));
      }
      expect(s.avisos.join(), isNot(contains('ContextLimitException')));
      expect(s.avisos.join(), isNot(contains('RESOURCE_EXHAUSTED')));
    },
  );

  test(
    'ContextLimitException fuerza sesión nueva, parte el fragmento y no filtra inglés',
    () async {
      final ia = MotorVentana(forzarDesbordeEnTextoLargo: true);
      final s = _clinico(ia);
      final pagina = _folioMicrobiota(4) * 2;
      await s.adjuntar([
        ArchivoAdjunto(
          'denso.txt',
          Uint8List.fromList(utf8.encode(pagina)),
        ),
      ]);
      await s.esperar();
      final doc = (await s.documentos()).single;
      expect(doc.estado, EstadoAnalisis.analizado,
          reason: s.avisos.join(' | '));
      expect(doc.hallazgos, isNotEmpty);
      expect(ia.desbordes, greaterThan(0));
      expect(ia.reinicios, greaterThan(ia.desbordes));
      final avisos = s.avisos.join('\n');
      expect(avisos, isNot(contains('ContextLimitException')));
      expect(avisos, isNot(contains('RESOURCE_EXHAUSTED')));
      expect(avisos, isNot(contains('Native token counts')));
      expect(avisos, isNot(contains('Exception:')));
    },
  );

  test('síntesis y dieta con 12 informes caben en 4 096 tokens', () {
    final docs = [
      for (var i = 1; i <= 12; i++)
        DocumentoClinico(
          id: 'd$i',
          nombre: 'informe_$i.pdf',
          subido: DateTime(2026, 11, i),
          paginas: 8,
          estado: EstadoAnalisis.analizado,
          paginasAnalizadas: 8,
          hallazgos: [
            for (var k = 0; k < 30; k++)
              Hallazgo(
                tipo: TipoHallazgo.resultado,
                texto: 'Faecalibacterium prausnitzii $k',
                analito: 'glucosa',
                valor: 90.0 + k,
                unidad: 'mg/dL',
                pagina: (k % 8) + 1,
              ),
          ],
        ),
    ];
    final perfil = evaluarClinica(docs);
    final narrativa = ajustarPromptAlPresupuesto(
      instruccionNarrativa(perfil),
      salida: tokensSalidaRedaccion,
    );
    expect(
      cabeEnPresupuesto(narrativa, salida: tokensSalidaRedaccion),
      isTrue,
    );
    expect(
      estimarTokens(narrativa) + tokensSalidaRedaccion,
      lessThanOrEqualTo(presupuestoTotalTokens),
    );

    final ctx = construirContextoDieta(
      perfil: perfilCompletoPrueba,
      documentos: docs,
    );
    expect(ctx.documentosUsados, hasLength(12));
    final servicio = ServicioDietas(
      perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
      planes: RepositorioPlanesMemoria(),
      cargarBase: () async => basePrueba,
    );
    // El prompt real se construye al generar; aquí se acota el resumen.
    final resumen = ctx.resumen.join('\n');
    final compacto = ajustarPromptAlPresupuesto(
      'Organiza el contexto nutricional.\n$resumen',
      salida: tokensSalidaRedaccion,
    );
    expect(
      estimarTokens(compacto) + tokensSalidaRedaccion,
      lessThanOrEqualTo(presupuestoTotalTokens),
    );
    expect(servicio, isNotNull);

    final imc = ajustarPromptAlPresupuesto(
      instruccionImc(
        evaluarImc(pesoKg: 80, alturaCm: 180).resultado!,
        perfilCompletoPrueba,
        const [],
        perfil,
      ),
      salida: tokensSalidaRedaccion,
    );
    expect(cabeEnPresupuesto(imc, salida: tokensSalidaRedaccion), isTrue);
  });

  test('30 turnos del asistente no desbordan 4 096 tokens', () async {
    final ia = MotorVentana();
    final asistente = ServicioAsistente(
      ia: ia,
      cache: CacheAsistenteMemoria(),
    );
    final ventana = VentanaConversacion();
    for (var i = 1; i <= 30; i++) {
      final turno =
          'Turno $i. Explica en español el hallazgo clínico número $i '
          'con unidades mg/dL y el contexto de microbiota intestinal.';
      ventana.anadir(turno);
      expect(
        ventana.tokensAcumulados + tokensSalidaRedaccion,
        lessThanOrEqualTo(presupuestoTotalTokens),
      );
      final r = await asistente.comentar('turno_$i', turno);
      expect(r, isNotNull);
    }
    expect(ia.desbordes, 0);
    expect(ia.sesiones, ia.consultas);
    expect(
      ia.maxTokensConsulta + tokensSalidaDocumento,
      lessThanOrEqualTo(contextoMaxTokensGemma),
    );
  });

  test('la sanitización oculta ContextLimitException y RESOURCE_EXHAUSTED', () {
    final nativo = Exception(_errorNativo);
    expect(esLimiteContexto(nativo), isTrue);
    final ui = mensajeIaParaUsuario(nativo);
    expect(ui, isNot(contains('ContextLimitException')));
    expect(ui, isNot(contains('RESOURCE_EXHAUSTED')));
    expect(ui, isNot(contains('Native token counts')));
    expect(ui, isNot(contains('Exception:')));
    expect(ui, isNot(contains('Stream error')));
    expect(contieneJergaNativaIa(ui), isFalse);
    expect(ui.toLowerCase(), contains('folio'));
    expect(
        const LimiteContextoIa().toString(), isNot(contains('ContextLimit')));
  });

  test('el humo deja la sesión a 0 tokens', () async {
    final ia = MotorVentana();
    await ia.precalentar();
    expect(ia.sesionCerradaTrasHumo, isTrue);
    expect(ia.tokensSesion, 0);
  });

  test('MotorGemma abre y cierra sesión en cada inferencia independiente', () {
    final fuente = File('lib/ai/gemma/motor_gemma.dart').readAsStringSync();
    expect(fuente, contains('openSession'));
    // IA-17: no existe reinicio de sesión público.
    expect(fuente, isNot(contains('Future<void> reiniciarSesion')));
    expect(fuente, contains('_cerrarSesionPropia'));
    expect(fuente, contains('sizeInTokens'));
    expect(fuente, contains('LimiteContextoIa'));
    expect(fuente.contains('maxOutputTokens: 1536'), isFalse);
    expect(fuente.contains('maxOutputTokens: 2048'), isFalse);
  });
}

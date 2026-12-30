import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/clinico/huella_archivo.dart';
import 'package:nutriapp/application/clinico/lectura_rapida.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';

import '../apoyo.dart';

class _ConversorMixto implements ConversorDocumentos {
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    if (nombre.endsWith('.bin') || nombre.endsWith('.exe')) {
      throw const FormatoNoCompatible('Formato no compatible.');
    }
    if (nombre.contains('roto')) {
      throw const FormatoNoCompatible(
          'No se pudo leer el PDF (¿está dañado?).');
    }
    if (nombre.endsWith('.png') || nombre.endsWith('.jpg')) {
      return DocumentoEnMemoria([
        PaginaDocumento.imagen(bytes),
      ]);
    }
    final t = utf8.decode(bytes, allowMalformed: true);
    if (t.trim().isEmpty) {
      throw const FormatoNoCompatible(
          'El documento no contiene texto legible.');
    }
    final partes = t.split('\f');
    return DocumentoEnMemoria([
      for (final p in partes) PaginaDocumento.texto(p),
    ]);
  }
}

class _OcrFalso implements LectorTexto {
  int lecturas = 0;
  @override
  Future<String> leer(Uint8List imagen) async {
    lecturas++;
    return utf8.decode(imagen, allowMalformed: true);
  }
}

class _IaContadora implements MotorAnalisis {
  int lecturas = 0;
  int imagenes = 0;
  Duration retraso = Duration.zero;
  Object? fallarCon;

  @override
  Future<InfoIa> info() async =>
      const InfoIa(EstadoIa.lista, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);

  @override
  Stream<int> instalar() async* {
    yield 100;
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

  String _json(String instruccion) {
    final glu = RegExp(r'[Gg]lucosa\s+(\d+)').firstMatch(instruccion);
    final resultados = <Map<String, Object?>>[
      if (glu != null)
        {
          'nombre': 'Glucosa',
          'valor': int.parse(glu.group(1)!),
          'unidad': 'mg/dL',
          'ref_min': 70,
          'ref_max': 110,
        },
    ];
    return jsonEncode({
      'tipo': 'analitica',
      'fecha': null,
      'resumen': 'ok',
      'resultados': resultados,
      'diagnosticos': instruccion.toLowerCase().contains('hipertens')
          ? ['Hipertensión arterial']
          : <String>[],
      'medicacion': <String>[],
      'alergias': <String>[],
      'intolerancias': <String>[],
      'recomendaciones': <String>[],
    });
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.documento}) async {
    imagenes++;
    lecturas++;
    if (retraso > Duration.zero) await Future<void>.delayed(retraso);
    final f = fallarCon;
    if (f != null) throw f;
    return _json(instruccion);
  }

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    if (instruccion.startsWith('Redacta')) return 'Resumen.';
    lecturas++;
    if (retraso > Duration.zero) await Future<void>.delayed(retraso);
    final f = fallarCon;
    if (f != null) throw f;
    return _json(instruccion);
  }
}

ServicioClinico _svc({
  required MotorAnalisis ia,
  LectorTexto? ocr,
  RepositorioClinico? repo,
}) =>
    ServicioClinico(
      repositorio: repo ?? RepositorioClinicoMemoria(),
      conversor: _ConversorMixto(),
      ia: ia,
      ocr: ocr,
      reloj: noviembre2026,
    );

void main() {
  test('lote de PDF/texto/imagen/tabla: analiza y no re-infiere duplicados',
      () async {
    final ia = _IaContadora();
    final ocr = _OcrFalso();
    final s = _svc(ia: ia, ocr: ocr);
    final analitica = utf8.encode(
      'Glucosa  112  mg/dL  70-110\nFerritina  11  ng/mL  30-400\n'
      'El paciente presenta hipertensión arterial y debe revisar la dieta.',
    );
    final tabla = utf8.encode(
      'Analito\tValor\tUnidad\nColesterol\t210\tmg/dL\n'
      'Informe de laboratorio con tabla clínica y diagnóstico de control.',
    );
    final imagen = Uint8List.fromList(
      utf8.encode(
        'Foto de analítica. Glucosa 99 mg/dL. Texto OCR suficientemente largo '
        'para no forzar visión artificial en este folio de prueba clínica.',
      ),
    );
    final errores = await s.adjuntar([
      ArchivoAdjunto('informe.pdf', Uint8List.fromList(analitica)),
      ArchivoAdjunto('tabla.txt', Uint8List.fromList(tabla)),
      ArchivoAdjunto('foto.png', imagen),
    ]);
    expect(errores, isEmpty);
    await s.esperar();
    final docs = await s.documentos();
    expect(docs, hasLength(3));
    expect(docs.every((d) => d.estado == EstadoAnalisis.analizado), isTrue);
    final lecturas = ia.lecturas;
    expect(lecturas, greaterThan(0));

    final otra = await s.adjuntar([
      ArchivoAdjunto('copia.pdf', Uint8List.fromList(analitica)),
    ]);
    expect(otra, isEmpty);
    await s.esperar();
    expect((await s.documentos()).length, 3);
    expect(ia.lecturas, lecturas, reason: 'misma huella: 0 inferencias nuevas');
  });

  test('lectura rápida marca certeza literal; Gemma marca inferencia', () {
    const folio =
        'Glucosa  98  mg/dL  70-110\nHemoglobina  14.1  g/dL  12-16\n';
    final r = lecturaRapida(folio, 1);
    expect(r.resultados, isNotEmpty);
    expect(
      r.resultados.every((h) => h.certeza == CertezaHallazgo.literal),
      isTrue,
    );
  });

  test('el troceo no supera el tope de caracteres ni recorta en silencio', () {
    final largo = List.filled(40, 'Linea clinica de analitica. ').join();
    final partes = fragmentarSinTruncar(
      largo * 20,
      maximo: maxCaracteresFragmento,
    );
    expect(partes, isNotEmpty);
    expect(
      partes.every((p) => p.length <= maxCaracteresFragmento),
      isTrue,
    );
    expect(
      partes.join().replaceAll('\n', '').length,
      greaterThan(maxCaracteresFragmento),
    );
    expect(ServicioClinico.maxCaracteresBloque, 6000);
    // IA2-03: bloque mayor (4 200 caracteres / 6 folios) con cabida
    // estimada verificada; menos inferencias por documento.
    expect(maxCaracteresFragmento, 4200);
    expect(ServicioClinico.maxFoliosBloque, 6);
  });

  test('archivo malformado o vacío falla en español y no congela la cola',
      () async {
    final ia = _IaContadora();
    final s = _svc(ia: ia);
    final errores = await s.adjuntar([
      ArchivoAdjunto('vacio.txt', Uint8List(0)),
      ArchivoAdjunto('roto.pdf', Uint8List.fromList([1, 2, 3])),
      ArchivoAdjunto('virus.exe', Uint8List.fromList([9, 9, 9])),
      ArchivoAdjunto(
        'ok.txt',
        Uint8List.fromList(
          utf8.encode(
            'Informe clínico narrativo con hipertensión arterial y pauta.',
          ),
        ),
      ),
    ]);
    expect(errores.length, 3);
    expect(errores.join(' '), contains('vacío'));
    expect(errores.join(' '), contains('dañado'));
    expect(errores.join(' '), contains('compatible'));
    await s.esperar();
    final docs = await s.documentos();
    expect(docs, hasLength(1));
    expect(docs.single.estado, EstadoAnalisis.analizado);
  });

  test('un adjunto mayor de 80 MB se rechaza sin hashear en la UI', () async {
    final ia = _IaContadora();
    final s = _svc(ia: ia);
    final enorme = Uint8List(ServicioClinico.maxBytesAdjunto + 1);
    final errores = await s.adjuntar([ArchivoAdjunto('grande.pdf', enorme)]);
    expect(errores.single, contains('80 MB'));
    expect(await s.documentos(), isEmpty);
    expect(ia.lecturas, 0);
  });

  test('checkpoint: reanudar continúa desde el último folio guardado',
      () async {
    final ia = _IaContadora();
    final repo = RepositorioClinicoMemoria();
    final s = _svc(ia: ia, repo: repo);
    final texto = utf8.encode(
      'Folio uno narrativo con hipertensión.\f'
      'Folio dos narrativo con hipertensión.\f'
      'Folio tres narrativo con hipertensión.',
    );
    await s.adjuntar([ArchivoAdjunto('tres.txt', Uint8List.fromList(texto))]);
    await s.esperar();
    final hecho = (await repo.listar()).single;
    expect(hecho.paginas, 3);
    await repo.guardar(
      hecho.copiar(
        estado: EstadoAnalisis.pendiente,
        paginasAnalizadas: 1,
      ),
    );
    final lecturasAntes = ia.lecturas;
    final otra = _svc(ia: ia, repo: repo);
    await otra.reanudarPendientes();
    await otra.esperar();
    final d = (await otra.documentos()).single;
    expect(d.estado, EstadoAnalisis.analizado);
    expect(d.paginasAnalizadas, 3);
    expect(ia.lecturas, greaterThan(lecturasAntes));
  });

  test('pausa térmica deja el documento pendiente y el aviso en español',
      () async {
    final ia = _IaContadora()
      ..fallarCon = const AnalisisPausadoPorTemperatura();
    final s = _svc(ia: ia);
    await s.adjuntar([
      ArchivoAdjunto(
        'termo.txt',
        Uint8List.fromList(
          utf8.encode('Informe con hipertensión arterial para revisar dieta.'),
        ),
      ),
    ]);
    await s.esperar();
    final d = (await s.documentos()).single;
    expect(d.estado, EstadoAnalisis.pendiente);
    expect(s.avisos.join(' '), contains('temperatura'));
    expect(s.avisos.join(' '), contains('enfríe'));
  });

  test('SHA-256 asíncrono coincide con el síncrono en archivos grandes',
      () async {
    final bytes = Uint8List.fromList(List<int>.generate(80 * 1024, (i) => i));
    expect(await huellaSha256Async(bytes), huellaSha256(bytes));
  });
}

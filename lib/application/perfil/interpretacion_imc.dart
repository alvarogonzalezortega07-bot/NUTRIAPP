import 'dart:async';
import 'dart:convert';

import 'package:cryptography/dart.dart';

import '../../ai/motor_analisis.dart';
import '../../ai/presupuesto_tokens.dart';
import '../../ai/validacion_narrativa.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/clinico/pipeline_documental.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/imc.dart';
import '../../domain/perfil/perfil.dart';
import '../evolucion/servicio_evolucion.dart';
import 'repositorio_perfil.dart';

/// Interpretación contextual del IMC redactada por Gemma (local).
///
/// La IA EXPLICA el IMC que calcula el motor (peso / altura²); nunca lo
/// calcula ni lo cambia. Cada análisis guarda la «huella» de los datos con
/// que se hizo: si después cambian el peso, la altura, las mediciones o los
/// informes, el análisis queda marcado como desactualizado.
class InterpretacionImc {
  const InterpretacionImc({
    required this.texto,
    required this.fecha,
    required this.huella,
    required this.imc,
  });

  final String texto;
  final DateTime fecha;
  final String huella;

  /// IMC (calculado por el motor) que se le dio a la IA.
  final double imc;

  Map<String, Object?> aJson() => {
        'texto': texto,
        'fecha': fecha.toIso8601String(),
        'huella': huella,
        'imc': imc,
      };

  static InterpretacionImc? deJson(Map<String, Object?>? j) {
    if (j == null || j['texto'] is! String || j['fecha'] is! String) {
      return null;
    }
    final fecha = DateTime.tryParse(j['fecha']! as String);
    if (fecha == null) return null;
    return InterpretacionImc(
      texto: j['texto']! as String,
      fecha: fecha,
      huella: (j['huella'] as String?) ?? '',
      imc: (j['imc'] as num?)?.toDouble() ?? 0,
    );
  }
}

abstract interface class RepositorioInterpretacionImc {
  Future<InterpretacionImc?> cargar();
  Future<void> guardar(InterpretacionImc i);
}

class RepositorioInterpretacionImcMemoria
    implements RepositorioInterpretacionImc {
  InterpretacionImc? _i;
  @override
  Future<InterpretacionImc?> cargar() async => _i;
  @override
  Future<void> guardar(InterpretacionImc i) async => _i = i;
}

/// Qué impide (aún) el análisis contextual. El IMC se muestra igualmente.
enum RequisitoInterpretacion {
  datos('Completa peso y altura para calcular el IMC.'),
  documentos('Adjunta tus informes en INFORMES CLÍNICOS.'),
  dieta('Genera la dieta del mes en DIETA ACTUAL.'),
  ia('Gemma aún se está preparando en el dispositivo (sin bloquear la app).');

  const RequisitoInterpretacion(this.mensaje);
  final String mensaje;
}

class EstadoInterpretacion {
  const EstadoInterpretacion({
    required this.imc,
    required this.interpretacion,
    required this.actualizada,
    required this.faltan,
  });

  /// IMC canónico del motor (o el motivo por el que no se calcula).
  final EvaluacionImc imc;
  final InterpretacionImc? interpretacion;

  /// La interpretación corresponde a los datos actuales.
  final bool actualizada;
  final List<RequisitoInterpretacion> faltan;
  bool get puedeAnalizar => faltan.isEmpty;
}

class ServicioInterpretacionImc {
  ServicioInterpretacionImc({
    required this.ia,
    required this.perfiles,
    required this.repositorio,
    this.evolucion,
    this.clinico,
    this.planVigente,
    this.reloj = DateTime.now,
  });

  final MotorAnalisis ia;
  final RepositorioPerfil perfiles;
  final RepositorioInterpretacionImc repositorio;
  final ServicioEvolucion? evolucion;
  final Future<PerfilClinico?> Function()? clinico;
  final Future<PlanMensual?> Function()? planVigente;
  final DateTime Function() reloj;

  Future<InterpretacionImc?>? _enCurso;

  /// Hay un análisis de Gemma en marcha.
  bool get analizando => _enCurso != null;

  Future<(PerfilNutricional?, List<Medicion>, PerfilClinico?)> _datos() async {
    final p = await perfiles.cargar();
    final m = await evolucion?.listar() ?? const <Medicion>[];
    final pc = await _clinicoSeguro();
    return (p, List.of(m)..sort((a, b) => a.fecha.compareTo(b.fecha)), pc);
  }

  Future<PerfilClinico?> _clinicoSeguro() async {
    try {
      return await clinico?.call();
    } on Object {
      return null;
    }
  }

  /// Huella de los datos que intervienen en el análisis.
  /// IA-50: huella con valores, diagnósticos, medicación, todas las
  /// mediciones y modelo+prompt. Reanalizar invalida el texto antiguo.
  static String huellaDe(
    PerfilNutricional? p,
    List<Medicion> m,
    PerfilClinico? pc, {
    String modelo = '',
  }) {
    final partes = [
      modelo,
      p?.pesoKg,
      p?.alturaCm,
      p?.edad,
      p?.sexo?.name,
      p?.objetivo?.name,
      p?.masaLibreGrasaKg,
      for (final x in m)
        '${x.fecha.toIso8601String()}:${x.pesoKg}:${x.grasaPct}:${x.masaMuscularKg}',
      for (final r in pc?.resultados ?? const [])
        '${r.analito.clave}:${r.valor}:${r.nivel.name}',
      ...?pc?.diagnosticos,
      ...?pc?.medicaciones,
      for (final DocumentoClinico d
          in pc?.documentos ?? const <DocumentoClinico>[])
        '${d.id}:${d.paginasAnalizadas}:${d.estado.name}:${d.huellaArchivo}',
    ].join('|');
    // IA-25: huella fuerte SHA-256 con versión de prompt/modelo de
    // validación; sustituye al FNV-1a de 32 bits. Las interpretaciones
    // guardadas con la huella antigua quedan marcadas desactualizadas.
    return const DartSha256()
        .hashSync(utf8.encode('ia50-2026.12.1|imc|$partes'))
        .bytes
        .map((x) => x.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<EstadoInterpretacion> estado() async {
    final (p, m, pc) = await _datos();
    final imc = evaluarImc(pesoKg: p?.pesoKg, alturaCm: p?.alturaCm);
    final previa = await repositorio.cargar();
    final faltan = <RequisitoInterpretacion>[
      if (!imc.calculado) RequisitoInterpretacion.datos,
      if (pc == null || pc.vacio) RequisitoInterpretacion.documentos,
      if (await planVigente?.call() == null) RequisitoInterpretacion.dieta,
      if (!(await _iaLista())) RequisitoInterpretacion.ia,
    ];
    String modelo = '';
    try {
      modelo = (await ia.info()).modelo;
    } on Object {
      // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
    }
    return EstadoInterpretacion(
      imc: imc,
      interpretacion: previa,
      actualizada:
          previa != null && previa.huella == huellaDe(p, m, pc, modelo: modelo),
      faltan: faltan,
    );
  }

  Future<bool> _iaLista() async {
    try {
      return (await ia.info()).listaParaInferir;
    } on Object {
      return false;
    }
  }

  /// Pide a Gemma la interpretación con los datos actuales. Si ya hay una en
  /// marcha devuelve la misma (sin inferencias duplicadas). Devuelve null si
  /// faltan requisitos o la IA no responde de forma válida.
  Future<InterpretacionImc?> analizar() =>
      _enCurso ??= _analizar().whenComplete(() => _enCurso = null);

  Future<InterpretacionImc?> _analizar() async {
    final e = await estado();
    final r = e.imc.resultado;
    if (!e.puedeAnalizar || r == null) return null;
    final (p, m, pc) = await _datos();
    for (var intento = 0; intento < 2; intento++) {
      try {
        final instruccion = instruccionImc(
          r,
          p,
          m,
          pc,
          estricta: intento > 0,
        );
        final acotada = ajustarPromptAlPresupuesto(
          instruccion,
          salida: CasoUsoIa.redaccion.tokensSalida,
        );
        final texto = (await ia.redactar(
          acotada,
          casoUso: CasoUsoIa.redaccion,
        ))
            .trim();
        // IA-25/IA2-17: grounding contra el prompt realmente enviado.
        if (texto.isNotEmpty &&
            respetaImc(texto, r.valor) &&
            narrativaValida(texto, fuente: acotada)) {
          String modelo = '';
          try {
            modelo = (await ia.info()).modelo;
          } on Object {
            // QA-07: fallo tolerado a propósito (best-effort, ver contexto).
          }
          final i = InterpretacionImc(
            texto: texto,
            fecha: reloj(),
            huella: huellaDe(p, m, pc, modelo: modelo),
            imc: r.valor,
          );
          await repositorio.guardar(i);
          return i;
        }
      } on Object {
        // Timeout, pausa térmica o respuesta ilegible: se reintenta una vez
        // y, si sigue fallando, no se presenta como certeza.
      }
    }
    return null;
  }
}

/// Comprueba que la IA no cite un IMC distinto del calculado (tolerancia de
/// redondeo a un decimal). Si lo hace, se descarta su texto.
bool respetaImc(String texto, double imc) {
  final patron = RegExp(
    r'IMC[^0-9\n]{0,24}(\d{1,2}(?:[.,]\d+)?)',
    caseSensitive: false,
  );
  for (final c in patron.allMatches(texto)) {
    final v = double.tryParse(c.group(1)!.replaceAll(',', '.'));
    if (v != null && (v - imc).abs() > 0.051) return false;
  }
  return true;
}

String _n(double v, [int d = 1]) => v.toStringAsFixed(d).replaceAll('.', ',');

/// Instrucción para Gemma: datos ya validados y el IMC FIJO del motor.
String instruccionImc(
  ResultadoImc r,
  PerfilNutricional? p,
  List<Medicion> m,
  PerfilClinico? pc, {
  bool estricta = false,
}) {
  final b = StringBuffer()
    ..writeln(
      'Eres un asistente de nutrición. Explica en español, en 5–7 frases claras, '
      'qué significa este IMC para esta persona según su contexto. El IMC YA ESTÁ '
      'CALCULADO por la aplicación (peso/altura², OMS): NO lo recalcules, NO lo '
      'cambies y NO inventes datos. Señala sus limitaciones (no distingue músculo y '
      'grasa), los datos que falten y, si citas un informe, indica su nombre y página. '
      'No diagnostiques ni des dosis de medicamentos; termina recordando revisarlo con '
      'un profesional sanitario.',
    )
    ..writeln(
      'IMC calculado: ${_n(r.valor)} kg/m² (${r.categoria.etiqueta}), con peso '
      '${_n(r.pesoKg)} kg y altura ${_n(r.alturaCm, 0)} cm.',
    );
  if (estricta) {
    b.writeln(
      'IMPORTANTE: si mencionas el IMC, escribe exactamente ${_n(r.valor)}.',
    );
  }
  if (p?.edad != null) b.writeln('Edad: ${p!.edad} años.');
  if (p?.sexo != null) b.writeln('Sexo: ${p!.sexo!.name}.');
  if (p?.objetivo != null) b.writeln('Objetivo: ${p!.objetivo!.etiqueta}.');
  if (p?.masaLibreGrasaKg != null) {
    b.writeln('Masa libre de grasa: ${_n(p!.masaLibreGrasaKg!)} kg.');
  }
  if (m.isNotEmpty) {
    final u = m.last;
    b.writeln(
      'Mediciones: ${m.length}; la última del ${u.fecha.day}/${u.fecha.month}/${u.fecha.year}'
      ' (${u.origen}).',
    );
    if (m.length >= 2) {
      final d = u.pesoKg - m.first.pesoKg;
      b.writeln(
        'Tendencia de peso desde la primera medición: ${d >= 0 ? '+' : ''}${_n(d)} kg.',
      );
    }
    if (u.grasaPct != null) {
      b.writeln(
        'Grasa corporal (estimación de báscula): ${_n(u.grasaPct!)} %.',
      );
    }
    if (u.masaMuscularKg != null) {
      b.writeln('Masa muscular (estimación): ${_n(u.masaMuscularKg!)} kg.');
    }
  } else {
    b.writeln('Sin historial de mediciones.');
  }
  if (pc != null && !pc.vacio) {
    b.writeln('Resultados clínicos validados por el motor:');
    for (final x in pc.resultados.take(12)) {
      b.writeln(
        '- ${x.analito.nombre}: ${x.mensaje} (${x.nivel.etiqueta}; ${x.documento}, pág. ${x.pagina})',
      );
    }
    if (pc.diagnosticos.isNotEmpty) {
      b.writeln(
        envolverHallazgosNoConfiables('Diagnósticos', pc.diagnosticos),
      );
    }
    if (pc.medicaciones.isNotEmpty) {
      b.writeln(
        envolverHallazgosNoConfiables('Medicación', pc.medicaciones),
      );
    }
  }
  return b.toString();
}

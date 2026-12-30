/// Instantánea versionada del contexto para generar una dieta (IA-04).
/// Dart puro: procedencia de cada dato, sin Flutter ni IA.
library;

import 'dart:convert';

import '../alimentos/alimento.dart';
import '../clinico/documento_clinico.dart';
import '../clinico/evaluacion_clinica.dart';
import '../clinico/revision_hallazgos.dart';
import '../evolucion/medicion.dart';
import '../perfil/perfil.dart';
import 'sha256.dart';

const versionContextoDieta = 1;

class DatoConProcedencia {
  const DatoConProcedencia({
    required this.clave,
    required this.valor,
    required this.origen,
    this.documento,
    this.pagina,
  });

  final String clave;
  final String valor;
  final String origen;
  final String? documento;
  final int? pagina;

  Map<String, Object?> aJson() => {
        'clave': clave,
        'valor': valor,
        'origen': origen,
        if (documento != null) 'documento': documento,
        if (pagina != null) 'pagina': pagina,
      };
}

class ContextoDieta {
  const ContextoDieta({
    required this.version,
    required this.huella,
    required this.datos,
    required this.informesPendientes,
    required this.revisionesPendientes,
    required this.documentosUsados,
  });

  final int version;
  final String huella;
  final List<DatoConProcedencia> datos;
  final List<String> informesPendientes;
  final List<String> revisionesPendientes;
  final List<String> documentosUsados;

  bool get listoParaGenerar =>
      informesPendientes.isEmpty && revisionesPendientes.isEmpty;

  List<String> get resumen => [
        for (final d in datos) '${d.clave}: ${d.valor} (${d.origen})',
      ];
}

/// Serialización canónica (ARQ-19): claves de mapa ordenadas, textos
/// con escape JSON y números con su valor completo. Los conjuntos se
/// ordenan antes de llegar aquí; las listas conservan su orden (es
/// parte del dato). Un número no finito se marca de forma explícita y
/// distinta (NaN != Infinity) en vez de contaminar la huella.
String _canonico(Object? valor) {
  if (valor == null) return 'null';
  if (valor is bool) return valor ? 'true' : 'false';
  if (valor is int) return '$valor';
  if (valor is double) {
    if (valor.isNaN) return '"#NaN"';
    if (valor == double.infinity) return '"#Infinity"';
    if (valor == double.negativeInfinity) return '"#-Infinity"';
    // -0.0 y 0.0 son el mismo dato clínico.
    return '${valor == 0 ? 0.0 : valor}';
  }
  if (valor is String) return jsonEncode(valor);
  if (valor is List) return '[${valor.map(_canonico).join(',')}]';
  if (valor is Map) {
    final claves = [for (final k in valor.keys) '$k']..sort();
    final entradas = claves.map(
      (k) => '${jsonEncode(k)}:${_canonico(valor[k])}',
    );
    return '{${entradas.join(',')}}';
  }
  return jsonEncode('$valor');
}

List<String> _ordenados(Iterable<String> valores) =>
    List<String>.of(valores)..sort();

/// Huella estable del contexto (ARQ-19): SHA-256 de la serialización
/// canónica ordenada con los valores completos (perfil, perfil clínico
/// entero, evolución, TODAS las mediciones con todos sus campos y los
/// documentos analizados con sus hallazgos). Antes era
/// `String.hashCode` (inestable entre ejecuciones/versiones), con el
/// orden de los conjuntos sin fijar y solo el número de mediciones:
/// cambiar un valor sin cambiar el recuento no marcaba la dieta como
/// desactualizada. Compatibilidad: la huella nueva difiere de la
/// antigua, así que un plan guardado se marcará desactualizado una
/// sola vez tras actualizar; es el comportamiento buscado.
String huellaContextoDieta({
  required PerfilNutricional perfil,
  required PerfilClinico clinico,
  ResumenEvolucion? evolucion,
  List<Medicion> mediciones = const [],
  List<DocumentoClinico> documentos = const [],
}) {
  final medicionesOrdenadas = [
    for (final m in mediciones) m.aJson(),
  ]..sort((a, b) => _canonico(a).compareTo(_canonico(b)));
  final documentosOrdenados = [
    for (final d in documentos)
      if (d.estado == EstadoAnalisis.analizado && !d.excluidoPorUsuario)
        {
          'id': d.id,
          'nombre': d.nombre,
          'tipo': d.tipo.name,
          'fecha': d.fecha?.toIso8601String(),
          'paginas': d.paginas,
          'huella_archivo': d.huellaArchivo,
          'hallazgos': [
            for (final h in d.hallazgos) h.aJson(),
          ]..sort((a, b) => _canonico(a).compareTo(_canonico(b))),
        },
  ]..sort((a, b) => _canonico(a).compareTo(_canonico(b)));
  final resultados = [
    for (final r in clinico.resultados)
      {
        'analito': r.analito.clave,
        'valor': r.valor,
        'nivel': r.nivel.name,
        'documento': r.documento,
        'documento_id': r.documentoId,
        'pagina': r.pagina,
        'fecha': r.fecha?.toIso8601String(),
        'ref_min': r.refMin,
        'ref_max': r.refMax,
        'fuente': r.fuente,
      },
  ]..sort((a, b) => _canonico(a).compareTo(_canonico(b)));
  final canonico = _canonico({
    'huella_v': 2,
    'perfil': perfil.aJson(),
    'clinico': {
      'alergenos': _ordenados(clinico.alergenos.map((a) => a.name)),
      'diagnosticos': _ordenados(clinico.diagnosticos),
      'medicaciones': _ordenados(clinico.medicaciones),
      'resultados': resultados,
      'ajustes': {
        for (final e in clinico.ajustes.entries)
          e.key.name: _ordenados(e.value),
      },
      'recomendaciones': _ordenados(clinico.recomendaciones),
      'sin_identificar': [
        for (final h in clinico.sinIdentificar) h.aJson(),
      ]..sort((a, b) => _canonico(a).compareTo(_canonico(b))),
    },
    'evolucion': evolucion == null
        ? null
        : {
            'actual': evolucion.actual.aJson(),
            'inicial': evolucion.inicial.aJson(),
            'cambio_kg': evolucion.cambioKg,
            'cambio_pct': evolucion.cambioPct,
            'ritmo_kg_semana': evolucion.ritmoKgSemana,
            'imc': evolucion.imc,
          },
    'mediciones': medicionesOrdenadas,
    'documentos': documentosOrdenados,
    // ARQ-20: excluir/reincluir un documento cambia la huella.
    'documentos_excluidos': _ordenados([
      for (final d in documentos)
        if (d.excluidoPorUsuario) d.id,
    ]),
  });
  return sha256Hex(utf8.encode(canonico));
}

ContextoDieta construirContextoDieta({
  required PerfilNutricional perfil,
  required List<DocumentoClinico> documentos,
  ResumenEvolucion? evolucion,
  List<Medicion> mediciones = const [],
}) {
  // ARQ-20: un documento excluido por el usuario no bloquea la
  // dieta para siempre ni genera revisiones pendientes.
  final activos = [
    for (final d in documentos)
      if (!d.excluidoPorUsuario) d,
  ];
  final pendientes = [
    for (final d in activos)
      if (d.estado != EstadoAnalisis.analizado) d.nombre,
  ];
  final revisiones = [
    for (final h in hallazgosPendientesRevision(activos))
      '${h.documento ?? 'informe'} · folio ${h.pagina}: ${h.texto}'
          '${h.motivoRevision == null ? '' : ' — ${h.motivoRevision}'}',
  ];
  final clinico =
      evaluarClinica(documentos, paraDieta: true, sexo: perfil.sexo);
  final datos = <DatoConProcedencia>[
    if (perfil.objetivo != null)
      DatoConProcedencia(
        clave: 'objetivo',
        valor: perfil.objetivo!.etiqueta,
        origen: 'perfil',
      ),
    DatoConProcedencia(
      clave: 'actividad',
      valor: perfil.actividad.etiqueta,
      origen: 'perfil',
    ),
    DatoConProcedencia(
      clave: 'deporte',
      valor: perfil.tipoEntrenamiento?.etiqueta ?? 'no indicado',
      origen: 'perfil',
    ),
    DatoConProcedencia(
      clave: 'sesiones',
      valor: '${perfil.sesionesSemana}/semana',
      origen: 'perfil',
    ),
    DatoConProcedencia(
      clave: 'comidas',
      valor: '${perfil.numeroComidas}',
      origen: 'perfil',
    ),
    if (perfil.pesoKg != null)
      DatoConProcedencia(
        clave: 'peso',
        valor: '${perfil.pesoKg} kg',
        origen: 'perfil',
      ),
    if (perfil.alturaCm != null)
      DatoConProcedencia(
        clave: 'altura',
        valor: '${perfil.alturaCm} cm',
        origen: 'perfil',
      ),
    if (perfil.embarazo)
      const DatoConProcedencia(
        clave: 'embarazo',
        valor: 'sí (sin déficit ni ayuno, RA-10)',
        origen: 'perfil',
      ),
    if (perfil.lactancia)
      const DatoConProcedencia(
        clave: 'lactancia',
        valor: 'sí (sin déficit ni ayuno, RA-10)',
        origen: 'perfil',
      ),
    for (final a in perfil.alergias)
      DatoConProcedencia(clave: 'alergia', valor: a.etiqueta, origen: 'perfil'),
    for (final a in perfil.intolerancias)
      DatoConProcedencia(
        clave: 'intolerancia',
        valor: a.etiqueta,
        origen: 'perfil',
      ),
    for (final i in perfil.instrucciones)
      DatoConProcedencia(
        clave: i.tipo.etiqueta,
        valor: i.texto,
        origen: 'perfil',
      ),
    for (final r in clinico.resultados)
      DatoConProcedencia(
        clave: r.analito.clave,
        valor: '${r.valor} ${r.analito.unidad}',
        origen: 'informe',
        documento: r.documento,
        pagina: r.pagina,
      ),
    for (final d in clinico.diagnosticos)
      DatoConProcedencia(clave: 'diagnostico', valor: d, origen: 'informe'),
    // RA-11: la medicación entra en el contexto (antes solo en la
    // huella): Gemma organiza preferencias conociéndola y el motor
    // añade sus avisos conservadores en aplicarClinica.
    for (final m in clinico.medicaciones)
      DatoConProcedencia(clave: 'medicacion', valor: m, origen: 'informe'),
    for (final a in clinico.alergenos.difference(perfil.alergenosExcluidos))
      DatoConProcedencia(
        clave: 'alergeno_informe',
        valor: a.etiqueta,
        origen: 'informe',
      ),
    if (evolucion != null)
      DatoConProcedencia(
        clave: 'evolucion',
        valor:
            'peso ${evolucion.actual.pesoKg} kg, cambio ${evolucion.cambioKg.toStringAsFixed(1)} kg',
        origen: 'evolucion',
      ),
    for (final m in mediciones.take(8))
      DatoConProcedencia(
        clave: 'medicion',
        valor: '${m.fecha.toIso8601String()} ${m.pesoKg} kg',
        origen: m.origen,
      ),
  ];
  return ContextoDieta(
    version: versionContextoDieta,
    huella: huellaContextoDieta(
      perfil: perfil,
      clinico: clinico,
      evolucion: evolucion,
      mediciones: mediciones,
      documentos: documentos,
    ),
    datos: datos,
    informesPendientes: pendientes,
    revisionesPendientes: revisiones,
    documentosUsados: [
      for (final d in activos)
        if (d.estado == EstadoAnalisis.analizado) d.nombre,
    ],
  );
}

/// Esquema estricto que Gemma puede devolver al organizar el contexto.
class PropuestaIaDieta {
  const PropuestaIaDieta({
    this.preferir = const [],
    this.excluir = const [],
    this.notas = const [],
    this.alimentosSugeridos = const [],
  });

  final List<String> preferir;
  final List<String> excluir;
  final List<String> notas;
  final List<String> alimentosSugeridos;
}

class ValidacionPropuestaIa {
  const ValidacionPropuestaIa({
    required this.preferirIds,
    required this.excluirIds,
    required this.rechazos,
  });

  final Set<String> preferirIds;
  final Set<String> excluirIds;
  final List<String> rechazos;
}

/// Valida la propuesta de Gemma contra la base USDA y las exclusiones.
/// Nunca acepta cantidades, kcal ni macros de la IA.
ValidacionPropuestaIa validarPropuestaIaDieta({
  required PropuestaIaDieta propuesta,
  required BaseAlimentos base,
  required Set<Alergeno> alergenosExcluidos,
  required Set<String> exclusionesMotor,
}) {
  final rechazos = <String>[];
  final preferir = <String>{};
  final excluir = <String>{...exclusionesMotor};

  Alimento? porNombreOId(String t) {
    final directo = base.porId(t);
    if (directo != null) return directo;
    final n = t.toLowerCase();
    for (final a in base.alimentos) {
      if (a.nombre.toLowerCase() == n || a.id == n) return a;
    }
    return null;
  }

  for (final t in propuesta.excluir) {
    final a = porNombreOId(t);
    if (a == null) {
      rechazos.add('Exclusión no reconocida en la base USDA: $t');
      continue;
    }
    excluir.add(a.id);
  }
  for (final t in [...propuesta.preferir, ...propuesta.alimentosSugeridos]) {
    final a = porNombreOId(t);
    if (a == null) {
      rechazos.add('Alimento no presente en los 326 USDA: $t');
      continue;
    }
    if (a.alergenos.intersection(alergenosExcluidos).isNotEmpty) {
      rechazos.add('${a.nombre} contiene un alérgeno excluido.');
      continue;
    }
    if (excluir.contains(a.id)) continue;
    preferir.add(a.id);
  }
  return ValidacionPropuestaIa(
    preferirIds: preferir,
    excluirIds: excluir,
    rechazos: rechazos,
  );
}

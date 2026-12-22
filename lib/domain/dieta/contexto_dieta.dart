/// Instantánea versionada del contexto para generar una dieta (IA-04).
/// Dart puro: procedencia de cada dato, sin Flutter ni IA.
library;

import '../alimentos/alimento.dart';
import '../clinico/documento_clinico.dart';
import '../clinico/evaluacion_clinica.dart';
import '../clinico/revision_hallazgos.dart';
import '../evolucion/medicion.dart';
import '../perfil/perfil.dart';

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

/// Huella estable del contexto (perfil + informes usables + última medición).
String huellaContextoDieta({
  required PerfilNutricional perfil,
  required PerfilClinico clinico,
  ResumenEvolucion? evolucion,
  List<Medicion> mediciones = const [],
  List<DocumentoClinico> documentos = const [],
}) {
  final docs = [
    for (final d in documentos)
      if (d.estado == EstadoAnalisis.analizado) '${d.id}:${d.nombre}',
  ]..sort();
  final b = StringBuffer()
    ..write(perfil.aJson())
    ..write('|')
    ..write(clinico.alergenos.map((a) => a.name).toList()..sort())
    ..write('|')
    ..write(clinico.diagnosticos.join(';'))
    ..write('|')
    ..write(
      clinico.resultados.map((r) => '${r.analito.clave}:${r.valor}').join(','),
    )
    ..write('|')
    ..write(evolucion?.actual.pesoKg)
    ..write('|')
    ..write(mediciones.length)
    ..write('|')
    ..write(docs.join(','));
  return b.toString().hashCode.toRadixString(16);
}

ContextoDieta construirContextoDieta({
  required PerfilNutricional perfil,
  required List<DocumentoClinico> documentos,
  ResumenEvolucion? evolucion,
  List<Medicion> mediciones = const [],
}) {
  final pendientes = [
    for (final d in documentos)
      if (d.estado != EstadoAnalisis.analizado) d.nombre,
  ];
  final revisiones = [
    for (final h in hallazgosPendientesRevision(documentos))
      '${h.documento ?? 'informe'} · folio ${h.pagina}: ${h.texto}'
          '${h.motivoRevision == null ? '' : ' — ${h.motivoRevision}'}',
  ];
  final clinico = evaluarClinica(documentos, paraDieta: true);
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
      for (final d in documentos)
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

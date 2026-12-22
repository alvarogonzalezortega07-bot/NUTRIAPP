import '../../domain/alimentos/valoracion.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/suplementacion/suplementos.dart';
import 'servicio_asistente.dart';

String _n(double v, [int d = 1]) => v.toStringAsFixed(d).replaceAll('.', ',');

/// DIETA ACTUAL: por qué este plan encaja contigo.
(String, String) comentarioDieta(PlanMensual p) {
  final datos = [
    'Plan de ${p.mes}/${p.anio}, versión ${p.version}: ${p.kcalObjetivo} kcal/día, '
        '${p.comidas.length} comidas.',
    'Reparto: proteína ${p.pctProteina} %, grasa ${p.pctGrasa} %, hidratos ${p.pctCarbohidratos} %.',
    if (p.alergenosExcluidos.isNotEmpty)
      'Sin: ${p.alergenosExcluidos.map((a) => a.etiqueta).join(', ')}.',
    if (p.personalizacion.isNotEmpty)
      'Ajustes por sus informes clínicos: ${p.personalizacion.join(' ')}',
  ].join('\n');
  return (
    'dieta_${huella(datos)}',
    'Explica brevemente a la persona por qué este plan de dieta mediterránea es '
        'adecuado para ella y da un consejo práctico para seguirlo. $reglasComentario\n\n$datos',
  );
}

/// SUPLEMENTACIÓN: resumen de la evaluación del mes.
(String, String) comentarioSuplementos(List<Evaluacion> ev) {
  final datos = [
    for (final e in ev)
      '- ${e.ficha.nombre}: ${e.estado.etiqueta}. ${e.motivo}',
  ].join('\n');
  return (
    'supl_${huella(datos)}',
    'Resume en lenguaje sencillo qué suplementos convendría comentar con un '
        'profesional y cuáles no hacen falta, según esta evaluación. Recuerda que '
        'NUTRIAPP no prescribe. $reglasComentario\n\n$datos',
  );
}

/// EVOLUCIÓN: lectura de la tendencia.
(String, String) comentarioEvolucion(ResumenEvolucion r) {
  final datos = [
    'Peso inicial ${_n(r.inicial.pesoKg)} kg; actual ${_n(r.actual.pesoKg)} kg '
        '(${r.cambioKg >= 0 ? '+' : ''}${_n(r.cambioKg)} kg, ${_n(r.cambioPct)} %).',
    if (r.ritmoKgSemana != null) 'Ritmo: ${_n(r.ritmoKgSemana!, 2)} kg/semana.',
    if (r.imc != null) 'IMC: ${_n(r.imc!)}.',
    if (r.cinturaAltura != null)
      'Índice cintura/altura: ${_n(r.cinturaAltura!, 2)}.',
    ...r.avisos,
  ].join('\n');
  return (
    'evol_${huella(datos)}',
    'Comenta la evolución de la persona y anímala con un consejo realista. '
        '$reglasComentario\n\n$datos',
  );
}

/// ANALIZADOR DE ALIMENTOS: explicación de la valoración.
(String, String) comentarioAlimento(String nombre, ValoracionSalud v) {
  final datos = [
    'Alimento: $nombre.',
    v.resumen,
    for (final m in v.motivos) '${m.positivo ? '+' : '−'} ${m.texto}',
  ].join('\n');
  return (
    'alim_${huella(datos)}',
    'Explica a la persona si le conviene este alimento y cómo encajarlo en una '
        'dieta mediterránea. $reglasComentario\n\n$datos',
  );
}

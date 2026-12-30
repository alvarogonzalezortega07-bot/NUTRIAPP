/// Motor clínico-nutricional: convierte lo que la IA extrajo de los
/// documentos en una valoración verificable y en ajustes concretos del
/// generador de dietas. Umbrales con fuente citada; la valoración médica
/// corresponde siempre al profesional.
library;

import 'dart:math' as math;

import '../alimentos/alimento.dart';
import '../dieta/generador.dart';
import '../motor/modelos.dart';
import 'alergenos_texto.dart';
import 'analitos.dart';
import 'documento_clinico.dart';
import 'pipeline_documental.dart';
import 'revision_hallazgos.dart';

enum Nivel {
  normal('En rango'),

  /// RA-08: sin rango de referencia ni umbral de guía no se valora.
  /// Nunca «En rango» (verde) sin referencia: un potasio de 6,5 sin
  /// rango se veía normal y no generaba aviso.
  sinValorar('Sin valorar'),
  atencion('A vigilar'),
  alerta('Fuera de rango');

  const Nivel(this.etiqueta);
  final String etiqueta;
}

/// Ajustes que el motor aplica a la dieta a partir de los datos clínicos.
enum AjusteDietetico {
  limitarAzucares(
    'Menos azúcares libres',
    'Se excluyen los alimentos altos en azúcares (> 22,5 g/100 g, criterio FSA).',
  ),
  reforzarFibra(
    'Más fibra',
    'Se prioriza la fibra de legumbres, verduras y cereales integrales.',
  ),
  limitarGrasaSaturada(
    'Menos grasa saturada',
    'Se excluyen los alimentos altos en grasa saturada (> 5 g/100 g, criterio FSA); la OMS recomienda < 10 % de la energía.',
  ),
  limitarSodio(
    'Menos sal',
    'Se excluyen los alimentos altos en sal (> 1,5 g/100 g, criterio FSA); objetivo < 2 g de sodio al día (OMS).',
  ),
  limitarPurinas(
    'Menos purinas',
    'Se excluyen vísceras, marisco, anchoas y sardinas, ricos en purinas (ACR 2020: limitar purinas y alcohol).',
  ),
  proteinaRenal(
    'Proteína ajustada al riñón',
    'Proteína limitada a 0,8 g/kg/día y sodio < 2 g/día (KDIGO 2024, ERC G3–G5).',
  ),
  omega3(
    'Pescado azul',
    'Se prioriza el pescado azul en el plan por su omega 3 (la base no trae EPA/DHA: se prioriza por tipo de alimento).',
  ),
  reforzarHierro(
    'Más hierro',
    'Se priorizan legumbres, carnes y verduras de hoja con vitamina C.',
  ),
  reforzarVitaminaD(
    'Más vitamina D',
    'Se priorizan pescado azul y huevo; valorar con tu médico.',
  ),
  reforzarB12(
    'Más vitamina B12',
    'Se priorizan alimentos de origen animal; valorar con tu médico.',
  ),
  // RA3-ARQ-08: potasio/fósforo altos avisaban pero no cambiaban la
  // dieta; ahora excluyen los alimentos muy ricos en ellos.
  limitarPotasio(
    'Menos potasio',
    'Se excluyen los alimentos muy ricos en potasio (> 600 mg/100 g) por tu potasio en sangre; coméntalo con tu médico.',
  ),
  limitarFosforo(
    'Menos fósforo',
    'Se excluyen los alimentos muy ricos en fósforo (> 300 mg/100 g) por tu fósforo en sangre; coméntalo con tu médico.',
  );

  const AjusteDietetico(this.etiqueta, this.detalle);
  final String etiqueta;
  final String detalle;
}

class ResultadoEvaluado {
  const ResultadoEvaluado({
    required this.analito,
    required this.valor,
    required this.nivel,
    required this.mensaje,
    required this.documento,
    required this.pagina,
    this.fecha,
    this.refMin,
    this.refMax,
    this.fuente,
    this.documentoId,
  });

  /// Documento de origen (para revisar o descartar el dato).
  final String? documentoId;

  final Analito analito;

  /// Valor en la unidad del analito (ya convertido por el motor).
  final double valor;
  final Nivel nivel;
  final String mensaje;
  final String documento;
  final int pagina;
  final DateTime? fecha;
  final double? refMin;
  final double? refMax;
  final String? fuente;

  /// Posición 0–1 del valor dentro del rango (para la barra visual).
  double? get posicion {
    final a = refMin, b = refMax;
    if (a == null || b == null || b <= a) return null;
    return ((valor - a) / (b - a)).clamp(-0.25, 1.25) / 1.5 + 0.25 / 1.5;
  }
}

/// Valoración clínica conjunta de todos los documentos.
class PerfilClinico {
  const PerfilClinico({
    required this.documentos,
    required this.resultados,
    required this.diagnosticos,
    required this.medicaciones,
    required this.alergenos,
    required this.ajustes,
    required this.recomendaciones,
    required this.sinIdentificar,
    this.alergiasSinResolver = const [],
    this.embarazoDetectado = false,
    this.lactanciaDetectada = false,
    this.dialisisDetectada = false,
  });

  final List<DocumentoClinico> documentos;

  /// Último valor de cada analito.
  final List<ResultadoEvaluado> resultados;
  final List<String> diagnosticos;
  final List<String> medicaciones;
  final Set<Alergeno> alergenos;
  final Map<AjusteDietetico, List<String>> ajustes;
  final List<String> recomendaciones;

  /// Resultados que la IA leyó pero el motor no puede validar (analito o
  /// unidad no reconocidos): se muestran, no influyen en la dieta.
  final List<Hallazgo> sinIdentificar;

  /// RA-01: alergias/intolerancias vigentes que no se resuelven a un
  /// alérgeno UE. Bloquean generar y sustituir hasta resolverlas.
  final List<String> alergiasSinResolver;

  /// RA-10: embarazo/lactancia detectados en los informes (aunque el
  /// perfil no lo declare): neutralizan déficit y ayuno.
  final bool embarazoDetectado;
  final bool lactanciaDetectada;

  /// RA-07: diálisis mencionada en los informes: no se aplica el
  /// límite proteico renal 0,8 g/kg sin confirmación profesional.
  final bool dialisisDetectada;

  bool get vacio => documentos.isEmpty;
  int get enRango => resultados.where((r) => r.nivel == Nivel.normal).length;
  int get aVigilar => resultados
      .where((r) => r.nivel == Nivel.atencion || r.nivel == Nivel.alerta)
      .length;
  int get sinValorar =>
      resultados.where((r) => r.nivel == Nivel.sinValorar).length;
}

const _ada = 'ADA, Standards of Care in Diabetes 2026';
const _atp = 'NCEP ATP III (NIH)';
const _oms = 'OMS 2020, ferritina';
const _iom = 'IOM 2011, vitamina D';
const _kdigo = 'KDIGO 2024, enfermedad renal crónica';
const _urato = 'ACR 2020, gota (saturación del urato 6,8 mg/dL)';

String _n(double v) {
  final d = v >= 100 ? 0 : (v >= 10 ? 1 : 2);
  var s = v.toStringAsFixed(d);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s.replaceAll('.', ',');
}

/// Nivel por el rango del propio laboratorio.
Nivel? _porRango(double v, double? min, double? max) {
  if (min == null && max == null) return null;
  if (min != null && v < min) return Nivel.atencion;
  if (max != null && v > max) return Nivel.atencion;
  return Nivel.normal;
}

/// RA-08: valores críticos absolutos de los analitos sin umbral de
/// guía propio en el motor (dependían solo del rango del
/// laboratorio). Devuelve alerta/atención o null si el valor no es
/// crítico por sí mismo (entonces manda el rango, o «sin valorar»).
/// Umbrales conservadores de uso clínico habitual; el mensaje
/// siempre remite al profesional, no diagnostica.
(Nivel, String, String?, Set<AjusteDietetico>)? _criticoAbsoluto(
  String clave,
  double v,
  String txt,
) {
  switch (clave) {
    case 'potasio':
      if (v >= 6.0) {
        return (
          Nivel.alerta,
          '$txt: potasio muy alto (≥ 6,0 mmol/L): requiere '
              'valoración médica urgente.',
          null,
          {AjusteDietetico.limitarPotasio},
        );
      }
      if (v > 5.5) {
        return (
          Nivel.atencion,
          '$txt: potasio alto (> 5,5 mmol/L). Coméntalo con tu médico.',
          null,
          {AjusteDietetico.limitarPotasio},
        );
      }
      if (v <= 2.8) {
        return (
          Nivel.alerta,
          '$txt: potasio muy bajo (≤ 2,8 mmol/L): requiere '
              'valoración médica urgente.',
          null,
          {},
        );
      }
      if (v < 3.5) {
        return (
          Nivel.atencion,
          '$txt: potasio bajo (< 3,5 mmol/L). Coméntalo con tu médico.',
          null,
          {},
        );
      }
    case 'sodio':
      if (v >= 155 || v <= 120) {
        return (
          Nivel.alerta,
          '$txt: sodio en rango crítico (≤ 120 o ≥ 155 mmol/L): '
              'requiere valoración médica urgente.',
          null,
          {},
        );
      }
      if (v > 145 || v < 130) {
        return (
          Nivel.atencion,
          '$txt: sodio fuera del intervalo habitual (130–145 '
              'mmol/L). Coméntalo con tu médico.',
          null,
          {},
        );
      }
    case 'creatinina':
      if (v >= 3.0) {
        return (
          Nivel.alerta,
          '$txt: creatinina muy elevada (≥ 3,0 mg/dL): posible '
              'deterioro renal importante. Requiere valoración médica.',
          null,
          {
            AjusteDietetico.proteinaRenal,
            AjusteDietetico.limitarSodio,
            AjusteDietetico.limitarPotasio,
            AjusteDietetico.limitarFosforo,
          },
        );
      }
      if (v > 1.5) {
        return (
          Nivel.atencion,
          '$txt: creatinina elevada (> 1,5 mg/dL). Coméntalo con '
              'tu médico; sin filtrado glomerular no se aplica el '
              'límite proteico renal, pero sí se limita el sodio.',
          null,
          {AjusteDietetico.limitarSodio},
        );
      }
    case 'hemoglobina':
      if (v < 7) {
        return (
          Nivel.alerta,
          '$txt: hemoglobina muy baja (< 7 g/dL, anemia grave): '
              'requiere valoración médica urgente.',
          null,
          {},
        );
      }
      if (v < 10) {
        return (
          Nivel.atencion,
          '$txt: hemoglobina baja (< 10 g/dL, anemia). Coméntalo '
              'con tu médico; no se asume ferropenia sin ferritina.',
          null,
          {},
        );
      }
      if (v >= 20) {
        return (
          Nivel.alerta,
          '$txt: hemoglobina muy alta (≥ 20 g/dL): requiere '
              'valoración médica.',
          null,
          {},
        );
      }
      if (v > 18.5) {
        return (
          Nivel.atencion,
          '$txt: hemoglobina alta (> 18,5 g/dL). Coméntalo con tu médico.',
          null,
          {},
        );
      }
    case 'fosforo':
      // RA3-ARQ-08: intervalo habitual 2,5–4,5 mg/dL en adultos.
      if (v >= 6.0) {
        return (
          Nivel.alerta,
          '$txt: fósforo muy alto (≥ 6,0 mg/dL): requiere '
              'valoración médica, sobre todo con enfermedad renal.',
          null,
          {AjusteDietetico.limitarFosforo},
        );
      }
      if (v > 4.5) {
        return (
          Nivel.atencion,
          '$txt: fósforo alto (> 4,5 mg/dL). Coméntalo con tu médico.',
          null,
          {AjusteDietetico.limitarFosforo},
        );
      }
      if (v < 1.5) {
        return (
          Nivel.alerta,
          '$txt: fósforo muy bajo (< 1,5 mg/dL): requiere '
              'valoración médica.',
          null,
          {},
        );
      }
      if (v < 2.5) {
        return (
          Nivel.atencion,
          '$txt: fósforo bajo (< 2,5 mg/dL). Coméntalo con tu médico.',
          null,
          {},
        );
      }
    case 'tsh':
      if (v > 50) {
        return (
          Nivel.alerta,
          '$txt: TSH muy elevada (> 50 µUI/mL): posible '
              'hipotiroidismo importante. Requiere valoración médica.',
          null,
          {},
        );
      }
      if (v > 10 || v < 0.1) {
        return (
          Nivel.atencion,
          '$txt: TSH fuera del intervalo habitual. Coméntalo con '
              'tu médico.',
          null,
          {},
        );
      }
    case 'vitamina_b12':
      if (v < 100) {
        return (
          Nivel.alerta,
          '$txt: vitamina B12 muy baja (< 100 pg/mL, deficiencia '
              'probable). Requiere valoración médica.',
          null,
          {AjusteDietetico.reforzarB12},
        );
      }
      if (v < 150) {
        return (
          Nivel.atencion,
          '$txt: vitamina B12 baja (< 150 pg/mL). Coméntalo con '
              'tu médico.',
          null,
          {AjusteDietetico.reforzarB12},
        );
      }
      if (v > 2000) {
        return (
          Nivel.atencion,
          '$txt: vitamina B12 muy alta (> 2.000 pg/mL). Coméntalo '
              'con tu médico.',
          null,
          {},
        );
      }
  }
  return null;
}

/// Evalúa un valor con umbrales de guías cuando existen; si no, con el
/// rango de referencia del laboratorio. [sexo] aplica los umbrales
/// que dependen de él (ARQ-21: HDL < 40 H / < 50 M); sin sexo se
/// declara el rango en vez de asumir hombre. Los valores bajos
/// también se valoran (antes glucosa/HbA1c bajas eran «normal») y el
/// mensaje dice la dirección real (antes un LDL bajo era «por
/// encima del rango»).
(Nivel, String, String?, Set<AjusteDietetico>) evaluarValor(
  Analito a,
  double v,
  double? min,
  double? max, {
  Sexo? sexo,
}) {
  final u = a.unidad;
  final txt = '${_n(v)} $u';
  // RA-08: un valor no finito nunca es «normal».
  if (!v.isFinite) {
    return (
      Nivel.sinValorar,
      'Valor no válido (no finito): no se puede valorar.',
      null,
      {},
    );
  }
  final lab = _porRango(v, min, max);
  // RA-08: umbrales absolutos de seguridad para los analitos que
  // dependen del rango del laboratorio. Un valor crítico es alerta
  // aunque falte el rango (o aunque el rango impreso lo diera por
  // bueno); sin rango y sin umbral crítico, «sin valorar», jamás
  // «en rango».
  final critico = _criticoAbsoluto(a.clave, v, txt);
  if (critico != null) return critico;
  switch (a.clave) {
    case 'glucosa':
      if (v >= 126) {
        return (
          Nivel.alerta,
          '$txt: si fue en ayunas, en el rango de diabetes (≥ 126); sin ayuno demostrado no diagnostica. Requiere confirmación médica.',
          _ada,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
        );
      }
      if (v >= 100) {
        return (
          Nivel.atencion,
          '$txt: si fue en ayunas, glucosa alterada (100–125); si no, puede ser normal tras comer.',
          _ada,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
        );
      }
      if (v < 54) {
        return (
          Nivel.alerta,
          '$txt: hipoglucemia grave (< 54). Requiere atención médica.',
          _ada,
          {},
        );
      }
      if (v < 70) {
        return (
          Nivel.atencion,
          '$txt: baja (< 70, hipoglucemia). Coméntalo con tu médico; '
              'no se limita el azúcar por este valor.',
          _ada,
          {},
        );
      }
      return (Nivel.normal, '$txt: normal en ayunas (70–99).', _ada, {});
    case 'hba1c':
      if (v >= 6.5) {
        return (
          Nivel.alerta,
          '$txt: en el rango de diabetes (≥ 6,5 %). Requiere confirmación médica.',
          _ada,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
        );
      }
      if (v >= 5.7) {
        return (
          Nivel.atencion,
          '$txt: rango de prediabetes (5,7–6,4 %).',
          _ada,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
        );
      }
      if (v < 4.0) {
        return (
          Nivel.atencion,
          '$txt: inusualmente baja (< 4,0 %): puede indicar '
              'hipoglucemias o error de medición. Coméntalo con tu médico.',
          _ada,
          {},
        );
      }
      return (Nivel.normal, '$txt: normal (4,0–5,6 %).', _ada, {});
    case 'trigliceridos':
      if (v >= 500) {
        return (
          Nivel.alerta,
          '$txt: muy altos (≥ 500).',
          _atp,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.omega3},
        );
      }
      if (v >= 150) {
        return (
          Nivel.atencion,
          '$txt: elevados (≥ 150).',
          _atp,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.omega3},
        );
      }
      return (Nivel.normal, '$txt: normales (< 150).', _atp, {});
    case 'ldl':
      // RA3-ARQ-08: un rango de laboratorio ancho (p. ej. 0–200) no
      // convierte un LDL de 190 en «normal» ni sin ajuste: el umbral
      // de guía manda por arriba.
      if (v >= 160) {
        return (
          Nivel.alerta,
          '$txt: alto (≥ 160).',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
        );
      }
      if (v >= 130 && lab == Nivel.normal) {
        return (
          Nivel.atencion,
          '$txt: límite alto (130–159), aunque el rango del '
              'laboratorio lo dé por bueno.',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
        );
      }
      if (lab != null) {
        if (lab == Nivel.normal) {
          return (
            Nivel.normal,
            '$txt: dentro del rango del laboratorio.',
            null,
            {},
          );
        }
        final bajo = min != null && v < min;
        return (
          Nivel.atencion,
          bajo
              ? '$txt: por debajo del rango del laboratorio.'
              : '$txt: por encima del rango del laboratorio.',
          null,
          bajo
              ? {}
              : {
                  AjusteDietetico.limitarGrasaSaturada,
                  AjusteDietetico.reforzarFibra,
                },
        );
      }
      if (v < 50) {
        return (
          Nivel.atencion,
          '$txt: muy bajo (< 50). Coméntalo con tu médico.',
          _atp,
          {},
        );
      }
      if (v >= 160) {
        return (
          Nivel.alerta,
          '$txt: alto (≥ 160).',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
        );
      }
      if (v >= 130) {
        return (
          Nivel.atencion,
          '$txt: límite alto (130–159).',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
        );
      }
      return (Nivel.normal, '$txt: < 130.', _atp, {});
    case 'colesterol_total':
      // RA3-ARQ-08: igual que LDL, el umbral de guía manda por
      // arriba sobre un rango de laboratorio ancho.
      if (v >= 240) {
        return (
          Nivel.alerta,
          '$txt: alto (≥ 240).',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada},
        );
      }
      if (v >= 200 && lab == Nivel.normal) {
        return (
          Nivel.atencion,
          '$txt: límite alto (200–239), aunque el rango del '
              'laboratorio lo dé por bueno.',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada},
        );
      }
      if (lab != null) {
        if (lab == Nivel.normal) {
          return (
            Nivel.normal,
            '$txt: dentro del rango del laboratorio.',
            null,
            {},
          );
        }
        final bajo = min != null && v < min;
        return (
          Nivel.atencion,
          bajo
              ? '$txt: por debajo del rango del laboratorio.'
              : '$txt: por encima del rango del laboratorio.',
          null,
          bajo ? {} : {AjusteDietetico.limitarGrasaSaturada},
        );
      }
      if (v < 120) {
        return (
          Nivel.atencion,
          '$txt: bajo (< 120). Coméntalo con tu médico.',
          _atp,
          {},
        );
      }
      if (v >= 240) {
        return (
          Nivel.alerta,
          '$txt: alto (≥ 240).',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada},
        );
      }
      if (v >= 200) {
        return (
          Nivel.atencion,
          '$txt: límite alto (200–239).',
          _atp,
          {AjusteDietetico.limitarGrasaSaturada},
        );
      }
      return (Nivel.normal, '$txt: deseable (< 200).', _atp, {});
    case 'hdl':
      // ARQ-21: umbral ATP III < 40 en hombres y < 50 en mujeres.
      final umbral = sexo == Sexo.mujer ? 50 : 40;
      if (v < umbral) {
        return (
          Nivel.atencion,
          sexo == null && v >= 40
              ? '$txt: bajo si eres mujer (umbral 50); en hombres el '
                  'umbral es 40. Indica tu sexo en PERFIL.'
              : '$txt: bajo (< $umbral).',
          _atp,
          {AjusteDietetico.omega3},
        );
      }
      if (sexo == null && v < 50) {
        return (
          Nivel.atencion,
          '$txt: bajo si eres mujer (umbral 50); en hombres el '
              'umbral es 40. Indica tu sexo en PERFIL.',
          _atp,
          {AjusteDietetico.omega3},
        );
      }
      return (Nivel.normal, '$txt: ≥ $umbral.', _atp, {});
    case 'ferritina':
      if (v < 15) {
        return (
          Nivel.alerta,
          '$txt: compatible con ferropenia en adultos (< 15 µg/L).',
          _oms,
          {AjusteDietetico.reforzarHierro},
        );
      }
      if (lab == Nivel.atencion && min != null && v < min) {
        return (
          Nivel.atencion,
          '$txt: por debajo del rango del laboratorio.',
          null,
          {AjusteDietetico.reforzarHierro},
        );
      }
      if (lab == Nivel.atencion) {
        return (
          Nivel.atencion,
          '$txt: por encima del rango del laboratorio. Consulta a tu médico.',
          null,
          {},
        );
      }
      if (lab == null && v > 300) {
        return (
          Nivel.atencion,
          '$txt: elevada sin rango de referencia (> 300 µg/L): '
              'puede indicar inflamación o sobrecarga de hierro. '
              'Coméntalo con tu médico.',
          _oms,
          {},
        );
      }
      if (lab == null) {
        return (
          Nivel.sinValorar,
          '$txt: sin déficit de hierro (< 15 µg/L lo indicaría), '
              'pero sin rango de referencia no se valora el resto.',
          _oms,
          {},
        );
      }
      return (Nivel.normal, '$txt: sin déficit de hierro.', _oms, {});
    case 'vitamina_d':
      if (v < 12) {
        return (
          Nivel.alerta,
          '$txt: riesgo de deficiencia (< 12 ng/mL).',
          _iom,
          {AjusteDietetico.reforzarVitaminaD},
        );
      }
      if (v < 20) {
        return (
          Nivel.atencion,
          '$txt: posible insuficiencia (12–20 ng/mL).',
          _iom,
          {AjusteDietetico.reforzarVitaminaD},
        );
      }
      if (v > 50) {
        return (
          Nivel.atencion,
          '$txt: elevada (> 50 ng/mL): no conviene suplementar sin control.',
          _iom,
          {},
        );
      }
      return (Nivel.normal, '$txt: suficiente (≥ 20 ng/mL).', _iom, {});
    case 'vitamina_b12':
      if (lab == Nivel.atencion && min != null && v < min) {
        return (
          Nivel.atencion,
          '$txt: por debajo del rango del laboratorio.',
          null,
          {AjusteDietetico.reforzarB12},
        );
      }
      if (lab == Nivel.atencion) {
        return (
          Nivel.atencion,
          '$txt: por encima del rango del laboratorio. '
              'Coméntalo con tu médico.',
          null,
          {},
        );
      }
      if (lab == Nivel.normal) {
        return (
          Nivel.normal,
          '$txt: dentro del rango del laboratorio.',
          null,
          {},
        );
      }
      break; // sin rango: cae a «sin valorar» (RA-08)
    case 'acido_urico':
      if (v > 6.8) {
        return (
          Nivel.atencion,
          '$txt: por encima del límite de saturación del urato (6,8).',
          _urato,
          {AjusteDietetico.limitarPurinas},
        );
      }
      if (v < 2) {
        return (
          Nivel.atencion,
          '$txt: bajo (< 2). Coméntalo con tu médico.',
          _urato,
          {},
        );
      }
      return (Nivel.normal, '$txt: ≤ 6,8.', _urato, {});
    case 'filtrado_glomerular':
      if (v < 15) {
        // RA-07: G5. En diálisis las necesidades proteicas suelen
        // ser MAYORES: no se aplica el 0,8 g/kg sin confirmación
        // profesional. Solo se limita el sodio y se avisa.
        return (
          Nivel.alerta,
          '${_n(v)} mL/min/1,73 m²: filtrado < 15 (categoría G5). '
              'No se aplica el límite proteico renal sin confirmación '
              'profesional (en diálisis la proteína necesaria suele '
              'ser mayor). Coméntalo con tu nefrólogo.',
          _kdigo,
          {AjusteDietetico.limitarSodio},
        );
      }
      if (v < 60) {
        final estadio = v >= 45 ? 'G3a' : (v >= 30 ? 'G3b' : 'G4');
        return (
          Nivel.alerta,
          '${_n(v)} mL/min/1,73 m²: filtrado < 60 (categoría '
              '$estadio). Ajuste renal provisional: la enfermedad '
              'renal crónica exige confirmación (valor repetido '
              '≥ 3 meses) y descartar lesión aguda o diálisis.',
          _kdigo,
          {AjusteDietetico.proteinaRenal, AjusteDietetico.limitarSodio},
        );
      }
      if (v > 120) {
        return (
          Nivel.atencion,
          '${_n(v)} mL/min/1,73 m²: muy alto (> 120): posible '
              'hiperfiltración o error de estimación. Coméntalo con '
              'tu médico.',
          _kdigo,
          {},
        );
      }
      return (Nivel.normal, '${_n(v)} mL/min/1,73 m²: ≥ 60.', _kdigo, {});
  }
  if (lab == null) {
    // RA-08: sin rango = sin valorar, nunca normal.
    return (
      Nivel.sinValorar,
      '$txt: sin rango de referencia en el documento: no se puede '
          'valorar. No equivale a un valor normal; coméntalo con tu '
          'médico si tienes dudas.',
      null,
      {},
    );
  }
  return lab == Nivel.normal
      ? (Nivel.normal, '$txt: dentro del rango del laboratorio.', null, {})
      : (
          Nivel.atencion,
          '$txt: fuera del rango del laboratorio. Coméntalo con tu médico.',
          null,
          {},
        );
}

/// Palabras clave de diagnósticos con repercusión dietética.
const _diagnosticos = <String, (Set<AjusteDietetico>, Alergeno?)>{
  'hipertension': ({AjusteDietetico.limitarSodio}, null),
  'diabetes': (
    {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
    null,
  ),
  'prediabetes': (
    {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
    null,
  ),
  'resistencia a la insulina': (
    {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
    null,
  ),
  'hipercolesterolemia': (
    {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
    null,
  ),
  'dislipemia': (
    {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
    null,
  ),
  'dislipidemia': (
    {AjusteDietetico.limitarGrasaSaturada, AjusteDietetico.reforzarFibra},
    null,
  ),
  'hipertrigliceridemia': (
    {AjusteDietetico.limitarAzucares, AjusteDietetico.omega3},
    null,
  ),
  'gota': ({AjusteDietetico.limitarPurinas}, null),
  'hiperuricemia': ({AjusteDietetico.limitarPurinas}, null),
  'enfermedad renal': (
    {AjusteDietetico.proteinaRenal, AjusteDietetico.limitarSodio},
    null,
  ),
  'insuficiencia renal': (
    {AjusteDietetico.proteinaRenal, AjusteDietetico.limitarSodio},
    null,
  ),
  'ferropenia': ({AjusteDietetico.reforzarHierro}, null),
  'anemia ferropenica': ({AjusteDietetico.reforzarHierro}, null),
  'celiaquia': ({}, Alergeno.gluten),
  'enfermedad celiaca': ({}, Alergeno.gluten),
  'intolerancia a la lactosa': ({}, Alergeno.leche),
};

/// RA-36: diagnóstico por palabras completas, no por subcadena:
/// «prediabetes» no activa «diabetes» (tiene su propia clave),
/// «diabetes insípida» no es diabetes mellitus y «gotas» no es gota.
bool _diagnosticoEn(String textoNormalizado, String clave) {
  final c = normalizarTexto(clave);
  if (c == 'diabetes' &&
      textoNormalizado.contains('diabetes insipida') &&
      !RegExp(r'(^| )diabetes(?! insipida)( |$)').hasMatch(textoNormalizado)) {
    return false;
  }
  return RegExp('(^| )${RegExp.escape(c)}( |\$)').hasMatch(textoNormalizado);
}

/// RA-11: avisos conservadores por medicación registrada. No prescriben
/// ni cambian dosis: declaran la interacción alimentaria conocida para
/// comentarla con el médico/farmacéutico. Antes la medicación se
/// recogía y se ignoraba en silencio.
List<String> avisosMedicacion(List<String> medicaciones) {
  final avisos = <String>[];
  // RA3-ARQ-09: una medicación negada en su propio texto («sin
  // metformina») no genera aviso aunque llegue a la lista.
  final vigentes = [
    for (final m in medicaciones)
      if (!hallazgoNegado(m) &&
          !RegExp(r'^(sin|no|niega|suspendid\w*|retirad\w*)\b')
              .hasMatch(normalizarTexto(m)))
        m,
  ];
  void si(List<String> claves, String aviso) {
    final hay = vigentes.any((m) {
      final n = normalizarTexto(m);
      return claves.any((c) => RegExp('(^| )${RegExp.escape(c)}').hasMatch(n));
    });
    if (hay && !avisos.contains(aviso)) avisos.add(aviso);
  }

  si(
    ['acenocumarol', 'warfarina', 'sintrom', 'anticoagulante'],
    'Medicación anticoagulante registrada: mantén estable el consumo de vitamina K (verdura de hoja verde) y no lo cambies de golpe; coméntalo con tu médico antes de suplementar omega 3 o vitamina E.',
  );
  si(
    ['metformina'],
    'Metformina registrada: puede bajar la vitamina B12 con el tiempo; conviene vigilarla en analítica.',
  );
  si(
    ['levotiroxina', 'eutirox'],
    'Levotiroxina registrada: se absorbe peor con comida, calcio, hierro y soja; respeta el horario que te pautaron.',
  );
  si(
    ['insulina', 'gliclazida', 'glimepirida', 'glibenclamida', 'repaglinida'],
    'Medicación que puede bajar la glucosa registrada: el ayuno o un déficit fuerte pueden provocar hipoglucemia; coméntalo con tu médico antes de ayunar.',
  );
  si(
    ['litio'],
    'Litio registrado: cambios bruscos de sal o de líquidos pueden alterarlo; mantén sal e hidratación estables y coméntalo con tu médico.',
  );
  si(
    [
      'enalapril',
      'ramipril',
      'losartan',
      'valsartan',
      'espironolactona',
      'eplerenona',
      'amilorida',
    ],
    'Medicación que puede subir el potasio registrada: no suplementes potasio ni uses sal «sin sodio» sin comentarlo con tu médico.',
  );
  si(
    ['furosemida', 'torasemida', 'hidroclorotiazida'],
    'Diurético registrado: puede bajar potasio y magnesio; conviene vigilarlos en analítica.',
  );
  si(
    ['atorvastatina', 'rosuvastatina', 'simvastatina', 'estatina'],
    'Estatina registrada: evita el pomelo en cantidad si tu médico no te ha dicho lo contrario.',
  );
  si(
    ['fenitoina', 'carbamazepina', 'valproico', 'levetiracetam'],
    'Antiepiléptico registrado: puede afectar a vitamina D y folato; conviene vigilarlos en analítica.',
  );
  si(
    ['omeprazol', 'pantoprazol', 'esomeprazol', 'lansoprazol'],
    'Protector gástrico (IBP) registrado: a largo plazo puede bajar B12, magnesio y hierro; conviene vigilarlos en analítica.',
  );
  // RA3-ARQ-09: clases frecuentes que faltaban (la medicación se
  // recogía y solo unas pocas generaban aviso).
  si(
    [
      'ibuprofeno',
      'naproxeno',
      'diclofenaco',
      'ketorolaco',
      'aine',
      'antiinflamatorio',
    ],
    'Antiinflamatorio (AINE) registrado: puede subir la tensión y afectar al riñón; no abuses de la sal y coméntalo con tu médico si es uso continuado.',
  );
  si(
    [
      'prednisona',
      'prednisolona',
      'dexametasona',
      'metilprednisolona',
      'corticoide',
      'corticosteroide',
    ],
    'Corticoide registrado: puede subir glucosa, tensión y apetito y bajar el calcio; coméntalo con tu médico antes de ayunar o hacer déficit.',
  );
  si(
    [
      'bisoprolol',
      'metoprolol',
      'atenolol',
      'propranolol',
      'carvedilol',
      'betabloqueante',
    ],
    'Betabloqueante registrado: puede enmascarar los síntomas de hipoglucemia; tenlo en cuenta si ayunas o haces déficit.',
  );
  si(
    [
      'sertralina',
      'fluoxetina',
      'paroxetina',
      'escitalopram',
      'citalopram',
      'venlafaxina',
      'duloxetina',
    ],
    'Antidepresivo registrado: algunos pueden bajar el sodio en sangre o cambiar el apetito/peso; coméntalo con tu médico si notas cambios.',
  );
  si(
    ['digoxina'],
    'Digoxina registrada: el potasio bajo o alto aumenta su riesgo; no suplementes potasio ni uses sal «sin sodio» sin comentarlo con tu médico.',
  );
  si(
    [
      'semaglutida',
      'tirzepatida',
      'liraglutida',
      'dulaglutida',
      'ozempic',
      'wegovy',
      'mounjaro',
    ],
    'Medicación GLP-1 registrada: con menos apetito conviene priorizar proteína y no forzar déficit; coméntalo con tu médico.',
  );
  si(
    ['empagliflozina', 'dapagliflozina', 'canagliflozina', 'ertugliflozina'],
    'Gliflozina (SGLT2) registrada: aumenta la eliminación de glucosa por orina; mantén hidratación y coméntalo con tu médico antes de ayunar.',
  );
  si(
    ['orlistat'],
    'Orlistat registrado: reduce la absorción de grasa y de vitaminas liposolubles (A, D, E, K); coméntalo con tu médico o farmacéutico.',
  );
  si(
    ['colchicina'],
    'Colchicina registrada: el pomelo puede aumentar sus efectos; evítalo en cantidad si tu médico no te ha dicho lo contrario.',
  );
  if (vigentes.isNotEmpty && avisos.isEmpty) {
    avisos.add(
      'Medicación registrada en tus informes: la dieta no la modifica; si cambias de medicación, adjunta el informe actualizado.',
    );
  }
  return avisos;
}

/// Último resultado de cada analito, valorado por el motor.
/// [sexo] aplica umbrales dependientes del sexo (ARQ-21). Los
/// documentos excluidos por el usuario no cuentan (ARQ-20) y una
/// negación posterior revoca el diagnóstico/alérgeno/medicación
/// anterior (ARQ-20): «sin alergia a frutos secos» en un informe
/// nuevo retira la exclusión antigua en vez de convivir con ella.
PerfilClinico evaluarClinica(
  List<DocumentoClinico> docs, {
  bool paraDieta = false,
  Sexo? sexo,
  DateTime? ahora,
}) {
  final hoy = ahora ?? DateTime.now();
  // IA-31: fecha implausible/futura (legado) no ordena: manda la subida.
  DateTime fechaEfectiva(DocumentoClinico d) {
    final f = d.fecha;
    if (f == null ||
        f.isBefore(DateTime(1900)) ||
        f.isAfter(d.subido.add(const Duration(days: 1)))) {
      return d.subido;
    }
    return f;
  }

  // RA3-ARQ-22: orden total determinista. List.sort no es estable:
  // dos documentos de la misma fecha podían recorrer en orden
  // distinto entre ejecuciones y el «último valor» cambiaba solo.
  final conIndice = [for (var i = 0; i < docs.length; i++) (i, docs[i])];
  conIndice.sort((a, b) {
    final f = fechaEfectiva(a.$2).compareTo(fechaEfectiva(b.$2));
    if (f != 0) return f;
    final sub = a.$2.subido.compareTo(b.$2.subido);
    if (sub != 0) return sub;
    final id = a.$2.id.compareTo(b.$2.id);
    return id != 0 ? id : a.$1.compareTo(b.$1);
  });
  final ordenados = [for (final e in conIndice) e.$2];
  final ultimos = <String, ResultadoEvaluado>{};
  final ajustes = <AjusteDietetico, List<String>>{};
  final diagnosticos = <String>[];
  final medicaciones = <String>[];
  final recomendaciones = <String>[];
  final alergenosDirectos = <Alergeno>{};
  final fechaDiagnostico = <String, DateTime>{};
  final fechaAlergeno = <Alergeno, DateTime>{};
  final sinIdentificar = <Hallazgo>[];
  // RA-01/RA-07/RA-10: estado recogido durante el recorrido.
  final alergiasSinResolver = <String>[];
  var embarazo = false;
  var lactancia = false;
  var dialisis = false;
  // RA3-ARQ-07: fecha del contexto detectado, para su caducidad.
  DateTime? fechaEmbarazo;
  DateTime? fechaLactancia;
  DateTime? fechaDialisis;
  final egfrHistorial = <(double, DateTime)>[];

  void detectarContexto(String texto, DateTime fechaDoc) {
    final n = normalizarTexto(texto);
    if (n.contains('embaraz') ||
        n.contains('gestante') ||
        n.contains('gestacion')) {
      embarazo = true;
      fechaEmbarazo = fechaDoc;
    }
    if (n.contains('lactancia') || n.contains('amamant')) {
      lactancia = true;
      fechaLactancia = fechaDoc;
    }
    if (n.contains('dialisis')) {
      dialisis = true;
      fechaDialisis = fechaDoc;
    }
  }

  void anadir(Set<AjusteDietetico> s, String motivo) {
    for (final a in s) {
      final l = ajustes.putIfAbsent(a, () => []);
      if (!l.contains(motivo)) l.add(motivo);
    }
  }

  for (final d in ordenados) {
    if (d.estado != EstadoAnalisis.analizado) continue;
    // ARQ-20: documento excluido por el usuario: no cuenta ni bloquea.
    if (d.excluidoPorUsuario) continue;
    final fechaDoc = fechaEfectiva(d);
    for (final h in d.hallazgos) {
      if (h.descartado) continue;
      // RA3-ARQ-09: en medicación, «sin metformina»/«no toma…»
      // niega el fármaco (en alergias «sin leche» es exclusión y
      // no debe negarse por esta vía).
      final negado = h.negado ||
          hallazgoNegado(h.texto) ||
          (h.tipo == TipoHallazgo.medicacion &&
              RegExp(r'^(sin|no|niega|suspendid\w*|retirad\w*)\b')
                  .hasMatch(normalizarTexto(h.texto)));
      // RA-01: la alergia sin resolver se recoge siempre (bloquea
      // generar/sustituir), aunque esté pendiente o confirmada.
      // RA3-ARQ-01: también bloquea el componente no-UE de una
      // alergia mixta («fresa y pistacho»), aunque el otro componente
      // o el campo alérgeno resuelvan.
      if (!negado &&
          (h.tipo == TipoHallazgo.alergia ||
              h.tipo == TipoHallazgo.intolerancia) &&
          (componentesAlergiaSinResolver(h.texto).isNotEmpty ||
              (h.alergeno == null && alergenosEnTexto(h.texto).isEmpty)) &&
          !alergiasSinResolver.contains(h.texto)) {
        alergiasSinResolver.add(h.texto);
      }
      // RA-06: «no se descarta…» ni afirma ni revoca: queda
      // pendiente (hallazgoBloqueaDieta) hasta que el usuario lo
      // confirme o lo descarte.
      if (!negado && !h.confirmado && negacionAmbigua(h.texto)) continue;
      // La negación debe poder revocar también en modo dieta.
      if (paraDieta && !negado && !hallazgoUsableEnDieta(h)) continue;
      if (negado) {
        // ARQ-20: revocación. La negación posterior retira lo
        // anterior del mismo tipo; no se limita a ignorarse.
        switch (h.tipo) {
          case TipoHallazgo.diagnostico:
            final n = normalizarTexto(h.texto);
            final claves = [
              for (final e in _diagnosticos.entries)
                if (_diagnosticoEn(n, e.key)) e.key,
            ];
            diagnosticos.removeWhere((previo) {
              final np = normalizarTexto(previo);
              final revocado =
                  np == n || claves.any((k) => _diagnosticoEn(np, k));
              if (revocado) fechaDiagnostico.remove(previo);
              return revocado;
            });
          case TipoHallazgo.alergia || TipoHallazgo.intolerancia:
            // RA-01: también se resuelve desde el texto (hallazgos
            // legados sin campo alergeno: «sin alergia al pistacho»
            // revoca frutos de cáscara).
            final resueltos = {
              if (h.alergeno != null) h.alergeno!,
              ...alergenosEnTexto(h.texto),
            };
            for (final al in resueltos) {
              alergenosDirectos.remove(al);
              fechaAlergeno.remove(al);
            }
            alergiasSinResolver.remove(h.texto);
          case TipoHallazgo.medicacion:
            // RA3-ARQ-09: revocar por fármaco, no por texto exacto:
            // «sin metformina» retira «Metformina 850 mg» (antes solo
            // si la cadena normalizada coincidía entera).
            final n = normalizarTexto(h.texto);
            final tokensNegados = n
                .split(' ')
                .where((t) => t.length >= 4)
                .where(
                  (t) => !{
                    'sin',
                    'niega',
                    'no',
                    'toma',
                    'tomando',
                    'tratamiento',
                    'medicacion',
                    'suspendida',
                    'suspendido',
                    'retirada',
                    'retirado',
                  }.contains(t),
                )
                .toSet();
            medicaciones.removeWhere((m) {
              final nm = normalizarTexto(m);
              if (nm == n) return true;
              final tokens = nm.split(' ').toSet();
              return tokensNegados.isNotEmpty &&
                  tokensNegados.every(tokens.contains);
            });
          case TipoHallazgo.resultado || TipoHallazgo.recomendacion:
            break;
        }
        // Una negación posterior también apaga el contexto RA-07/10.
        final n = normalizarTexto(h.texto);
        if (n.contains('embaraz') || n.contains('gestante')) {
          embarazo = false;
        }
        if (n.contains('lactancia') || n.contains('amamant')) {
          lactancia = false;
        }
        if (n.contains('dialisis')) dialisis = false;
        continue;
      }
      switch (h.tipo) {
        case TipoHallazgo.resultado:
          final a = identificarAnalito(h.analito ?? h.texto);
          final v = h.valor;
          final conv =
              (a == null || v == null) ? null : convertir(a, v, h.unidad ?? '');
          if (a == null || conv == null || !conv.isFinite || conv <= 0) {
            // RA3-ARQ-22: el mismo resultado sin identificar en dos
            // documentos no se duplica en la lista.
            final clave = normalizarTexto(h.texto);
            if (!sinIdentificar.any((x) => normalizarTexto(x.texto) == clave)) {
              sinIdentificar.add(h);
            }
            break;
          }
          final f =
              h.unidad == null ? 1.0 : (convertir(a, 1, h.unidad!) ?? 1.0);
          // Los rangos de referencia se convierten con el mismo factor
          // (salvo HbA1c en mmol/mol, que no es lineal).
          double? r(double? x) => x == null
              ? null
              : (a.clave == 'hba1c' ? convertir(a, x, h.unidad ?? '') : x * f);
          final (nivel, msj, fuente, aj) = evaluarValor(
            a,
            conv,
            r(h.refMin),
            r(h.refMax),
            sexo: sexo,
          );
          ultimos[a.clave] = ResultadoEvaluado(
            analito: a,
            valor: conv,
            nivel: nivel,
            mensaje: msj,
            documento: d.nombre,
            pagina: h.pagina,
            fecha: fechaEfectiva(d),
            refMin: r(h.refMin),
            refMax: r(h.refMax),
            fuente: fuente,
            documentoId: d.id,
          );
          anadir(aj, '${a.nombre}: $msj');
          if (a.clave == 'filtrado_glomerular') {
            egfrHistorial.add((conv, fechaDoc));
          }
        case TipoHallazgo.diagnostico:
          detectarContexto(h.texto, fechaDoc);
          // RA3-ARQ-22: duplicado por normalización («Diabetes» y
          // «diabetes») no entra dos veces; manda la fecha nueva.
          final ya = diagnosticos.indexWhere(
            (d) => normalizarTexto(d) == normalizarTexto(h.texto),
          );
          if (ya < 0) {
            diagnosticos.add(h.texto);
          } else {
            fechaDiagnostico.remove(diagnosticos[ya]);
            diagnosticos[ya] = h.texto;
          }
          fechaDiagnostico[h.texto] = fechaDoc;
          final n = normalizarTexto(h.texto);
          for (final e in _diagnosticos.entries) {
            if (_diagnosticoEn(n, e.key)) {
              anadir(e.value.$1, 'Diagnóstico: ${h.texto}');
              final al = e.value.$2;
              if (al != null) fechaAlergeno[al] = fechaDoc;
            }
          }
        case TipoHallazgo.medicacion:
          detectarContexto(h.texto, fechaDoc);
          final yaMed = medicaciones.indexWhere(
            (m) => normalizarTexto(m) == normalizarTexto(h.texto),
          );
          if (yaMed < 0) {
            medicaciones.add(h.texto);
          } else {
            medicaciones[yaMed] = h.texto;
          }
        case TipoHallazgo.alergia || TipoHallazgo.intolerancia:
          // RA-01: hallazgos legados sin campo alergeno se resuelven
          // ahora con el catálogo completo («alergia al pistacho» →
          // frutos de cáscara; «al marisco» → crustáceos + moluscos).
          final detectados = {
            if (h.alergeno != null) h.alergeno!,
            ...alergenosEnTexto(h.texto),
          };
          for (final detectado in detectados) {
            alergenosDirectos.add(detectado);
            fechaAlergeno[detectado] = fechaDoc;
          }
        case TipoHallazgo.recomendacion:
          detectarContexto(h.texto, fechaDoc);
          if (!recomendaciones.any(
            (r) => normalizarTexto(r) == normalizarTexto(h.texto),
          )) {
            recomendaciones.add(h.texto);
          }
      }
    }
  }
  // Los ajustes de evaluación anteriores se sustituyen por el último valor.
  ajustes.clear();
  for (final r in ultimos.values) {
    final (_, msj, _, aj) = evaluarValor(
      r.analito,
      r.valor,
      r.refMin,
      r.refMax,
      sexo: sexo,
    );
    anadir(aj, '${r.analito.nombre}: $msj');
  }
  // Alérgenos vigentes: directos no revocados + derivados de los
  // diagnósticos que siguen vigentes (ARQ-20).
  final alergenos = {...alergenosDirectos};
  for (final d in diagnosticos) {
    final n = normalizarTexto(d);
    for (final e in _diagnosticos.entries) {
      if (_diagnosticoEn(n, e.key)) {
        anadir(e.value.$1, 'Diagnóstico: $d');
        final al = e.value.$2;
        if (al != null) alergenos.add(al);
      }
    }
    // Vigencia (ARQ-20): un diagnóstico de hace más de 5 años sin
    // reconfirmar se mantiene (no caduca solo: sería peligroso
    // retirar una exclusión por antigüedad), pero se declara para
    // que el usuario lo reconfirme o lo revoque con un informe nuevo.
    final f = fechaDiagnostico[d];
    if (f != null && hoy.difference(f).inDays > 5 * 365) {
      recomendaciones.add(
        'Diagnóstico «$d» registrado hace '
        '${hoy.difference(f).inDays ~/ 365} años sin reconfirmar: '
        'sigue aplicado; si ya no es válido, adjunta un informe '
        'reciente que lo niegue o descarta el dato.',
      );
    }
  }
  for (final al in alergenos) {
    final f = fechaAlergeno[al];
    if (f != null && hoy.difference(f).inDays > 5 * 365) {
      recomendaciones.add(
        'Alergia/intolerancia a ${al.etiqueta} registrada hace '
        '${hoy.difference(f).inDays ~/ 365} años: sigue excluida; '
        'reconfírmala con tu médico si pudo cambiar.',
      );
    }
  }
  // RA3-ARQ-07: caducidad del contexto clínico. El embarazo de un
  // informe de hace más de 12 meses ya no puede seguir vigente tal
  // cual: caduca declarado (si hay un embarazo nuevo, el perfil o un
  // informe reciente lo reactivan). Lactancia y diálisis pueden
  // durar años: se mantienen, pero se declaran si llevan > 24 meses
  // sin reconfirmar. Los ajustes derivados SOLO de un resultado de
  // hace más de 24 meses caducan declarados si ningún diagnóstico
  // vigente los sostiene (la analítica antigua no restringe la
  // dieta para siempre); diagnósticos y alergias se mantienen con
  // su declaración de vigencia ya existente.
  if (embarazo &&
      fechaEmbarazo != null &&
      hoy.difference(fechaEmbarazo!).inDays > 365) {
    embarazo = false;
    recomendaciones.add(
      'Embarazo registrado en un informe de hace más de 12 meses: '
      'ese contexto ha caducado y deja de neutralizar el objetivo. '
      'Si estás embarazada ahora, márcalo en PERFIL o adjunta el '
      'informe reciente.',
    );
  }
  if (lactancia &&
      fechaLactancia != null &&
      hoy.difference(fechaLactancia!).inDays > 2 * 365) {
    recomendaciones.add(
      'Lactancia registrada hace más de 24 meses sin reconfirmar: '
      'sigue aplicada; si ya terminó, adjunta un informe que lo '
      'niegue o descarta el dato.',
    );
  }
  if (dialisis &&
      fechaDialisis != null &&
      hoy.difference(fechaDialisis!).inDays > 2 * 365) {
    recomendaciones.add(
      'Diálisis registrada hace más de 24 meses sin reconfirmar: '
      'sigue aplicada; reconfírmala con un informe reciente.',
    );
  }
  {
    final sostenidosPorDiagnostico = <AjusteDietetico>{};
    for (final d in diagnosticos) {
      final n = normalizarTexto(d);
      for (final e in _diagnosticos.entries) {
        if (_diagnosticoEn(n, e.key)) {
          sostenidosPorDiagnostico.addAll(e.value.$1);
        }
      }
    }
    for (final r in ultimos.values) {
      final f = r.fecha;
      if (f == null || hoy.difference(f).inDays <= 2 * 365) continue;
      final (_, _, _, aj) = evaluarValor(
        r.analito,
        r.valor,
        r.refMin,
        r.refMax,
        sexo: sexo,
      );
      final caducados = aj.difference(sostenidosPorDiagnostico);
      var retiro = false;
      for (final a in caducados) {
        // Solo caduca si ningún resultado vigente lo sostiene.
        final sostenido = ultimos.values.any((otro) {
          if (otro.analito.clave == r.analito.clave) return false;
          final fo = otro.fecha;
          if (fo != null && hoy.difference(fo).inDays > 2 * 365) {
            return false;
          }
          return evaluarValor(
            otro.analito,
            otro.valor,
            otro.refMin,
            otro.refMax,
            sexo: sexo,
          ).$4.contains(a);
        });
        if (!sostenido && ajustes.remove(a) != null) retiro = true;
      }
      if (retiro) {
        recomendaciones.add(
          'Ajuste por ${r.analito.nombre} caducado: el último valor '
          'es de hace más de 24 meses y no hay diagnóstico vigente '
          'que lo sostenga. Adjunta una analítica reciente para '
          'reconfirmarlo.',
        );
      }
    }
  }
  // RA-07: eGFR/diálisis. El límite proteico renal no se aplica en
  // diálisis ni en G5 sin confirmación profesional, caduca si el
  // único eGFR < 60 tiene más de 12 meses sin confirmación ni
  // diagnóstico renal vigente, y una sola medición se declara
  // provisional (cronicidad = repetido ≥ 3 meses, KDIGO).
  final egfr = ultimos['filtrado_glomerular'];
  final diagnosticoRenal = diagnosticos.any((d) {
    final n = normalizarTexto(d);
    return n.contains('enfermedad renal') || n.contains('insuficiencia renal');
  });
  if (dialisis) {
    if (ajustes.remove(AjusteDietetico.proteinaRenal) != null) {
      anadir({AjusteDietetico.limitarSodio}, 'Diálisis detectada (RA-07)');
    }
    recomendaciones.add(
      'Diálisis detectada en tus informes: no se aplica el límite '
      'proteico renal de 0,8 g/kg (en diálisis la proteína necesaria '
      'suele ser mayor). La dieta debe supervisarla tu nefrólogo o '
      'dietista renal.',
    );
  } else if (egfr != null &&
      egfr.valor < 15 &&
      ajustes.containsKey(AjusteDietetico.proteinaRenal)) {
    ajustes.remove(AjusteDietetico.proteinaRenal);
    recomendaciones.add(
      'Filtrado glomerular en categoría G5 (< 15): no se aplica el '
      'límite proteico renal sin confirmación profesional. '
      'Coméntalo con tu nefrólogo.',
    );
  }
  if (egfr != null && egfr.valor < 60 && egfr.valor >= 15) {
    final bajos = egfrHistorial.where((e) => e.$1 < 60).toList();
    final confirmado = bajos.length >= 2 &&
        bajos.last.$2.difference(bajos.first.$2).inDays >= 90;
    if (!confirmado && !diagnosticoRenal) {
      recomendaciones.add(
        'Ajuste renal provisional (RA-07): un solo filtrado < 60 sin '
        'valor confirmatorio repetido ≥ 3 meses. Repite la analítica '
        'y coméntalo con tu médico; una lesión aguda transitoria no '
        'debe restringir la dieta indefinidamente.',
      );
    }
    final fechaEgfr = egfr.fecha;
    if (fechaEgfr != null &&
        hoy.difference(fechaEgfr).inDays > 365 &&
        !diagnosticoRenal &&
        ajustes.containsKey(AjusteDietetico.proteinaRenal)) {
      ajustes.remove(AjusteDietetico.proteinaRenal);
      recomendaciones.add(
        'Ajuste renal caducado (RA-07): el último filtrado < 60 es '
        'de hace más de 12 meses y no hay confirmación ni diagnóstico '
        'renal vigente, así que deja de aplicarse el límite '
        'proteico. Adjunta una analítica reciente.',
      );
    }
  }
  // RA-10: aviso visible cuando el contexto viene de los informes.
  if (embarazo) {
    recomendaciones.add(
      'Embarazo detectado en tus informes (RA-10): no se aplica '
      'déficit calórico ni ayuno. La dieta en el embarazo debe '
      'supervisarla un profesional sanitario.',
    );
  }
  if (lactancia) {
    recomendaciones.add(
      'Lactancia detectada en tus informes (RA-10): no se aplica '
      'déficit calórico ni ayuno. Coméntalo con un profesional '
      'sanitario.',
    );
  }
  final resultados = ultimos.values.toList()
    ..sort((a, b) {
      final n = b.nivel.index.compareTo(a.nivel.index);
      return n != 0 ? n : a.analito.clave.compareTo(b.analito.clave);
    });
  return PerfilClinico(
    documentos: docs,
    resultados: resultados,
    diagnosticos: diagnosticos,
    medicaciones: medicaciones,
    alergenos: alergenos,
    ajustes: ajustes,
    recomendaciones: recomendaciones,
    sinIdentificar: sinIdentificar,
    alergiasSinResolver: alergiasSinResolver,
    embarazoDetectado: embarazo,
    lactanciaDetectada: lactancia,
    dialisisDetectada: dialisis,
  );
}

bool _purinas(Alimento a) {
  final id = a.id;
  // RA-38: pescado azul rico en purinas completo (antes faltaban
  // caballa, arenque y boquerón pese a anunciarse la exclusión).
  return id.contains('higado') ||
      id.contains('rinon') ||
      id.contains('anchoa') ||
      id.contains('boqueron') ||
      id.contains('sardina') ||
      id.contains('caballa') ||
      id.contains('arenque') ||
      a.alergenos.contains(Alergeno.crustaceos) ||
      a.alergenos.contains(Alergeno.moluscos);
}

/// Peso ajustado para el límite proteico renal (ARQ-06): con IMC > 25
/// no se usa el peso real (sobrestimaría el tope), sino el peso ideal a
/// IMC 25 más el 25 % del exceso. Con IMC ≤ 25, o sin altura para
/// calcular el IMC, se usa el peso real.
double pesoAjustadoRenal(double pesoKg, double? alturaCm) {
  if (alturaCm == null || alturaCm <= 0 || !alturaCm.isFinite) return pesoKg;
  final m = alturaCm / 100;
  final imc = pesoKg / (m * m);
  if (imc <= 25) return pesoKg;
  final pesoIdeal = 25 * m * m;
  return pesoIdeal + 0.25 * (pesoKg - pesoIdeal);
}

/// Nutrientes que cada «refuerzo» clínico prioriza de verdad en el
/// generador (ARQ-07): claves de `Alimento.micros` o el pseudo-nutriente
/// `omega3` (pescado azul). Antes el texto «Se prioriza…» se guardaba
/// sin que nada lo implementara.
const _nutrientesDeAjuste = <AjusteDietetico, Set<String>>{
  AjusteDietetico.reforzarFibra: {'fibra_g'},
  AjusteDietetico.reforzarHierro: {'hierro_mg', 'vitamina_c_mg'},
  AjusteDietetico.reforzarVitaminaD: {'vitamina_d_ug'},
  AjusteDietetico.reforzarB12: {'vitamina_b12_ug'},
  AjusteDietetico.omega3: {'omega3'},
};

/// RA-26: alimentos excluidos por los ajustes clínicos de nutrientes
/// (azúcares, saturada, sodio, purinas). Única fuente para el
/// generador y para las fuentes sugeridas de micronutrientes: antes
/// la cobertura sugería alimentos que la clínica excluía.
Set<String> exclusionesClinicasPorNutrientes(
  PerfilClinico pc,
  BaseAlimentos base,
) {
  final aj = pc.ajustes.keys.toSet();
  final excluir = <String>{};
  for (final a in base.alimentos) {
    final azucar = a.micros['azucares_g'];
    final saturada = a.micros['grasa_saturada_g'];
    final sodio = a.micros['sodio_mg'];
    if (aj.contains(AjusteDietetico.limitarAzucares) &&
        azucar != null &&
        azucar > 22.5) {
      excluir.add(a.id);
    }
    if (aj.contains(AjusteDietetico.limitarGrasaSaturada) &&
        saturada != null &&
        saturada > 5) {
      excluir.add(a.id);
    }
    // Sal = sodio × 2,5: 1,5 g de sal ≈ 600 mg de sodio por 100 g.
    if ((aj.contains(AjusteDietetico.limitarSodio) ||
            aj.contains(AjusteDietetico.proteinaRenal)) &&
        sodio != null &&
        sodio > 600) {
      excluir.add(a.id);
    }
    if (aj.contains(AjusteDietetico.limitarPurinas) && _purinas(a)) {
      excluir.add(a.id);
    }
    // RA3-ARQ-08: umbrales de alimento muy rico en potasio/fósforo
    // (mismo criterio de potasio que la cobertura de micros).
    final potasio = a.micros['potasio_mg'];
    if (aj.contains(AjusteDietetico.limitarPotasio) &&
        potasio != null &&
        potasio > 600) {
      excluir.add(a.id);
    }
    final fosforo = a.micros['fosforo_mg'];
    if (aj.contains(AjusteDietetico.limitarFosforo) &&
        fosforo != null &&
        fosforo > 300) {
      excluir.add(a.id);
    }
  }
  return excluir;
}

/// RA-28: restricción de líquidos registrada (diagnóstico,
/// recomendación, diálisis o ajuste renal): la hidratación no debe
/// empujar a beber por encima de lo pautado.
bool restriccionLiquidosDetectada(PerfilClinico pc) {
  if (pc.dialisisDetectada ||
      pc.ajustes.containsKey(AjusteDietetico.proteinaRenal)) {
    return true;
  }
  final textos = [...pc.diagnosticos, ...pc.recomendaciones];
  return textos.any((t) {
    final n = normalizarTexto(t);
    return n.contains('restriccion de liquidos') ||
        n.contains('restriccion hidrica') ||
        n.contains('insuficiencia cardiaca') ||
        n.contains('limitar liquidos') ||
        n.contains('control de liquidos');
  });
}

/// Aplica la valoración clínica a los parámetros del generador. Solo hace
/// la dieta más prudente (excluye alimentos, limita proteína); nunca
/// relaja una restricción del perfil.
ParametrosDieta aplicarClinica(
  ParametrosDieta par,
  PerfilClinico pc,
  BaseAlimentos base, {
  double? pesoKg,
  double? alturaCm,
}) {
  final aj = pc.ajustes.keys.toSet();
  final excluir = <String>{
    ...par.alimentosExcluidos,
    ...exclusionesClinicasPorNutrientes(pc, base),
  };
  var reparto = par.reparto;
  var limiteProteinaG = par.limiteProteinaG;
  final avisos = <String>[...avisosMedicacion(pc.medicaciones)];
  // RA-38: limitar un nutriente con datos ausentes no es «cumplido»:
  // se declara no verificable en los alimentos sin ese dato.
  void noVerificable(AjusteDietetico ajuste, String clave, String nombre) {
    if (!aj.contains(ajuste)) return;
    final sinDato = base.alimentos.where((a) => a.micros[clave] == null).length;
    if (sinDato > 0) {
      avisos.add(
        'Limitar $nombre no es verificable en $sinDato alimentos sin '
        'ese dato: no se excluyen por ello, pero tampoco se garantiza '
        'que lo cumplan.',
      );
    }
  }

  noVerificable(AjusteDietetico.limitarPotasio, 'potasio_mg', 'potasio');
  noVerificable(AjusteDietetico.limitarFosforo, 'fosforo_mg', 'fósforo');
  noVerificable(AjusteDietetico.limitarAzucares, 'azucares_g', 'azúcares');
  noVerificable(
    AjusteDietetico.limitarGrasaSaturada,
    'grasa_saturada_g',
    'grasa saturada',
  );
  if (aj.contains(AjusteDietetico.limitarSodio) ||
      aj.contains(AjusteDietetico.proteinaRenal)) {
    final sinDato =
        base.alimentos.where((a) => a.micros['sodio_mg'] == null).length;
    if (sinDato > 0) {
      avisos.add(
        'Limitar sodio no es verificable en $sinDato alimentos sin ese '
        'dato: no se excluyen por ello, pero tampoco se garantiza que '
        'lo cumplan.',
      );
    }
  }
  if (aj.contains(AjusteDietetico.proteinaRenal)) {
    if (pesoKg == null || pesoKg <= 0 || !pesoKg.isFinite) {
      // Sin peso no hay tope calculable: se declara, no se finge.
      avisos.add(
        'Límite de proteína renal no aplicado: falta el peso corporal '
        'para calcular 0,8 g/kg/día. Completa el perfil o coméntalo '
        'con tu médico.',
      );
    } else {
      // ARQ-06: 0,8 g/kg de peso AJUSTADO, sin suelo del 10 % que rompa
      // el tope anunciado (40 kg/2.000 kcal daban 1,25 g/kg).
      final pesoAjustado = pesoAjustadoRenal(pesoKg, alturaCm);
      final topeG = 0.8 * pesoAjustado;
      // Nunca relajar un tope previo más estricto.
      limiteProteinaG =
          limiteProteinaG == null ? topeG : math.min(limiteProteinaG, topeG);
      // % de energía que equivale al tope, redondeado hacia abajo para
      // que el objetivo en gramos nunca supere el tope.
      final maxPct = (topeG * 4 / par.kcalDia * 100).floor();
      if (reparto.pctProteina > maxPct) {
        final p = math.max(0, math.min(100, maxPct));
        var grasa = reparto.pctGrasa;
        var hc = 100 - p - grasa;
        if (hc < 0) {
          grasa = 100 - p;
          hc = 0;
        }
        reparto = RepartoMacros(
          pctProteina: p,
          pctGrasa: grasa,
          pctCarbohidratos: hc,
        );
      }
      final objetivoG = par.kcalDia * reparto.pctProteina / 100 / 4;
      avisos.add(
        'Proteína renal: tope ${topeG.toStringAsFixed(0)} g/día '
        '(0,8 g/kg de peso ajustado ${pesoAjustado.toStringAsFixed(1).replaceAll('.', ',')} kg); '
        'objetivo ${reparto.pctProteina} % = ${objetivoG.toStringAsFixed(0)} g/día.',
      );
      if (alturaCm == null || alturaCm <= 0) {
        avisos.add(
          'Peso ajustado renal calculado con el peso real: falta la '
          'altura para corregir por IMC si hubiera sobrepeso.',
        );
      }
      if (reparto.pctProteina < 10) {
        // Objetivo tan bajo que las raciones mínimas suelen impedirlo:
        // inviable potencial declarado; el generador verificará los
        // gramos reales y avisará con la cifra si no se alcanza.
        avisos.add(
          'Objetivo proteico renal muy bajo (${reparto.pctProteina} %): '
          'puede no ser alcanzable con las raciones mínimas a '
          '${par.kcalDia} kcal. Si el plan real supera el tope se '
          'avisará explícitamente; requiere supervisión profesional.',
        );
      }
    }
  }
  // ARQ-07: refuerzos reales vía nutrientes prioritarios del generador.
  final nutrientesPrioritarios = <String>{
    ...par.nutrientesPrioritarios,
    for (final a in aj) ...?_nutrientesDeAjuste[a],
  };
  // ARQ-14: con limitación de sodio o renal, el límite diario baja a
  // 2.000 mg (OMS/KDIGO); nunca se relaja un límite previo menor.
  var limiteSodioMg = par.limiteSodioMg;
  if (aj.contains(AjusteDietetico.limitarSodio) ||
      aj.contains(AjusteDietetico.proteinaRenal)) {
    limiteSodioMg = math.min(limiteSodioMg, 2000);
  }
  return ParametrosDieta(
    kcalDia: par.kcalDia,
    reparto: reparto,
    numeroComidas: par.numeroComidas,
    alergenosExcluidos: {...par.alergenosExcluidos, ...pc.alergenos},
    alimentosExcluidos: excluir,
    alimentosPreferidos: par.alimentosPreferidos,
    alternativas: par.alternativas,
    nutrientesPrioritarios: nutrientesPrioritarios,
    limiteProteinaG: limiteProteinaG,
    limiteSodioMg: limiteSodioMg,
    personalizacion: [
      // Avisos previos (p. ej. guardarraíl IMC de ARQ-02) no se pierden.
      ...par.personalizacion,
      for (final a in AjusteDietetico.values)
        if (aj.contains(a)) '${a.etiqueta}: ${a.detalle}',
      for (final al in pc.alergenos.difference(par.alergenosExcluidos))
        'Sin ${al.etiqueta.toLowerCase()}: detectado en tus informes clínicos.',
      if (reparto.pctProteina != par.reparto.pctProteina)
        'Proteína ${reparto.pctProteina} % de la energía (antes ${par.reparto.pctProteina} %).',
      ...avisos,
    ],
  );
}

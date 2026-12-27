/// Motor clínico-nutricional: convierte lo que la IA extrajo de los
/// documentos en una valoración verificable y en ajustes concretos del
/// generador de dietas. Umbrales con fuente citada; la valoración médica
/// corresponde siempre al profesional.
library;

import 'dart:math' as math;

import '../alimentos/alimento.dart';
import '../dieta/generador.dart';
import '../motor/modelos.dart';
import 'analitos.dart';
import 'documento_clinico.dart';
import 'pipeline_documental.dart';
import 'revision_hallazgos.dart';

enum Nivel {
  normal('En rango'),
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

  bool get vacio => documentos.isEmpty;
  int get enRango => resultados.where((r) => r.nivel == Nivel.normal).length;
  int get aVigilar => resultados.where((r) => r.nivel != Nivel.normal).length;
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
  final lab = _porRango(v, min, max);
  final u = a.unidad;
  final txt = '${_n(v)} $u';
  switch (a.clave) {
    case 'glucosa':
      if (v >= 126) {
        return (
          Nivel.alerta,
          '$txt: en el rango de diabetes (≥ 126). Requiere confirmación médica.',
          _ada,
          {AjusteDietetico.limitarAzucares, AjusteDietetico.reforzarFibra},
        );
      }
      if (v >= 100) {
        return (
          Nivel.atencion,
          '$txt: glucosa alterada en ayunas (100–125).',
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
      return (Nivel.normal, '$txt: normal (70–99).', _ada, {});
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
      break;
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
      if (v < 60) {
        return (
          Nivel.alerta,
          '${_n(v)} mL/min/1,73 m²: filtrado < 60 (categoría G3 o inferior).',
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
    return (
      Nivel.normal,
      '$txt: sin rango de referencia en el documento.',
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

  final ordenados = [...docs]
    ..sort((a, b) => fechaEfectiva(a).compareTo(fechaEfectiva(b)));
  final ultimos = <String, ResultadoEvaluado>{};
  final ajustes = <AjusteDietetico, List<String>>{};
  final diagnosticos = <String>[];
  final medicaciones = <String>[];
  final recomendaciones = <String>[];
  final alergenosDirectos = <Alergeno>{};
  final fechaDiagnostico = <String, DateTime>{};
  final fechaAlergeno = <Alergeno, DateTime>{};
  final sinIdentificar = <Hallazgo>[];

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
      if (paraDieta && !hallazgoUsableEnDieta(h)) continue;
      if (h.negado || hallazgoNegado(h.texto)) {
        // ARQ-20: revocación. La negación posterior retira lo
        // anterior del mismo tipo; no se limita a ignorarse.
        switch (h.tipo) {
          case TipoHallazgo.diagnostico:
            final n = normalizarTexto(h.texto);
            final claves = [
              for (final e in _diagnosticos.entries)
                if (n.contains(normalizarTexto(e.key))) e.key,
            ];
            diagnosticos.removeWhere((previo) {
              final np = normalizarTexto(previo);
              final revocado =
                  np == n || claves.any((k) => np.contains(normalizarTexto(k)));
              if (revocado) fechaDiagnostico.remove(previo);
              return revocado;
            });
          case TipoHallazgo.alergia || TipoHallazgo.intolerancia:
            final al = h.alergeno;
            if (al != null) {
              alergenosDirectos.remove(al);
              fechaAlergeno.remove(al);
            }
          case TipoHallazgo.medicacion:
            final n = normalizarTexto(h.texto);
            medicaciones.removeWhere(
              (m) => normalizarTexto(m) == n,
            );
          case TipoHallazgo.resultado || TipoHallazgo.recomendacion:
            break;
        }
        continue;
      }
      switch (h.tipo) {
        case TipoHallazgo.resultado:
          final a = identificarAnalito(h.analito ?? h.texto);
          final v = h.valor;
          final conv =
              (a == null || v == null) ? null : convertir(a, v, h.unidad ?? '');
          if (a == null || conv == null || conv.isNaN || conv <= 0) {
            sinIdentificar.add(h);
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
        case TipoHallazgo.diagnostico:
          if (!diagnosticos.contains(h.texto)) diagnosticos.add(h.texto);
          fechaDiagnostico[h.texto] = fechaDoc;
          final n = normalizarTexto(h.texto);
          for (final e in _diagnosticos.entries) {
            if (n.contains(normalizarTexto(e.key))) {
              anadir(e.value.$1, 'Diagnóstico: ${h.texto}');
              final al = e.value.$2;
              if (al != null) fechaAlergeno[al] = fechaDoc;
            }
          }
        case TipoHallazgo.medicacion:
          if (!medicaciones.contains(h.texto)) medicaciones.add(h.texto);
        case TipoHallazgo.alergia || TipoHallazgo.intolerancia:
          final detectado = h.alergeno;
          if (detectado != null) {
            alergenosDirectos.add(detectado);
            fechaAlergeno[detectado] = fechaDoc;
          }
        case TipoHallazgo.recomendacion:
          if (!recomendaciones.contains(h.texto)) recomendaciones.add(h.texto);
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
      if (n.contains(normalizarTexto(e.key))) {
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
  final resultados = ultimos.values.toList()
    ..sort((a, b) => b.nivel.index.compareTo(a.nivel.index));
  return PerfilClinico(
    documentos: docs,
    resultados: resultados,
    diagnosticos: diagnosticos,
    medicaciones: medicaciones,
    alergenos: alergenos,
    ajustes: ajustes,
    recomendaciones: recomendaciones,
    sinIdentificar: sinIdentificar,
  );
}

bool _purinas(Alimento a) {
  final id = a.id;
  return id.contains('higado') ||
      id.contains('anchoa') ||
      id.contains('sardina') ||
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
  final excluir = <String>{...par.alimentosExcluidos};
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
  }
  var reparto = par.reparto;
  var limiteProteinaG = par.limiteProteinaG;
  final avisos = <String>[];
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

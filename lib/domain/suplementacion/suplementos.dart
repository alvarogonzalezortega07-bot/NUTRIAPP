/// Suplementación (módulo 12). Fichas con información verificada en
/// fuentes oficiales (Reglamento (UE) 432/2012 y opiniones de la EFSA) y
/// evaluación mensual vinculada a la dieta vigente. Nunca recomienda un
/// suplemento automáticamente: como máximo indica «valorar con un
/// profesional» y el motivo. Dart puro.
library;

import '../alimentos/alimento.dart';
import '../clinico/evaluacion_clinica.dart';
import '../dieta/plan.dart';
import '../micronutrientes/cobertura.dart';
import '../perfil/perfil.dart';

class FichaSuplemento {
  const FichaSuplemento({
    required this.id,
    required this.nombre,
    required this.utilidad,
    required this.dosis,
    required this.precauciones,
    required this.fuente,
  });

  final String id;
  final String nombre;
  final String utilidad;
  final String dosis;
  final List<String> precauciones;
  final String fuente;
}

const fichasSuplementos = <FichaSuplemento>[
  FichaSuplemento(
    id: 'creatina',
    nombre: 'Creatina',
    utilidad: 'Aumenta el rendimiento físico en series sucesivas de ejercicio '
        'muy intenso y de corta duración (declaración autorizada en la UE). En '
        'mayores de 55 años que entrenan fuerza, potencia el efecto del '
        'entrenamiento sobre la fuerza muscular.',
    dosis: '3 g al día (dosis de las declaraciones autorizadas); en mayores de '
        '55 años, junto con entrenamiento de fuerza al menos 3 veces por semana.',
    precauciones: [
      'Consulta con tu médico si tienes una enfermedad renal o tomas medicación.',
    ],
    fuente: 'Reglamento (UE) 432/2012 y Reglamento de Ejecución (UE) 2017/672.',
  ),
  FichaSuplemento(
    id: 'omega3',
    nombre: 'Omega 3 (EPA + DHA)',
    utilidad: 'Contribuye al funcionamiento normal del corazón. Se obtiene '
        'sobre todo del pescado azul; existen fuentes de algas.',
    dosis: '250 mg/día de EPA + DHA bastan para la función cardiaca normal; '
        'para presión arterial y triglicéridos se estudian 2–4 g/día. Hasta '
        '5 g/día de suplemento no plantean problemas de seguridad en adultos.',
    precauciones: [
      'Si tomas anticoagulantes o vas a operarte, consúltalo con tu médico.',
      'Con alergia al pescado, elige omega 3 de algas.',
    ],
    fuente:
        'EFSA (2010, 2012): valores de referencia y nivel máximo de EPA/DHA.',
  ),
  FichaSuplemento(
    id: 'vitamina_d',
    nombre: 'Vitamina D',
    utilidad: 'Contribuye al mantenimiento de huesos y músculos. Se forma con '
        'la exposición solar y está en pocos alimentos (pescado azul, huevo).',
    dosis: 'Ingesta adecuada: 15 µg/día. Nivel máximo tolerable: 100 µg/día.',
    precauciones: [
      'Solo suplementar si una analítica (25-OH-vitamina D) lo indica o por '
          'consejo profesional; el exceso es perjudicial.',
    ],
    fuente: 'EFSA (2016, 2023): ingesta adecuada y nivel máximo de vitamina D.',
  ),
  FichaSuplemento(
    id: 'hierro',
    nombre: 'Hierro',
    utilidad: 'Contribuye a la formación normal de glóbulos rojos y '
        'hemoglobina.',
    dosis: 'Ingesta de referencia: 11 mg/día (hombres y mujeres '
        'posmenopáusicas) y 16 mg/día (mujeres premenopáusicas). Nivel seguro '
        'de ingesta: 40 mg/día.',
    precauciones: [
      'Nunca sin analítica (ferritina, hemoglobina): el exceso de hierro es '
          'perjudicial.',
      'El calcio y el café reducen su absorción; la vitamina C la favorece.',
    ],
    fuente:
        'EFSA (2015, 2024): valores de referencia y nivel seguro de hierro.',
  ),
  FichaSuplemento(
    id: 'vitamina_b12',
    nombre: 'Vitamina B12',
    utilidad: 'Contribuye al funcionamiento normal del sistema nervioso y a la '
        'formación de glóbulos rojos. Está casi solo en alimentos de origen '
        'animal.',
    dosis: 'Ingesta adecuada: 4 µg/día.',
    precauciones: [
      'Las dietas sin alimentos de origen animal necesitan B12 de alimentos '
          'enriquecidos o suplementos: consúltalo con un profesional.',
    ],
    fuente: 'EFSA (2015): ingesta adecuada de cobalamina.',
  ),
  FichaSuplemento(
    id: 'proteina',
    nombre: 'Proteína en polvo',
    utilidad: 'Las proteínas contribuyen a aumentar y conservar la masa '
        'muscular. Un suplemento solo es útil si la dieta no alcanza tu '
        'objetivo diario.',
    dosis: 'La necesaria para completar el objetivo de proteína de tu plan.',
    precauciones: [
      'Revisa los alérgenos (leche, soja, huevo) de cada producto.',
      'Con enfermedad renal, consulta antes a tu médico.',
    ],
    fuente: 'Reglamento (UE) 432/2012 (declaraciones sobre proteínas).',
  ),
  FichaSuplemento(
    id: 'electrolitos',
    nombre: 'Electrolitos (sodio, potasio)',
    utilidad: 'Reponer sales en ejercicio prolongado con mucha sudoración. '
        'Con una dieta equilibrada, la mayoría de personas no los necesita.',
    dosis: 'Según la duración del ejercicio y el sudor; no de uso diario.',
    precauciones: [
      'Con hipertensión o enfermedad renal, consulta antes a tu médico.',
    ],
    fuente: 'Valor de sodio de referencia: EFSA (2019), 2,0 g/día.',
  ),
];

enum EstadoSuplemento {
  noIndicado('No indicado'),
  valorar('Valorar con un profesional');

  const EstadoSuplemento(this.etiqueta);
  final String etiqueta;
}

class Evaluacion {
  const Evaluacion(
    this.ficha,
    this.estado,
    this.motivo, {
    this.dato,
    this.nivel,
  });
  final FichaSuplemento ficha;
  final EstadoSuplemento estado;
  final String motivo;

  /// Dato breve para la tarjeta visual (p. ej. «16 ng/mL» o «48 %»).
  final String? dato;

  /// Llenado de la barra (0–1): cobertura de la dieta frente a la referencia.
  final double? nivel;
}

/// Evaluación mensual: cruza el plan vigente (cobertura de micronutrientes y
/// alimentos), el perfil y las exclusiones. Sin analíticas no se recomienda
/// ningún suplemento; solo se señalan los que conviene valorar.
/// [clinico]: analíticas validadas por el motor clínico. Cuando existe un
/// valor de laboratorio, prevalece sobre la estimación de la dieta.
List<Evaluacion> evaluarSuplementos(
  PerfilNutricional perfil,
  PlanMensual plan,
  List<Cobertura> cobertura,
  BaseAlimentos base, {
  PerfilClinico? clinico,
  DateTime? ahora,
}) {
  final hoy = ahora ?? DateTime.now();
  ResultadoEvaluado? lab(String clave) =>
      clinico?.resultados.where((r) => r.analito.clave == clave).firstOrNull;
  String n(double v) =>
      v.toStringAsFixed(v >= 100 ? 0 : 1).replaceAll('.', ',');
  double pct(String clave) =>
      cobertura.firstWhere((c) => c.referencia.clave == clave).porcentaje;
  // ARQ-23: frecuencia y gramos REALES de pescado en la rotación
  // (antes un pescado en 1 de 4 alternativas ya era «tu plan incluye
  // pescado»). Día k = opción k de cada comida.
  final opcionesDia = plan.comidas.isEmpty
      ? 0
      : plan.comidas
          .map((c) => c.alternativas.length)
          .reduce((a, b) => a < b ? a : b);
  var diasConPescado = 0;
  var gramosPescado = 0.0;
  var proteinaRealDia = 0.0;
  for (var k = 0; k < opcionesDia; k++) {
    var pescadoHoy = false;
    for (final c in plan.comidas) {
      proteinaRealDia += c.alternativas[k].totales.proteinaG;
      for (final r in c.alternativas[k].raciones) {
        if (base.porId(r.alimentoId)?.alergenos.contains(Alergeno.pescado) ??
            false) {
          pescadoHoy = true;
          gramosPescado += r.gramos;
        }
      }
    }
    if (pescadoHoy) diasConPescado++;
  }
  if (opcionesDia > 0) {
    gramosPescado /= opcionesDia;
    proteinaRealDia /= opcionesDia;
  }
  final pescadoPorSemana =
      opcionesDia == 0 ? 0.0 : diasConPescado / opcionesDia * 7;
  // ARQ-23: la creatina mira el tipo de entrenamiento, no solo el
  // objetivo; sin dato de entrenamiento manda el objetivo de fuerza.
  final entrenaFuerza = switch (perfil.tipoEntrenamiento) {
    TipoEntrenamiento.fuerza ||
    TipoEntrenamiento.mixto ||
    TipoEntrenamiento.operativo =>
      true,
    TipoEntrenamiento.ninguno ||
    TipoEntrenamiento.resistencia ||
    TipoEntrenamiento.equipo =>
      false,
    null => {
        Objetivo.ganarMusculo,
        Objetivo.recomposicion,
        Objetivo.tonificar,
      }.contains(perfil.objetivo),
  };
  final renal =
      clinico?.ajustes.containsKey(AjusteDietetico.proteinaRenal) ?? false;
  // RA3-ARQ-21: contexto especial que antes no cambiaba nada en
  // suplementos (embarazo/lactancia/menor/diálisis/potasio alto).
  final embarazo = perfil.embarazo || (clinico?.embarazoDetectado ?? false);
  final lactancia = perfil.lactancia || (clinico?.lactanciaDetectada ?? false);
  final menor = (perfil.edadEn() ?? 99) < 18;
  final dialisis = clinico?.dialisisDetectada ?? false;
  final potasioAlto =
      clinico?.ajustes.containsKey(AjusteDietetico.limitarPotasio) ?? false;
  final contextoEspecial = embarazo || lactancia || menor || dialisis;
  String notaContexto() => embarazo
      ? ' En embarazo, cualquier suplemento debe comentarlo tu profesional sanitario.'
      : lactancia
          ? ' En lactancia, cualquier suplemento debe comentarlo tu profesional sanitario.'
          : menor
              ? ' En menores, cualquier suplemento debe comentarlo un profesional sanitario/pediátrico.'
              : dialisis
                  ? ' En diálisis, cualquier suplemento debe comentarlo tu nefrólogo o dietista renal.'
                  : '';
  final medicaciones = clinico?.medicaciones ?? const <String>[];
  String notaMedicacion(String suplemento) => medicaciones.isEmpty
      ? ''
      : ' Tienes medicación registrada (${medicaciones.take(2).join(', ')}): '
          'consulta interacciones de $suplemento con tu médico o farmacéutico.';
  String notaAntiguedad(ResultadoEvaluado r) {
    final f = r.fecha;
    if (f == null) return '';
    final meses = hoy.difference(f).inDays ~/ 30;
    return meses >= 12
        ? ' Analítica de hace $meses meses: puede estar desactualizada.'
        : '';
  }

  Evaluacion e(
    String id,
    bool valorar,
    String motivoSi,
    String motivoNo, {
    double? cob,
  }) =>
      Evaluacion(
        fichasSuplementos.firstWhere((f) => f.id == id),
        valorar ? EstadoSuplemento.valorar : EstadoSuplemento.noIndicado,
        valorar ? motivoSi : motivoNo,
        dato: cob == null ? null : '${cob.round()} % dieta',
        nivel: cob == null ? null : (cob / 100).clamp(0.0, 1.0),
      );
  final vitD = pct('vitamina_d_ug');
  final hierro = pct('hierro_mg');
  final b12 = pct('vitamina_b12_ug');
  final labD = lab('vitamina_d');
  final labFe = lab('ferritina');
  final labB12 = lab('vitamina_b12');
  final labTg = lab('trigliceridos');
  Evaluacion conLab(
    String id,
    ResultadoEvaluado r,
    bool valorar,
    String motivo,
  ) {
    // RA-27: una analítica de hace ≥12 meses no decide suplementar;
    // y la nota de medicación/alergia va en todas las ramas, también
    // con analítica (antes omega 3 con TG altos la omitía).
    final f = r.fecha;
    final caducada = f != null && hoy.difference(f).inDays >= 365;
    final nombre = fichasSuplementos.firstWhere((x) => x.id == id).nombre;
    final alergiaPescado = id == 'omega3' &&
        (perfil.alergenosExcluidos.contains(Alergeno.pescado) ||
            (clinico?.alergenos.contains(Alergeno.pescado) ?? false));
    return Evaluacion(
      fichasSuplementos.firstWhere((x) => x.id == id),
      valorar && !caducada
          ? EstadoSuplemento.valorar
          : EstadoSuplemento.noIndicado,
      '$motivo (analítica, folio ${r.pagina}).'
      '${caducada ? ' Analítica de hace ${hoy.difference(f).inDays ~/ 30} meses: no decide; repítela antes de suplementar.' : notaAntiguedad(r)}'
      '${alergiaPescado ? ' Con alergia al pescado, la fuente debe ser de algas.' : ''}'
      '${notaMedicacion(nombre.toLowerCase())}${notaContexto()}',
      dato: '${n(r.valor)} ${r.analito.unidad}',
    );
  }

  return [
    e(
      'creatina',
      entrenaFuerza &&
          perfil.sesionesSemana >= 3 &&
          !renal &&
          !contextoEspecial,
      'Entrenas fuerza ${perfil.sesionesSemana} días/semana: la creatina '
          'tiene declaración autorizada para series muy intensas y cortas.'
          '${notaMedicacion('la creatina')}',
      contextoEspecial
          ? 'Con tu contexto actual no se valora creatina sin tu profesional sanitario.${notaContexto()}'
          : renal
              ? 'Con ajuste renal en tus informes, no se valora creatina sin tu médico.'
              : 'Útil sobre todo en entrenamiento de fuerza frecuente '
                  '(tu entrenamiento: ${perfil.tipoEntrenamiento?.etiqueta ?? 'sin indicar'}, '
                  '${perfil.sesionesSemana} sesiones/semana).',
    ),
    if (labTg != null && labTg.valor >= 150)
      conLab(
        'omega3',
        labTg,
        true,
        'Triglicéridos ${n(labTg.valor)} mg/dL (≥ 150): el omega 3 en dosis de 2–4 g se estudia para reducirlos; coméntalo con tu médico',
      )
    else
      e(
        'omega3',
        pescadoPorSemana < 2,
        'Pescado en tu plan: $diasConPescado de cada $opcionesDia días '
            '(${pescadoPorSemana.toStringAsFixed(1).replaceAll('.', ',')} '
            'veces/semana, ${gramosPescado.round()} g/día de media), por '
            'debajo de las 1–2 raciones semanales habituales: valora una '
            'fuente de omega 3.${notaMedicacion('el omega 3')}',
        'Pescado en tu plan: $diasConPescado de cada $opcionesDia días '
            '(${pescadoPorSemana.toStringAsFixed(1).replaceAll('.', ',')} '
            'veces/semana, ${gramosPescado.round()} g/día de media), '
            'fuente natural de omega 3.',
      ),
    if (labD != null)
      labD.valor < 20
          ? conLab(
              'vitamina_d',
              labD,
              true,
              'Vitamina D ${n(labD.valor)} ng/mL (< 20, IOM): valora con tu médico la suplementación',
            )
          : labD.valor > 50
              ? conLab(
                  'vitamina_d',
                  labD,
                  false,
                  'Vitamina D ${n(labD.valor)} ng/mL (> 50): no conviene suplementar sin control',
                )
              : conLab(
                  'vitamina_d',
                  labD,
                  false,
                  labD.valor < 30
                      ? 'Vitamina D ${n(labD.valor)} ng/mL: suficiente según IOM (≥ 20); algunas guías usan 30 como objetivo, coméntalo con tu médico'
                      : 'Vitamina D ${n(labD.valor)} ng/mL: suficiente (≥ 30)',
                )
    else
      e(
        'vitamina_d',
        vitD < 50,
        'El plan aporta el ${vitD.round()} % de la referencia: valora una analítica y tu exposición solar.',
        'El plan aporta el ${vitD.round()} % de la referencia.',
        cob: vitD,
      ),
    if (labFe != null)
      (labFe.valor < 15 ||
              (labFe.refMin != null && labFe.valor < labFe.refMin!))
          ? conLab(
              'hierro',
              labFe,
              true,
              'Ferritina ${n(labFe.valor)} µg/L (baja): valora con tu médico si necesitas hierro',
            )
          : conLab(
              'hierro',
              labFe,
              false,
              labFe.refMax != null && labFe.valor > labFe.refMax!
                  ? 'Ferritina ${n(labFe.valor)} µg/L, por encima del rango: no tomes hierro sin indicación'
                  : 'Ferritina ${n(labFe.valor)} µg/L: sin déficit de hierro',
            )
    else
      e(
        'hierro',
        hierro < 80,
        'El plan aporta el ${hierro.round()} % de la referencia: solo con analítica (ferritina).',
        'El plan aporta el ${hierro.round()} % de la referencia.',
        cob: hierro,
      ),
    // RA-27: sin refMin del laboratorio manda el umbral absoluto
    // habitual (200 pg/mL), no la estimación de la dieta.
    if (labB12 != null)
      labB12.valor < (labB12.refMin ?? 200)
          ? conLab(
              'vitamina_b12',
              labB12,
              true,
              'Vitamina B12 ${n(labB12.valor)} pg/mL, por debajo de ${labB12.refMin == null ? '200 pg/mL (umbral habitual)' : 'del rango del laboratorio'}',
            )
          : conLab(
              'vitamina_b12',
              labB12,
              false,
              'Vitamina B12 ${n(labB12.valor)} pg/mL, sin déficit según ${labB12.refMin == null ? 'el umbral habitual de 200 pg/mL' : 'el rango del laboratorio'}',
            )
    else
      e(
        'vitamina_b12',
        b12 < 50,
        'El plan aporta el ${b12.round()} % de la referencia.',
        'El plan aporta el ${b12.round()} % de la referencia.',
        cob: b12,
      ),
    // ARQ-23: proteína REAL del día frente al objetivo en gramos
    // (antes siempre «no indicado» mirando solo el % objetivo).
    () {
      final objetivoG = plan.kcalObjetivo * plan.pctProteina / 100 / 4;
      final cubre = proteinaRealDia >= objetivoG * 0.9;
      return e(
        'proteina',
        !cubre && !renal && !dialisis,
        'Proteína real del plan: ${proteinaRealDia.round()} g/día frente '
            'al objetivo de ${objetivoG.round()} g/día '
            '(${plan.pctProteina} % de ${plan.kcalObjetivo} kcal): un '
            'suplemento solo serviría para completar esa diferencia.'
            '${notaMedicacion('la proteína en polvo')}',
        renal
            ? 'Con ajuste renal, la proteína se limita a lo pautado '
                '(${proteinaRealDia.round()} g/día reales): no añadas '
                'proteína en polvo sin tu médico.'
            : 'Proteína real del plan: ${proteinaRealDia.round()} g/día, '
                'cubre el objetivo de ${objetivoG.round()} g/día.',
      );
    }(),
    e(
      'electrolitos',
      false,
      '',
      (renal || dialisis || potasioAlto)
          ? 'Con tu contexto renal/potasio, no uses electrolitos con potasio sin comentarlo con tu médico.${notaContexto()}'
          : 'No necesarios con tu dieta salvo ejercicio prolongado con mucho sudor.${notaContexto()}',
    ),
  ];
}

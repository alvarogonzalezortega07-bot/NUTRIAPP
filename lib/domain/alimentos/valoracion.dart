/// Valoración orientativa de la salubridad de un alimento («¿es bueno o
/// malo y por qué?»), con criterios oficiales y transparentes:
///
/// * Semáforo por 100 g / 100 ml de la guía de etiquetado frontal del Reino
///   Unido (Department of Health / FSA, 2016): grasa, grasa saturada,
///   azúcares y sal.
/// * Declaraciones nutricionales del Reglamento (CE) n.º 1924/2006: fuente
///   y alto contenido de fibra y de proteínas, bajo contenido de sal,
///   azúcares y grasa saturada.
/// * Aditivos, grupo NOVA y Nutri-Score solo cuando la fuente los aporta;
///   nunca se inventan.
///
/// Es orientativa: no diagnostica ni sustituye el consejo profesional.
library;

import 'base_completa.dart';

enum Nivel { bajo, medio, alto, sinDato }

enum Veredicto {
  recomendable('Recomendable'),
  moderacion('Con moderación'),
  ocasional('Consumo ocasional');

  const Veredicto(this.etiqueta);
  final String etiqueta;
}

class DatosValoracion {
  const DatosValoracion({
    required this.kcal,
    this.grasaG,
    this.saturadaG,
    this.monoinsaturadaG,
    this.poliinsaturadaG,
    this.azucaresG,
    this.sodioMg,
    this.fibraG,
    this.proteinaG,
    this.esBebida = false,
    this.aditivos,
    this.grupoNova,
    this.nutriScore,
    this.mediterraneoHabitual = false,
  });

  /// Valores por 100 g (o 100 ml si [esBebida]). null = sin dato.
  final double? kcal;
  final double? grasaG;
  final double? saturadaG;
  final double? monoinsaturadaG;
  final double? poliinsaturadaG;
  final double? azucaresG;
  final double? sodioMg;
  final double? fibraG;
  final double? proteinaG;
  final bool esBebida;

  /// Códigos de aditivos declarados (p. ej. «E330»). null = desconocido;
  /// lista vacía = sin aditivos declarados.
  final List<String>? aditivos;

  /// Clasificación NOVA (1–4) si la aporta la fuente.
  final int? grupoNova;

  /// Nutri-Score calculado por la fuente (a–e), si existe.
  final String? nutriScore;

  /// Alimento habitual de la dieta mediterránea en la base de NUTRIAPP.
  final bool mediterraneoHabitual;

  /// Sal = sodio × 2,5 (Reglamento (UE) n.º 1169/2011, anexo I).
  double? get salG => sodioMg == null ? null : sodioMg! / 1000 * 2.5;
}

class Motivo {
  const Motivo(this.texto, {required this.positivo});
  final String texto;
  final bool positivo;
}

class ValoracionSalud {
  const ValoracionSalud({
    required this.veredicto,
    required this.resumen,
    required this.motivos,
    required this.semaforo,
    required this.notas,
  });

  final Veredicto veredicto;

  /// Frase breve: veredicto y razón principal.
  final String resumen;
  final List<Motivo> motivos;

  /// Nivel de grasa, saturada, azúcares y sal (en ese orden de claves).
  final Map<String, Nivel> semaforo;
  final List<String> notas;

  static const fuentes = 'Criterios: semáforo FSA/Department of Health 2016 '
      '(por 100 g o 100 ml) y declaraciones del Reglamento (CE) 1924/2006. '
      'Valoración orientativa; no sustituye el consejo profesional.';
}

/// Umbrales (bajo ≤, alto >) por 100 g de alimento y por 100 ml de bebida.
const _umbralesAlimento = {
  'grasa': (3.0, 17.5),
  'saturada': (1.5, 5.0),
  'azucares': (5.0, 22.5),
  'sal': (0.3, 1.5),
};
const _umbralesBebida = {
  'grasa': (1.5, 8.75),
  'saturada': (0.75, 2.5),
  'azucares': (2.5, 11.25),
  'sal': (0.3, 0.75),
};

Nivel nivelDe(String clave, double? valor, {bool bebida = false}) {
  if (valor == null) return Nivel.sinDato;
  final (bajo, alto) = (bebida ? _umbralesBebida : _umbralesAlimento)[clave]!;
  if (valor <= bajo) return Nivel.bajo;
  if (valor > alto) return Nivel.alto;
  return Nivel.medio;
}

String _g(double v) => (v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1))
    .replaceAll('.', ',');

ValoracionSalud valorar(DatosValoracion d) {
  final b = d.esBebida;
  final u = b ? '100 ml' : '100 g';
  final semaforo = {
    'grasa': nivelDe('grasa', d.grasaG, bebida: b),
    'saturada': nivelDe('saturada', d.saturadaG, bebida: b),
    'azucares': nivelDe('azucares', d.azucaresG, bebida: b),
    'sal': nivelDe('sal', d.salG, bebida: b),
  };
  final motivos = <Motivo>[];
  final notas = <String>[];
  var rojos = 0;

  // Calidad de la grasa: si la grasa es mayoritariamente insaturada (≥ 60 %
  // mono + poli y saturada ≤ 1/3) y el alimento es bajo en sal (aceites,
  // frutos secos naturales, aguacate), su alto contenido no penaliza.
  final grasa = d.grasaG;
  final insat = (d.monoinsaturadaG ?? 0) + (d.poliinsaturadaG ?? 0);
  final grasaSaludable = grasa != null &&
      grasa > 0 &&
      d.monoinsaturadaG != null &&
      d.saturadaG != null &&
      insat / grasa >= 0.6 &&
      d.saturadaG! / grasa <= 1 / 3 &&
      semaforo['sal'] == Nivel.bajo;

  if (semaforo['grasa'] == Nivel.alto) {
    if (grasaSaludable) {
      motivos.add(
        Motivo(
          'Grasa abundante (${_g(grasa)} g/$u) pero mayoritariamente '
          'insaturada, como la del aceite de oliva o los frutos secos',
          positivo: true,
        ),
      );
    } else {
      rojos++;
      motivos.add(
        Motivo('Alto en grasa (${_g(grasa!)} g/$u)', positivo: false),
      );
    }
  }
  // ARQ-36: la grasa mayoritariamente insaturada excusa la grasa
  // TOTAL, nunca el rojo de saturada: un alimento con > 5 g/100 g de
  // saturada lo muestra aunque el resto de su grasa sea buena.
  if (semaforo['saturada'] == Nivel.alto) {
    rojos++;
    motivos.add(
      Motivo(
        'Alto en grasa saturada (${_g(d.saturadaG!)} g/$u)',
        positivo: false,
      ),
    );
  }
  if (semaforo['azucares'] == Nivel.alto) {
    rojos++;
    motivos.add(
      Motivo('Alto en azúcares (${_g(d.azucaresG!)} g/$u)', positivo: false),
    );
  }
  if (semaforo['sal'] == Nivel.alto) {
    rojos++;
    motivos.add(Motivo('Alto en sal (${_g(d.salG!)} g/$u)', positivo: false));
  }
  // Bebida azucarada: ≥ 80 % de la energía procede de azúcares (la OMS
  // recomienda limitar los azúcares libres). Cuenta como dos indicadores.
  final az = d.azucaresG;
  final energia = d.kcal;
  if (b &&
      az != null &&
      az > 5 &&
      energia != null &&
      energia > 0 &&
      az * 4 / energia >= 0.8) {
    rojos += 2;
    motivos.add(
      Motivo('Bebida azucarada (${_g(az)} g de azúcares/$u)', positivo: false),
    );
  }
  // Muy energético y salado (aperitivos, snacks).
  if (!b &&
      energia != null &&
      energia > 400 &&
      (semaforo['sal'] == Nivel.medio || semaforo['sal'] == Nivel.alto)) {
    rojos++;
    motivos.add(
      Motivo(
        'Muy energético y con sal añadida (${energia.round()} kcal/$u)',
        positivo: false,
      ),
    );
  }

  // Aspectos positivos (Reglamento (CE) 1924/2006).
  final kcal = d.kcal;
  final fibra = d.fibraG;
  if (fibra != null) {
    final por100kcal = (kcal != null && kcal > 0) ? fibra / kcal * 100 : 0.0;
    if (fibra >= 6 || por100kcal >= 3) {
      motivos.add(
        Motivo('Alto contenido de fibra (${_g(fibra)} g/$u)', positivo: true),
      );
    } else if (fibra >= 3 || por100kcal >= 1.5) {
      motivos.add(
        Motivo('Fuente de fibra (${_g(fibra)} g/$u)', positivo: true),
      );
    }
  }
  final prot = d.proteinaG;
  if (prot != null && kcal != null && kcal > 0) {
    final pct = prot * 4 / kcal * 100;
    if (pct >= 20) {
      motivos.add(
        Motivo(
          'Alto contenido de proteínas (${pct.round()} % de la energía)',
          positivo: true,
        ),
      );
    } else if (pct >= 12) {
      motivos.add(
        Motivo(
          'Fuente de proteínas (${pct.round()} % de la energía)',
          positivo: true,
        ),
      );
    }
  }
  if (d.sodioMg != null && d.sodioMg! <= 120) {
    motivos.add(const Motivo('Bajo en sal', positivo: true));
  }
  if (semaforo['azucares'] == Nivel.bajo) {
    motivos.add(const Motivo('Bajo en azúcares', positivo: true));
  }
  if (semaforo['saturada'] == Nivel.bajo) {
    motivos.add(const Motivo('Bajo en grasa saturada', positivo: true));
  }
  if (d.mediterraneoHabitual) {
    motivos.add(
      const Motivo(
        'Alimento habitual de la dieta mediterránea',
        positivo: true,
      ),
    );
  }

  // Procesado y aditivos (solo si la fuente lo aporta).
  final nova = d.grupoNova;
  if (nova == 4) {
    motivos.add(const Motivo('Ultraprocesado (grupo NOVA 4)', positivo: false));
  } else if (nova == 1) {
    motivos.add(
      const Motivo(
        'Sin procesar o mínimamente procesado (NOVA 1)',
        positivo: true,
      ),
    );
  }
  final aditivos = d.aditivos;
  if (aditivos == null) {
    notas.add('Sin datos de aditivos en esta fuente.');
  } else if (aditivos.isEmpty) {
    motivos.add(const Motivo('Sin aditivos declarados', positivo: true));
  } else {
    motivos.add(
      Motivo(
        'Contiene ${aditivos.length} aditivo${aditivos.length == 1 ? '' : 's'}: '
        '${aditivos.take(8).join(', ')}${aditivos.length > 8 ? '…' : ''}',
        positivo: false,
      ),
    );
    notas.add(
      'Los aditivos autorizados en la UE han sido evaluados por la '
      'EFSA; se indican para que puedas elegir productos más sencillos.',
    );
  }
  if (d.nutriScore != null) {
    notas.add(
      'Nutri-Score del fabricante/base: ${d.nutriScore!.toUpperCase()}.',
    );
  }
  if (kcal != null && kcal > 400 && !b && semaforo['sal'] == Nivel.bajo) {
    notas.add('Muy energético (${kcal.round()} kcal/$u): cuida la ración.');
  }
  if (semaforo.values.contains(Nivel.sinDato)) {
    notas.add(
      'Algunos valores no figuran en la fuente; la valoración es '
      'parcial.',
    );
  }

  final Veredicto veredicto;
  if (rojos >= 2 || (nova == 4 && rojos >= 1)) {
    veredicto = Veredicto.ocasional;
  } else if (rojos == 1 || nova == 4) {
    veredicto = Veredicto.moderacion;
  } else {
    veredicto = Veredicto.recomendable;
  }

  final negativos = motivos.where((m) => !m.positivo).toList();
  final positivos = motivos.where((m) => m.positivo).toList();
  final razon = switch (veredicto) {
    Veredicto.recomendable => positivos.isNotEmpty
        ? positivos.first.texto.toLowerCase()
        : 'sin nutrientes críticos en exceso',
    _ => negativos.isEmpty
        ? 'con nutrientes críticos en exceso'
        : negativos.first.texto.toLowerCase(),
  };
  // Positivos primero si es recomendable; negativos primero en otro caso.
  final ordenados = veredicto == Veredicto.recomendable
      ? [...positivos, ...negativos]
      : [...negativos, ...positivos];
  return ValoracionSalud(
    veredicto: veredicto,
    resumen: '${veredicto.etiqueta}: $razon.',
    motivos: ordenados,
    semaforo: semaforo,
    notas: notas,
  );
}

/// Extrae los datos de la base completa (USDA): sin aditivos ni NOVA.
DatosValoracion datosDeBaseCompleta(BaseCompleta base, AlimentoCompleto a) =>
    DatosValoracion(
      kcal: base.valor(a, 'kcal'),
      grasaG: base.valor(a, 'grasa_g'),
      saturadaG: base.valor(a, 'grasa_saturada_g'),
      monoinsaturadaG: base.valor(a, 'grasa_monoinsaturada_g'),
      poliinsaturadaG: base.valor(a, 'grasa_poliinsaturada_g'),
      azucaresG: base.valor(a, 'azucares_g'),
      sodioMg: base.valor(a, 'sodio_mg'),
      fibraG: base.valor(a, 'fibra_g'),
      proteinaG: base.valor(a, 'proteina_g'),
      esBebida: a.categoria.startsWith('Bebidas'),
      mediterraneoHabitual: a.frecuencia == 3,
    );

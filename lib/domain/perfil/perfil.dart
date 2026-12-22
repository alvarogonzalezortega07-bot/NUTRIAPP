/// Perfil nutricional persistente (módulo 02). Dart puro.
library;

import '../alimentos/alimento.dart';
import '../motor/modelos.dart';

enum Objetivo {
  bajarPeso('Bajar peso'),
  subirPeso('Subir peso'),
  ganarMusculo('Ganar músculo'),
  tonificar('Tonificar'),
  recomposicion('Recomposición');

  const Objetivo(this.etiqueta);
  final String etiqueta;
}

/// Tipo de entrenamiento habitual (cuestionario del perfil).
enum TipoEntrenamiento {
  ninguno('Sin entrenamiento'),
  fuerza('Fuerza / pesas'),
  resistencia('Resistencia / cardio'),
  mixto('Mixto (fuerza + cardio)'),
  equipo('Deporte de equipo'),
  operativo('Preparación física profesional');

  const TipoEntrenamiento(this.etiqueta);
  final String etiqueta;
}

/// Distingue gustos, exclusiones voluntarias y restricciones clínicas.
enum TipoInstruccion {
  gusto('Gusto'),
  exclusionVoluntaria('Exclusión voluntaria'),
  restriccionClinica('Restricción clínica');

  const TipoInstruccion(this.etiqueta);
  final String etiqueta;
}

class InstruccionPersonal {
  const InstruccionPersonal({
    required this.id,
    required this.texto,
    required this.tipo,
    required this.permanente,
  });

  final String id;
  final String texto;
  final TipoInstruccion tipo;
  final bool permanente;

  Map<String, Object?> aJson() => {
        'id': id,
        'texto': texto,
        'tipo': tipo.name,
        'permanente': permanente,
      };

  static InstruccionPersonal deJson(Map<String, Object?> j) =>
      InstruccionPersonal(
        id: j['id']! as String,
        texto: j['texto']! as String,
        tipo: TipoInstruccion.values.byName(j['tipo']! as String),
        permanente: j['permanente']! as bool,
      );
}

/// Todos los campos son opcionales: no se exigen todos para un plan básico.
class PerfilNutricional {
  const PerfilNutricional({
    this.edad,
    this.sexo,
    this.alturaCm,
    this.pesoKg,
    this.masaLibreGrasaKg,
    this.actividad = NivelActividad.moderado,
    this.objetivo,
    this.numeroComidas = 4,
    this.sesionesSemana = 3,
    this.tipoEntrenamiento,
    this.turnosRotatorios = false,
    this.interesAyuno = false,
    this.instrucciones = const [],
    this.alergias = const {},
    this.intolerancias = const {},
  });

  static const versionEsquema = 2;

  final int? edad;
  final Sexo? sexo;
  final double? alturaCm;
  final double? pesoKg;
  final double? masaLibreGrasaKg;
  final NivelActividad actividad;
  final Objetivo? objetivo;
  final int numeroComidas;
  final int sesionesSemana;
  final TipoEntrenamiento? tipoEntrenamiento;
  final bool turnosRotatorios;
  final bool interesAyuno;
  final List<InstruccionPersonal> instrucciones;

  /// Alergias confirmadas: restricción estricta, nunca se ignoran.
  final Set<Alergeno> alergias;

  /// Intolerancias diagnosticadas: también se excluyen del plan.
  final Set<Alergeno> intolerancias;

  /// Todo lo que el generador debe excluir.
  Set<Alergeno> get alergenosExcluidos => {...alergias, ...intolerancias};

  /// Datos corporales listos para el motor, o null si falta alguno esencial.
  DatosCorporales? get datosCorporales {
    final e = edad, s = sexo, a = alturaCm, p = pesoKg;
    if (e == null || s == null || a == null || p == null) return null;
    return DatosCorporales(
      pesoKg: p,
      alturaCm: a,
      edad: e,
      sexo: s,
      masaLibreGrasaKg: masaLibreGrasaKg,
    );
  }

  PerfilNutricional copiar({
    int? Function()? edad,
    Sexo? Function()? sexo,
    double? Function()? alturaCm,
    double? Function()? pesoKg,
    double? Function()? masaLibreGrasaKg,
    NivelActividad? actividad,
    Objetivo? Function()? objetivo,
    int? numeroComidas,
    int? sesionesSemana,
    TipoEntrenamiento? Function()? tipoEntrenamiento,
    bool? turnosRotatorios,
    bool? interesAyuno,
    List<InstruccionPersonal>? instrucciones,
    Set<Alergeno>? alergias,
    Set<Alergeno>? intolerancias,
  }) {
    return PerfilNutricional(
      edad: edad != null ? edad() : this.edad,
      sexo: sexo != null ? sexo() : this.sexo,
      alturaCm: alturaCm != null ? alturaCm() : this.alturaCm,
      pesoKg: pesoKg != null ? pesoKg() : this.pesoKg,
      masaLibreGrasaKg:
          masaLibreGrasaKg != null ? masaLibreGrasaKg() : this.masaLibreGrasaKg,
      actividad: actividad ?? this.actividad,
      objetivo: objetivo != null ? objetivo() : this.objetivo,
      numeroComidas: numeroComidas ?? this.numeroComidas,
      sesionesSemana: sesionesSemana ?? this.sesionesSemana,
      tipoEntrenamiento: tipoEntrenamiento != null
          ? tipoEntrenamiento()
          : this.tipoEntrenamiento,
      turnosRotatorios: turnosRotatorios ?? this.turnosRotatorios,
      interesAyuno: interesAyuno ?? this.interesAyuno,
      instrucciones: instrucciones ?? this.instrucciones,
      alergias: alergias ?? this.alergias,
      intolerancias: intolerancias ?? this.intolerancias,
    );
  }

  Map<String, Object?> aJson() => {
        'version': versionEsquema,
        'edad': edad,
        'sexo': sexo?.name,
        'alturaCm': alturaCm,
        'pesoKg': pesoKg,
        'masaLibreGrasaKg': masaLibreGrasaKg,
        'actividad': actividad.name,
        'objetivo': objetivo?.name,
        'numeroComidas': numeroComidas,
        'sesionesSemana': sesionesSemana,
        'tipoEntrenamiento': tipoEntrenamiento?.name,
        'turnosRotatorios': turnosRotatorios,
        'interesAyuno': interesAyuno,
        'instrucciones': [for (final i in instrucciones) i.aJson()],
        'alergias': [for (final a in alergias) a.name],
        'intolerancias': [for (final a in intolerancias) a.name],
      };

  static PerfilNutricional deJson(Map<String, Object?> j) {
    final sexo = j['sexo'] as String?;
    final objetivo = j['objetivo'] as String?;
    final lista = (j['instrucciones'] as List<Object?>?) ?? const [];
    Set<Alergeno> conjunto(String clave) => {
          for (final a in (j[clave] as List<Object?>?) ?? const [])
            Alergeno.values.byName(a! as String),
        };
    return PerfilNutricional(
      edad: (j['edad'] as num?)?.toInt(),
      sexo: sexo == null ? null : Sexo.values.byName(sexo),
      alturaCm: (j['alturaCm'] as num?)?.toDouble(),
      pesoKg: (j['pesoKg'] as num?)?.toDouble(),
      masaLibreGrasaKg: (j['masaLibreGrasaKg'] as num?)?.toDouble(),
      actividad: NivelActividad.values.byName(
        (j['actividad'] as String?) ?? NivelActividad.moderado.name,
      ),
      objetivo: objetivo == null ? null : Objetivo.values.byName(objetivo),
      numeroComidas: (j['numeroComidas'] as num?)?.toInt() ?? 4,
      sesionesSemana: (j['sesionesSemana'] as num?)?.toInt() ?? 3,
      tipoEntrenamiento: TipoEntrenamiento.values
          .where((t) => t.name == j['tipoEntrenamiento'])
          .firstOrNull,
      turnosRotatorios: (j['turnosRotatorios'] as bool?) ?? false,
      interesAyuno: (j['interesAyuno'] as bool?) ?? false,
      instrucciones: [
        for (final i in lista)
          InstruccionPersonal.deJson(
            (i! as Map<Object?, Object?>).cast<String, Object?>(),
          ),
      ],
      alergias: conjunto('alergias'),
      intolerancias: conjunto('intolerancias'),
    );
  }
}

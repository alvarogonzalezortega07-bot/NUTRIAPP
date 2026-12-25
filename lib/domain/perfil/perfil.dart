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

  static InstruccionPersonal deJson(Map<String, Object?> j) {
    final i = intentarDeJson(j);
    if (i == null) {
      throw const FormatException('Instrucción personal sin id o texto.');
    }
    return i;
  }

  /// Lector tolerante (ARQ-27): registro malformado -> null (cuarentena
  /// de ese registro, no del perfil entero). Un `tipo` desconocido (de
  /// una versión futura) cae a [TipoInstruccion.restriccionClinica], el
  /// fallback más protector: nunca se degrada a gusto.
  static InstruccionPersonal? intentarDeJson(Object? valor) {
    if (valor is! Map) return null;
    final j = valor.cast<String, Object?>();
    final id = j['id'], texto = j['texto'];
    if (id is! String || texto is! String) return null;
    return InstruccionPersonal(
      id: id,
      texto: texto,
      tipo: enumPorNombre(TipoInstruccion.values, j['tipo']) ??
          TipoInstruccion.restriccionClinica,
      permanente: j['permanente'] == true,
    );
  }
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
    this.alergenosDesconocidos = const {},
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

  /// Nombres de alérgenos de una versión futura que esta no conoce
  /// (ARQ-27, cuarentena): se conservan y se reemiten en `alergias` al
  /// serializar para no perder la exclusión en silencio; una versión
  /// que los conozca los recuperará. Mientras no estén vacíos, el
  /// generador no puede garantizar la exclusión: debe bloquear/avisar
  /// (pendiente de conectar en el generador, fuera de este bloque).
  final Set<String> alergenosDesconocidos;

  /// Todo lo que el generador debe excluir.
  Set<Alergeno> get alergenosExcluidos => {...alergias, ...intolerancias};

  /// Datos corporales listos para el motor, o null si falta alguno esencial.
  DatosCorporales? get datosCorporales {
    final e = edad, s = sexo, a = alturaCm, p = pesoKg;
    if (e == null || s == null || a == null || p == null) return null;
    // ARQ-08: un NaN/Infinity en memoria tampoco llega al motor.
    if (!a.isFinite || !p.isFinite) return null;
    final mlg = masaLibreGrasaKg;
    if (mlg != null && !mlg.isFinite) return null;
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
    Set<String>? alergenosDesconocidos,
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
      alergenosDesconocidos:
          alergenosDesconocidos ?? this.alergenosDesconocidos,
    );
  }

  /// Esquema 2 (ARQ-27). Se emite `esquema` y, por compatibilidad con
  /// lectores anteriores, también `version` con el mismo valor. Las
  /// listas de conjuntos van ordenadas (serialización canónica).
  Map<String, Object?> aJson() => {
        'esquema': versionEsquema,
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
        'alergias': [
          for (final a in alergias) a.name,
          ...alergenosDesconocidos,
        ]..sort(),
        'intolerancias': [for (final a in intolerancias) a.name]..sort(),
      };

  /// Lector tolerante y migraciones (ARQ-08/ARQ-27):
  /// - v1 (sin `esquema`/`version`, campos nuevos ausentes) -> v2 con
  ///   valores por defecto; al re-serializar ya sale con `esquema: 2`.
  /// - Esquema futuro (>2): se lee lo conocido; enums desconocidos caen
  ///   a fallback seguro (sexo/objetivo/entrenamiento -> null, actividad
  ///   -> moderado) y los alérgenos desconocidos van a cuarentena
  ///   ([alergenosDesconocidos]), sin tumbar el perfil.
  /// - Números no finitos (NaN/Infinity, también como texto) se sanean
  ///   a null/default: nunca contaminan el motor ni la huella.
  static PerfilNutricional deJson(Map<String, Object?> j) {
    final desconocidos = <String>{};
    Set<Alergeno> conjunto(String clave) {
      final salida = <Alergeno>{};
      final lista = j[clave];
      if (lista is List) {
        for (final a in lista) {
          final conocido = enumPorNombre(Alergeno.values, a);
          if (conocido != null) {
            salida.add(conocido);
          } else if (a is String && a.isNotEmpty) {
            desconocidos.add(a);
          }
        }
      }
      return salida;
    }

    final alergias = conjunto('alergias');
    final intolerancias = conjunto('intolerancias');
    final listaInstrucciones = j['instrucciones'];
    return PerfilNutricional(
      edad: enteroFinito(j['edad']),
      sexo: enumPorNombre(Sexo.values, j['sexo']),
      alturaCm: numeroFinito(j['alturaCm']),
      pesoKg: numeroFinito(j['pesoKg']),
      masaLibreGrasaKg: numeroFinito(j['masaLibreGrasaKg']),
      actividad: enumPorNombre(NivelActividad.values, j['actividad']) ??
          NivelActividad.moderado,
      objetivo: enumPorNombre(Objetivo.values, j['objetivo']),
      numeroComidas: enteroFinito(j['numeroComidas']) ?? 4,
      sesionesSemana: enteroFinito(j['sesionesSemana']) ?? 3,
      tipoEntrenamiento:
          enumPorNombre(TipoEntrenamiento.values, j['tipoEntrenamiento']),
      turnosRotatorios: j['turnosRotatorios'] == true,
      interesAyuno: j['interesAyuno'] == true,
      instrucciones: [
        if (listaInstrucciones is List)
          for (final i in listaInstrucciones)
            if (InstruccionPersonal.intentarDeJson(i) case final ins?) ins,
      ],
      alergias: alergias,
      intolerancias: intolerancias,
      alergenosDesconocidos: desconocidos,
    );
  }
}

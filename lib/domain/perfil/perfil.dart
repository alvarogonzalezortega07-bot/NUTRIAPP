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
    this.fechaNacimiento,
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
    this.embarazo = false,
    this.lactancia = false,
    this.instrucciones = const [],
    this.alergias = const {},
    this.intolerancias = const {},
    this.alergenosDesconocidos = const {},
  });

  /// Esquema 3 (ARQ-17): añade `fecha_nacimiento`; la edad se deriva
  /// de ella y envejece sola. Esquema 2 y anteriores solo traían
  /// `edad` estática: se lee tal cual (no se inventa una fecha) y el
  /// usuario puede indicar su fecha en PERFIL cuando quiera.
  static const versionEsquema = 3;

  /// Edad declarada (legado). Si hay [fechaNacimiento], la edad
  /// vigente es la derivada ([edadEn]) y este campo es solo la foto
  /// del momento de guardarla.
  final int? edad;

  /// Fecha de nacimiento (ARQ-17): fuente de la edad derivada para
  /// TMB y referencias EFSA. Null en perfiles antiguos.
  final DateTime? fechaNacimiento;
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

  /// RA-10: cribado de embarazo/lactancia. Campos opcionales
  /// añadidos al esquema 3 (solo se emiten si son true): un perfil
  /// antiguo se lee con false y uno nuevo lo lee una versión
  /// anterior ignorando las claves, sin romper compatibilidad.
  /// Con alguno activo no se aplica déficit calórico ni ayuno.
  final bool embarazo;
  final bool lactancia;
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

  /// Edad cumplida en [fecha] (por defecto hoy): derivada de la
  /// fecha de nacimiento si existe; si no, la edad declarada.
  int? edadEn([DateTime? fecha]) {
    final nacimiento = fechaNacimiento;
    if (nacimiento == null) return edad;
    final hoy = fecha ?? DateTime.now();
    var anos = hoy.year - nacimiento.year;
    final cumpleEsteAno = hoy.month > nacimiento.month ||
        (hoy.month == nacimiento.month && hoy.day >= nacimiento.day);
    if (!cumpleEsteAno) anos--;
    return anos;
  }

  /// Datos corporales listos para el motor, o null si falta alguno esencial.
  DatosCorporales? get datosCorporales => datosCorporalesEn();

  /// Como [datosCorporales] pero con la edad derivada en [fecha].
  DatosCorporales? datosCorporalesEn([DateTime? fecha]) {
    final e = edadEn(fecha), s = sexo, a = alturaCm, p = pesoKg;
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
    DateTime? Function()? fechaNacimiento,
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
    bool? embarazo,
    bool? lactancia,
    List<InstruccionPersonal>? instrucciones,
    Set<Alergeno>? alergias,
    Set<Alergeno>? intolerancias,
    Set<String>? alergenosDesconocidos,
  }) {
    return PerfilNutricional(
      edad: edad != null ? edad() : this.edad,
      fechaNacimiento:
          fechaNacimiento != null ? fechaNacimiento() : this.fechaNacimiento,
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
      embarazo: embarazo ?? this.embarazo,
      lactancia: lactancia ?? this.lactancia,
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
        // Con fecha de nacimiento se emite la edad derivada de hoy:
        // un lector antiguo ve la edad vigente y la huella de
        // contexto cambia al cumplir años (ARQ-17).
        'edad': edadEn(),
        if (fechaNacimiento != null)
          'fecha_nacimiento':
              '${fechaNacimiento!.year.toString().padLeft(4, '0')}-'
                  '${fechaNacimiento!.month.toString().padLeft(2, '0')}-'
                  '${fechaNacimiento!.day.toString().padLeft(2, '0')}',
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
        if (embarazo) 'embarazo': true,
        if (lactancia) 'lactancia': true,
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
    final fechaTexto = j['fecha_nacimiento'];
    final nacimiento =
        fechaTexto is String ? DateTime.tryParse(fechaTexto) : null;
    return PerfilNutricional(
      edad: enteroFinito(j['edad']),
      // Fecha futura o imposible: se descarta (queda la edad
      // declarada); nunca una edad negativa derivada.
      fechaNacimiento:
          (nacimiento != null && !nacimiento.isAfter(DateTime.now()))
              ? DateTime(nacimiento.year, nacimiento.month, nacimiento.day)
              : null,
      sexo: enumPorNombre(Sexo.values, j['sexo']),
      alturaCm: numeroFinito(j['alturaCm']),
      pesoKg: numeroFinito(j['pesoKg']),
      masaLibreGrasaKg: numeroFinito(j['masaLibreGrasaKg']),
      actividad: enumPorNombre(NivelActividad.values, j['actividad']) ??
          NivelActividad.moderado,
      objetivo: enumPorNombre(Objetivo.values, j['objetivo']),
      // ARQ-12: un perfil restaurado con 6 comidas rompía el
      // SegmentedButton/Slider por assert. Se acota al rango que la
      // interfaz y el generador soportan (3–5 comidas, 0–14 sesiones).
      numeroComidas: (enteroFinito(j['numeroComidas']) ?? 4).clamp(3, 5),
      sesionesSemana: (enteroFinito(j['sesionesSemana']) ?? 3).clamp(0, 14),
      tipoEntrenamiento:
          enumPorNombre(TipoEntrenamiento.values, j['tipoEntrenamiento']),
      turnosRotatorios: j['turnosRotatorios'] == true,
      interesAyuno: j['interesAyuno'] == true,
      embarazo: j['embarazo'] == true,
      lactancia: j['lactancia'] == true,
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

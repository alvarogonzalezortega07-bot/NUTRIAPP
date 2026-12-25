/// Modelos del plan de dieta (módulo 04). Dart puro, serializable.
library;

import '../alimentos/alimento.dart';
import '../motor/modelos.dart';

enum TipoComida {
  desayuno('Desayuno'),
  mediaManana('Media mañana'),
  almuerzo('Almuerzo'),
  merienda('Merienda'),
  cena('Cena');

  const TipoComida(this.etiqueta);
  final String etiqueta;
}

class Racion {
  const Racion({
    required this.alimentoId,
    required this.nombre,
    required this.gramos,
    required this.nutrientes,
  });

  final String alimentoId;
  final String nombre;
  final double gramos;
  final Nutrientes nutrientes;

  Map<String, Object?> aJson() => {
        'alimento': alimentoId,
        'nombre': nombre,
        'gramos': gramos,
        'nutrientes': nutrientes.aJson(),
      };

  static Racion deJson(Map<String, Object?> j) {
    final r = intentarDeJson(j);
    if (r == null) {
      throw const FormatException('Ración corrupta o no finita.');
    }
    return r;
  }

  /// Lector tolerante (ARQ-08/ARQ-27): ración malformada o con gramos/
  /// nutrientes no finitos -> null (cuarentena de esa ración).
  static Racion? intentarDeJson(Object? valor) {
    if (valor is! Map) return null;
    final j = valor.cast<String, Object?>();
    final alimento = j['alimento'], nombre = j['nombre'];
    final gramos = numeroFinito(j['gramos']);
    final nutrientesJson = j['nutrientes'];
    if (alimento is! String ||
        nombre is! String ||
        gramos == null ||
        nutrientesJson is! Map) {
      return null;
    }
    final n = nutrientesJson.cast<String, Object?>();
    final kcal = numeroFinito(n['kcal']);
    final proteina = numeroFinito(n['proteina_g']);
    final grasa = numeroFinito(n['grasa_g']);
    final carbos = numeroFinito(n['carbohidratos_g']);
    if (kcal == null || proteina == null || grasa == null || carbos == null) {
      return null;
    }
    return Racion(
      alimentoId: alimento,
      nombre: nombre,
      gramos: gramos,
      nutrientes: Nutrientes(
        kcal: kcal,
        proteinaG: proteina,
        grasaG: grasa,
        carbohidratosG: carbos,
        fibraG: numeroFinito(n['fibra_g']),
      ),
    );
  }
}

class Alternativa {
  const Alternativa({required this.raciones});

  final List<Racion> raciones;

  Nutrientes get totales =>
      raciones.fold(Nutrientes.cero, (a, r) => a + r.nutrientes);

  Map<String, Object?> aJson() => {
        'raciones': [for (final r in raciones) r.aJson()],
      };

  /// Tolerante: las raciones corruptas se ponen en cuarentena sin
  /// tumbar la alternativa ni el plan (ARQ-27).
  static Alternativa deJson(Map<String, Object?> j) => Alternativa(
        raciones: [
          if (j['raciones'] is List)
            for (final r in j['raciones']! as List<Object?>)
              if (Racion.intentarDeJson(r) case final racion?) racion,
        ],
      );
}

class ComidaPlan {
  const ComidaPlan({
    required this.tipo,
    required this.kcalObjetivo,
    required this.alternativas,
  });

  final TipoComida tipo;
  final int kcalObjetivo;
  final List<Alternativa> alternativas;

  Map<String, Object?> aJson() => {
        'tipo': tipo.name,
        'kcal_objetivo': kcalObjetivo,
        'alternativas': [for (final a in alternativas) a.aJson()],
      };

  static ComidaPlan deJson(Map<String, Object?> j) {
    final c = intentarDeJson(j);
    if (c == null) {
      throw const FormatException('Comida de tipo desconocido o corrupta.');
    }
    return c;
  }

  /// Tolerante (ARQ-27): un `tipo` de una versión futura -> null
  /// (cuarentena de esa comida; el resto del plan se conserva, no se
  /// inventa una comida sustituta).
  static ComidaPlan? intentarDeJson(Object? valor) {
    if (valor is! Map) return null;
    final j = valor.cast<String, Object?>();
    final tipo = enumPorNombre(TipoComida.values, j['tipo']);
    if (tipo == null) return null;
    return ComidaPlan(
      tipo: tipo,
      kcalObjetivo: enteroFinito(j['kcal_objetivo']) ?? 0,
      alternativas: [
        if (j['alternativas'] is List)
          for (final a in j['alternativas']! as List<Object?>)
            if (a is Map) Alternativa.deJson(a.cast<String, Object?>()),
      ],
    );
  }
}

/// Plan mensual validado por el motor. Las versiones del mismo mes nunca
/// se sobrescriben.
class PlanMensual {
  const PlanMensual({
    required this.anio,
    required this.mes,
    required this.version,
    required this.creado,
    required this.kcalObjetivo,
    required this.pctProteina,
    required this.pctGrasa,
    required this.pctCarbohidratos,
    required this.comidas,
    required this.avisos,
    required this.fuenteDatos,
    required this.modo,
    this.alergenosExcluidos = const {},
    this.cambios = const [],
    this.personalizacion = const [],
    this.huellaContexto,
    this.contextoUsado = const [],
    this.modoAlternativoLocal = false,
    this.pendientesConfirmacion = const [],
    this.documentosUsados = const [],
    this.alergenosDesconocidos = const {},
  });

  static const versionEsquema = 3;

  /// Ajustes aplicados a partir de los informes clínicos analizados (vacío
  /// si el plan solo usa el perfil).
  final List<String> personalizacion;

  final int anio;
  final int mes;
  final int version;
  final DateTime creado;
  final int kcalObjetivo;
  final int pctProteina;
  final int pctGrasa;
  final int pctCarbohidratos;
  final List<ComidaPlan> comidas;
  final List<String> avisos;
  final String fuenteDatos;

  /// «autonomo» (motor sin IA) o «inteligente» (perfil enriquecido por IA).
  final String modo;

  /// Alérgenos excluidos al generar (alergias e intolerancias del perfil).
  final Set<Alergeno> alergenosExcluidos;

  /// Historial de ediciones (sustituciones) respecto a la versión anterior.
  final List<String> cambios;

  /// Huella del contexto (perfil, informes, evolución) con el que se generó.
  final String? huellaContexto;
  final List<String> contextoUsado;
  final bool modoAlternativoLocal;
  final List<String> pendientesConfirmacion;
  final List<String> documentosUsados;

  /// Alérgenos excluidos de una versión futura (ARQ-27, cuarentena):
  /// se conservan y se reemiten en `alergenos_excluidos`.
  final Set<String> alergenosDesconocidos;

  String get id => '${anio}_${mes.toString().padLeft(2, '0')}_v$version';

  /// Opción que toca en [fecha] para una comida con [numeroOpciones]
  /// alternativas (ARQ-24): rotación por fecha absoluta (días desde
  /// época), no por día del mes, para que vista, compra y cobertura
  /// coincidan también al cambiar de mes. Sin opciones devuelve 0
  /// (ARQ-36: antes dividía por cero).
  static int opcionEnFecha(DateTime fecha, int numeroOpciones) {
    if (numeroOpciones <= 0) return 0;
    final diaAbsoluto = DateTime.utc(fecha.year, fecha.month, fecha.day)
            .millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return diaAbsoluto % numeroOpciones;
  }

  PlanMensual conMetadatos({
    String? huellaContexto,
    List<String>? contextoUsado,
    bool? modoAlternativoLocal,
    List<String>? pendientesConfirmacion,
    List<String>? documentosUsados,
    List<String>? avisos,
    String? modo,
  }) =>
      PlanMensual(
        anio: anio,
        mes: mes,
        version: version,
        creado: creado,
        kcalObjetivo: kcalObjetivo,
        pctProteina: pctProteina,
        pctGrasa: pctGrasa,
        pctCarbohidratos: pctCarbohidratos,
        comidas: comidas,
        avisos: avisos ?? this.avisos,
        fuenteDatos: fuenteDatos,
        modo: modo ?? this.modo,
        alergenosExcluidos: alergenosExcluidos,
        cambios: cambios,
        personalizacion: personalizacion,
        huellaContexto: huellaContexto ?? this.huellaContexto,
        contextoUsado: contextoUsado ?? this.contextoUsado,
        modoAlternativoLocal: modoAlternativoLocal ?? this.modoAlternativoLocal,
        pendientesConfirmacion:
            pendientesConfirmacion ?? this.pendientesConfirmacion,
        documentosUsados: documentosUsados ?? this.documentosUsados,
        alergenosDesconocidos: alergenosDesconocidos,
      );

  Map<String, Object?> aJson() => {
        'esquema': versionEsquema,
        'anio': anio,
        'mes': mes,
        'version': version,
        'creado': creado.toIso8601String(),
        'kcal_objetivo': kcalObjetivo,
        'pct_proteina': pctProteina,
        'pct_grasa': pctGrasa,
        'pct_carbohidratos': pctCarbohidratos,
        'comidas': [for (final c in comidas) c.aJson()],
        'avisos': avisos,
        'fuente_datos': fuenteDatos,
        'modo': modo,
        'alergenos_excluidos': [
          for (final a in alergenosExcluidos) a.name,
          ...alergenosDesconocidos,
        ]..sort(),
        'cambios': cambios,
        if (personalizacion.isNotEmpty) 'personalizacion': personalizacion,
        if (huellaContexto != null) 'huella_contexto': huellaContexto,
        if (contextoUsado.isNotEmpty) 'contexto_usado': contextoUsado,
        if (modoAlternativoLocal) 'modo_local': true,
        if (pendientesConfirmacion.isNotEmpty)
          'pendientes_confirmacion': pendientesConfirmacion,
        if (documentosUsados.isNotEmpty) 'documentos_usados': documentosUsados,
      };

  /// Nueva versión con una ración sustituida. La versión original no se
  /// modifica (se archiva intacta).
  PlanMensual conRacion({
    required int comida,
    required int alternativa,
    required int indice,
    required Racion racion,
    required int version,
    required DateTime ahora,
    required String cambio,
  }) =>
      PlanMensual(
        anio: anio,
        mes: mes,
        version: version,
        creado: ahora,
        kcalObjetivo: kcalObjetivo,
        pctProteina: pctProteina,
        pctGrasa: pctGrasa,
        pctCarbohidratos: pctCarbohidratos,
        comidas: [
          for (var c = 0; c < comidas.length; c++)
            c != comida
                ? comidas[c]
                : ComidaPlan(
                    tipo: comidas[c].tipo,
                    kcalObjetivo: comidas[c].kcalObjetivo,
                    alternativas: [
                      for (var a = 0; a < comidas[c].alternativas.length; a++)
                        a != alternativa
                            ? comidas[c].alternativas[a]
                            : Alternativa(
                                raciones: [
                                  for (var r = 0;
                                      r <
                                          comidas[c]
                                              .alternativas[a]
                                              .raciones
                                              .length;
                                      r++)
                                    r == indice
                                        ? racion
                                        : comidas[c]
                                            .alternativas[a]
                                            .raciones[r],
                                ],
                              ),
                    ],
                  ),
        ],
        avisos: avisos,
        fuenteDatos: fuenteDatos,
        modo: modo,
        alergenosExcluidos: alergenosExcluidos,
        cambios: [...cambios, cambio],
        personalizacion: personalizacion,
        huellaContexto: huellaContexto,
        contextoUsado: contextoUsado,
        modoAlternativoLocal: modoAlternativoLocal,
        pendientesConfirmacion: pendientesConfirmacion,
        documentosUsados: documentosUsados,
        alergenosDesconocidos: alergenosDesconocidos,
      );

  /// Lector tolerante y migraciones (ARQ-08/ARQ-27):
  /// - v1/v2 (sin `esquema` o con campos ausentes) -> se lee con
  ///   valores por defecto y al re-serializar sale `esquema: 3`.
  /// - Esquema futuro: comida de tipo desconocido y ración corrupta en
  ///   cuarentena; alérgenos desconocidos conservados en
  ///   [alergenosDesconocidos]; textos no-cadena se descartan.
  /// - La identidad del plan (año/mes/versión/fecha/kcal/macros) sí es
  ///   obligatoria y finita: si falta, [FormatException] para que el
  ///   repositorio ponga en cuarentena ese plan, no un TypeError.
  static PlanMensual deJson(Map<String, Object?> j) {
    int requerido(String clave) {
      final v = enteroFinito(j[clave]);
      if (v == null) {
        throw FormatException('Plan sin $clave finito.');
      }
      return v;
    }

    List<String> textos(String clave) => [
          if (j[clave] is List)
            for (final e in j[clave]! as List<Object?>)
              if (e is String) e,
        ];

    final creadoTexto = j['creado'];
    final creado =
        creadoTexto is String ? DateTime.tryParse(creadoTexto) : null;
    if (creado == null) {
      throw const FormatException('Plan sin fecha de creación válida.');
    }
    final desconocidos = <String>{};
    final excluidos = <Alergeno>{};
    if (j['alergenos_excluidos'] is List) {
      for (final a in j['alergenos_excluidos']! as List<Object?>) {
        final conocido = enumPorNombre(Alergeno.values, a);
        if (conocido != null) {
          excluidos.add(conocido);
        } else if (a is String && a.isNotEmpty) {
          desconocidos.add(a);
        }
      }
    }
    final fuente = j['fuente_datos'], modo = j['modo'];
    final huella = j['huella_contexto'];
    return PlanMensual(
      anio: requerido('anio'),
      mes: requerido('mes'),
      version: requerido('version'),
      creado: creado,
      kcalObjetivo: requerido('kcal_objetivo'),
      pctProteina: requerido('pct_proteina'),
      pctGrasa: requerido('pct_grasa'),
      pctCarbohidratos: requerido('pct_carbohidratos'),
      comidas: [
        if (j['comidas'] is List)
          for (final c in j['comidas']! as List<Object?>)
            if (ComidaPlan.intentarDeJson(c) case final comida?) comida,
      ],
      avisos: textos('avisos'),
      fuenteDatos: fuente is String ? fuente : '',
      modo: modo is String ? modo : 'autonomo',
      alergenosExcluidos: excluidos,
      cambios: textos('cambios'),
      personalizacion: textos('personalizacion'),
      huellaContexto: huella is String ? huella : null,
      contextoUsado: textos('contexto_usado'),
      modoAlternativoLocal: j['modo_local'] == true,
      pendientesConfirmacion: textos('pendientes_confirmacion'),
      documentosUsados: textos('documentos_usados'),
      alergenosDesconocidos: desconocidos,
    );
  }
}

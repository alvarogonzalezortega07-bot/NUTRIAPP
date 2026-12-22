/// Modelos del plan de dieta (módulo 04). Dart puro, serializable.
library;

import '../alimentos/alimento.dart';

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

  static Racion deJson(Map<String, Object?> j) => Racion(
        alimentoId: j['alimento']! as String,
        nombre: j['nombre']! as String,
        gramos: (j['gramos']! as num).toDouble(),
        nutrientes: Nutrientes.deJson(_mapa(j['nutrientes'])),
      );
}

class Alternativa {
  const Alternativa({required this.raciones});

  final List<Racion> raciones;

  Nutrientes get totales =>
      raciones.fold(Nutrientes.cero, (a, r) => a + r.nutrientes);

  Map<String, Object?> aJson() => {
        'raciones': [for (final r in raciones) r.aJson()],
      };

  static Alternativa deJson(Map<String, Object?> j) => Alternativa(
        raciones: [for (final r in _lista(j['raciones'])) Racion.deJson(r)],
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

  static ComidaPlan deJson(Map<String, Object?> j) => ComidaPlan(
        tipo: TipoComida.values.byName(j['tipo']! as String),
        kcalObjetivo: (j['kcal_objetivo']! as num).toInt(),
        alternativas: [
          for (final a in _lista(j['alternativas'])) Alternativa.deJson(a),
        ],
      );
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

  String get id => '${anio}_${mes.toString().padLeft(2, '0')}_v$version';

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
        'alergenos_excluidos': [for (final a in alergenosExcluidos) a.name],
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
      );

  static PlanMensual deJson(Map<String, Object?> j) => PlanMensual(
        anio: (j['anio']! as num).toInt(),
        mes: (j['mes']! as num).toInt(),
        version: (j['version']! as num).toInt(),
        creado: DateTime.parse(j['creado']! as String),
        kcalObjetivo: (j['kcal_objetivo']! as num).toInt(),
        pctProteina: (j['pct_proteina']! as num).toInt(),
        pctGrasa: (j['pct_grasa']! as num).toInt(),
        pctCarbohidratos: (j['pct_carbohidratos']! as num).toInt(),
        comidas: [for (final c in _lista(j['comidas'])) ComidaPlan.deJson(c)],
        avisos: [for (final a in j['avisos']! as List<Object?>) a! as String],
        fuenteDatos: j['fuente_datos']! as String,
        modo: j['modo']! as String,
        alergenosExcluidos: {
          for (final a
              in (j['alergenos_excluidos'] as List<Object?>?) ?? const [])
            Alergeno.values.byName(a! as String),
        },
        cambios: [
          for (final c in (j['cambios'] as List<Object?>?) ?? const [])
            c! as String,
        ],
        personalizacion: [
          for (final c in (j['personalizacion'] as List<Object?>?) ?? const [])
            c! as String,
        ],
        huellaContexto: j['huella_contexto'] as String?,
        contextoUsado: [
          for (final c in (j['contexto_usado'] as List<Object?>?) ?? const [])
            c! as String,
        ],
        modoAlternativoLocal: j['modo_local'] == true,
        pendientesConfirmacion: [
          for (final c
              in (j['pendientes_confirmacion'] as List<Object?>?) ?? const [])
            c! as String,
        ],
        documentosUsados: [
          for (final c
              in (j['documentos_usados'] as List<Object?>?) ?? const [])
            c! as String,
        ],
      );
}

Map<String, Object?> _mapa(Object? o) =>
    (o! as Map<Object?, Object?>).cast<String, Object?>();

List<Map<String, Object?>> _lista(Object? o) => [
      for (final e in o! as List<Object?>) _mapa(e),
    ];

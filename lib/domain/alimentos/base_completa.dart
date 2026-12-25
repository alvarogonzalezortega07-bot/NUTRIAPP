/// Base nutricional completa (módulo 10): todos los alimentos de USDA SR
/// Legacy (CC0) con hasta 29 nutrientes por 100 g. null = sin dato.
library;

import 'alimento.dart';

class DefinicionNutriente {
  const DefinicionNutriente(this.clave, this.nombre, this.unidad, this.grupo);
  final String clave;
  final String nombre;
  final String unidad;
  final String grupo;
}

/// Nombres en español y unidades de cada clave exportada.
const definicionesNutrientes = <String, DefinicionNutriente>{
  'kcal': DefinicionNutriente('kcal', 'Energía', 'kcal', 'Energía y macros'),
  'proteina_g': DefinicionNutriente(
    'proteina_g',
    'Proteínas',
    'g',
    'Energía y macros',
  ),
  'grasa_g': DefinicionNutriente('grasa_g', 'Grasas', 'g', 'Energía y macros'),
  'carbohidratos_g': DefinicionNutriente(
    'carbohidratos_g',
    'Carbohidratos',
    'g',
    'Energía y macros',
  ),
  'fibra_g': DefinicionNutriente('fibra_g', 'Fibra', 'g', 'Energía y macros'),
  'azucares_g': DefinicionNutriente(
    'azucares_g',
    'Azúcares',
    'g',
    'Energía y macros',
  ),
  'agua_g': DefinicionNutriente('agua_g', 'Agua', 'g', 'Energía y macros'),
  'grasa_saturada_g': DefinicionNutriente(
    'grasa_saturada_g',
    'Grasa saturada',
    'g',
    'Grasas',
  ),
  'grasa_monoinsaturada_g': DefinicionNutriente(
    'grasa_monoinsaturada_g',
    'Grasa monoinsaturada',
    'g',
    'Grasas',
  ),
  'grasa_poliinsaturada_g': DefinicionNutriente(
    'grasa_poliinsaturada_g',
    'Grasa poliinsaturada',
    'g',
    'Grasas',
  ),
  'colesterol_mg': DefinicionNutriente(
    'colesterol_mg',
    'Colesterol',
    'mg',
    'Grasas',
  ),
  'sodio_mg': DefinicionNutriente('sodio_mg', 'Sodio', 'mg', 'Minerales'),
  'potasio_mg': DefinicionNutriente('potasio_mg', 'Potasio', 'mg', 'Minerales'),
  'calcio_mg': DefinicionNutriente('calcio_mg', 'Calcio', 'mg', 'Minerales'),
  'hierro_mg': DefinicionNutriente('hierro_mg', 'Hierro', 'mg', 'Minerales'),
  'magnesio_mg': DefinicionNutriente(
    'magnesio_mg',
    'Magnesio',
    'mg',
    'Minerales',
  ),
  'fosforo_mg': DefinicionNutriente('fosforo_mg', 'Fósforo', 'mg', 'Minerales'),
  'zinc_mg': DefinicionNutriente('zinc_mg', 'Zinc', 'mg', 'Minerales'),
  'vitamina_a_ug': DefinicionNutriente(
    'vitamina_a_ug',
    'Vitamina A (RAE)',
    'µg',
    'Vitaminas',
  ),
  'vitamina_c_mg': DefinicionNutriente(
    'vitamina_c_mg',
    'Vitamina C',
    'mg',
    'Vitaminas',
  ),
  'vitamina_d_ug': DefinicionNutriente(
    'vitamina_d_ug',
    'Vitamina D',
    'µg',
    'Vitaminas',
  ),
  'vitamina_e_mg': DefinicionNutriente(
    'vitamina_e_mg',
    'Vitamina E',
    'mg',
    'Vitaminas',
  ),
  'vitamina_k_ug': DefinicionNutriente(
    'vitamina_k_ug',
    'Vitamina K',
    'µg',
    'Vitaminas',
  ),
  'tiamina_mg': DefinicionNutriente(
    'tiamina_mg',
    'Tiamina (B1)',
    'mg',
    'Vitaminas',
  ),
  'riboflavina_mg': DefinicionNutriente(
    'riboflavina_mg',
    'Riboflavina (B2)',
    'mg',
    'Vitaminas',
  ),
  'niacina_mg': DefinicionNutriente(
    'niacina_mg',
    'Niacina (B3)',
    'mg',
    'Vitaminas',
  ),
  'vitamina_b6_mg': DefinicionNutriente(
    'vitamina_b6_mg',
    'Vitamina B6',
    'mg',
    'Vitaminas',
  ),
  'folato_ug': DefinicionNutriente(
    'folato_ug',
    'Folato (B9)',
    'µg',
    'Vitaminas',
  ),
  'vitamina_b12_ug': DefinicionNutriente(
    'vitamina_b12_ug',
    'Vitamina B12',
    'µg',
    'Vitaminas',
  ),
};

class AlimentoCompleto {
  const AlimentoCompleto({
    required this.fdcId,
    required this.descripcion,
    required this.categoria,
    required this.valores,
    this.nombreEs,
    this.frecuencia,
  });

  final int fdcId;

  /// Descripción original de USDA (inglés).
  final String descripcion;
  final String categoria;

  /// Nombre en español verificado, si existe.
  final String? nombreEs;

  /// Frecuencia culinaria (3 habitual … 1 ocasional) de los alimentos con
  /// nombre verificado; null en el resto.
  final int? frecuencia;

  /// Valores por 100 g en el orden de [BaseCompleta.nutrientes].
  final List<double?> valores;

  String get nombreMostrado => nombreEs ?? descripcion;
}

/// Alérgenos de un alimento de la base completa cruzando por
/// `fdcId` con la base de 326 (ARQ-26): la base completa no trae
/// alérgenos. Null = no está en la base de 326, alérgenos
/// desconocidos (nunca «sin alérgenos» por defecto).
Set<Alergeno>? alergenosDeCompleto(
  AlimentoCompleto alimento,
  BaseAlimentos base326,
) {
  for (final a in base326.alimentos) {
    if (a.fdcId == alimento.fdcId) return a.alergenos;
  }
  return null;
}

class BaseCompleta {
  BaseCompleta({
    required this.fuente,
    required this.nutrientes,
    required this.alimentos,
  }) : _indice = {for (var i = 0; i < nutrientes.length; i++) nutrientes[i]: i};

  final String fuente;
  final List<String> nutrientes;
  final List<AlimentoCompleto> alimentos;
  final Map<String, int> _indice;

  /// Valor por 100 g de un nutriente, o null si no hay dato.
  double? valor(AlimentoCompleto a, String clave) {
    final i = _indice[clave];
    return i == null ? null : a.valores[i];
  }

  /// Valor para una cantidad en gramos, o null si no hay dato.
  double? valorPara(AlimentoCompleto a, String clave, double gramos) {
    final v = valor(a, clave);
    return v == null ? null : v * gramos / 100;
  }

  static BaseCompleta deJson(Map<String, Object?> j) {
    final cats = (j['categorias']! as Map<Object?, Object?>).map(
      (k, v) => MapEntry(k! as String, v! as String),
    );
    final nombres = (j['nombres_es']! as Map<Object?, Object?>).map(
      (k, v) => MapEntry(k! as String, v! as String),
    );
    final frecuencias =
        ((j['frecuencias'] as Map<Object?, Object?>?) ?? const {}).map(
      (k, v) => MapEntry(k! as String, (v! as num).toInt()),
    );
    final nutrientes = [
      for (final n in j['nutrientes']! as List<Object?>) n! as String,
    ];
    return BaseCompleta(
      fuente: '${j['fuente']} · ${j['licencia']}',
      nutrientes: nutrientes,
      alimentos: [
        for (final e in j['alimentos']! as List<Object?>)
          () {
            final f = e! as List<Object?>;
            final id = (f[0]! as num).toInt();
            return AlimentoCompleto(
              fdcId: id,
              descripcion: f[1]! as String,
              categoria: cats[f[2]! as String] ?? f[2]! as String,
              nombreEs: nombres['$id'],
              frecuencia: frecuencias['$id'],
              valores: [
                for (final v in f[3]! as List<Object?>) (v as num?)?.toDouble(),
              ],
            );
          }(),
      ],
    );
  }
}

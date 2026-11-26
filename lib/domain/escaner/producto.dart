/// Producto envasado identificado por su código de barras (módulo 09).
/// Dart puro: validación del código y lectura de la ficha de Open Food Facts.
library;

import '../alimentos/alimento.dart';
import '../alimentos/valoracion.dart';

/// Comprueba el dígito de control de un código EAN-8, UPC-A (12), EAN-13 o
/// GTIN-14 (algoritmo GS1 de módulo 10).
bool codigoBarrasValido(String codigo) {
  if (!RegExp(r'^\d+$').hasMatch(codigo)) return false;
  if (![8, 12, 13, 14].contains(codigo.length)) return false;
  final digitos = codigo.split('').map(int.parse).toList();
  final control = digitos.removeLast();
  var suma = 0;
  for (var i = 0; i < digitos.length; i++) {
    // Desde la derecha: pesos 3, 1, 3, 1…
    final peso = (digitos.length - i).isOdd ? 3 : 1;
    suma += digitos[i] * peso;
  }
  return (10 - suma % 10) % 10 == control;
}

/// Etiquetas de alérgenos de Open Food Facts → 14 alérgenos UE.
const _alergenosOff = <String, Alergeno>{
  'en:gluten': Alergeno.gluten,
  'en:crustaceans': Alergeno.crustaceos,
  'en:eggs': Alergeno.huevo,
  'en:fish': Alergeno.pescado,
  'en:peanuts': Alergeno.cacahuete,
  'en:soybeans': Alergeno.soja,
  'en:milk': Alergeno.leche,
  'en:nuts': Alergeno.frutosDeCascara,
  'en:celery': Alergeno.apio,
  'en:mustard': Alergeno.mostaza,
  'en:sesame-seeds': Alergeno.sesamo,
  'en:sulphur-dioxide-and-sulphites': Alergeno.sulfitos,
  'en:lupin': Alergeno.altramuces,
  'en:molluscs': Alergeno.moluscos,
};

Set<Alergeno> alergenosDeEtiquetas(Object? etiquetas) => {
      for (final e in (etiquetas as List<Object?>?) ?? const [])
        if (_alergenosOff[e] case final a?) a,
    };

class ProductoEscaneado {
  const ProductoEscaneado({
    required this.codigo,
    required this.nombre,
    required this.datos,
    this.marca,
    this.cantidad,
    this.alergenos = const {},
    this.trazas = const {},
    this.ingredientes,
    this.imagenUrl,
  });

  final String codigo;
  final String nombre;
  final String? marca;
  final String? cantidad;

  /// Valores por 100 g/ml, aditivos, NOVA y Nutri-Score de la fuente.
  final DatosValoracion datos;
  final Set<Alergeno> alergenos;
  final Set<Alergeno> trazas;
  final String? ingredientes;
  final String? imagenUrl;

  /// Alérgenos del perfil presentes como ingrediente o como trazas.
  (Set<Alergeno>, Set<Alergeno>) conflictos(Set<Alergeno> perfil) =>
      (alergenos.intersection(perfil), trazas.intersection(perfil));

  static const fuente = 'Open Food Facts (ODbL) · datos aportados por la '
      'comunidad; comprueba siempre la etiqueta del envase.';
}

double? _num(Object? v) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s.replaceAll(',', '.')),
      _ => null,
    };

String? _texto(Object? v) =>
    v is String && v.trim().isNotEmpty ? v.trim() : null;

/// Lee la respuesta de la API v2 (`/api/v2/product/{código}`). Devuelve null
/// si el producto no existe en la base.
ProductoEscaneado? productoDeOpenFoodFacts(
    String codigo, Map<String, Object?> json) {
  final p = json['product'];
  if (json['status'] != 1 || p is! Map) return null;
  final prod = p.cast<String, Object?>();
  final n = (prod['nutriments'] as Map?)?.cast<String, Object?>() ?? const {};
  final kcal = _num(n['energy-kcal_100g']) ??
      (_num(n['energy_100g']) == null ? null : _num(n['energy_100g'])! / 4.184);
  // Sodio en g/100 g en OFF; si falta, se deriva de la sal (sal / 2,5).
  final sodioG = _num(n['sodium_100g']) ??
      (_num(n['salt_100g']) == null ? null : _num(n['salt_100g'])! / 2.5);
  final aditivos = prod.containsKey('additives_tags')
      ? [
          for (final a in (prod['additives_tags'] as List<Object?>? ?? const []))
            if (a is String) a.replaceFirst('en:', '').toUpperCase()
        ]
      : null;
  final ns = _texto(prod['nutriscore_grade']);
  final categorias =
      (prod['categories_tags'] as List<Object?>?)?.cast<Object?>() ?? const [];
  return ProductoEscaneado(
    codigo: codigo,
    nombre: _texto(prod['product_name_es']) ??
        _texto(prod['product_name']) ??
        'Producto $codigo',
    marca: _texto(prod['brands']),
    cantidad: _texto(prod['quantity']),
    alergenos: alergenosDeEtiquetas(prod['allergens_tags']),
    trazas: alergenosDeEtiquetas(prod['traces_tags']),
    ingredientes:
        _texto(prod['ingredients_text_es']) ?? _texto(prod['ingredients_text']),
    imagenUrl: _texto(prod['image_front_small_url']),
    datos: DatosValoracion(
      kcal: kcal,
      grasaG: _num(n['fat_100g']),
      saturadaG: _num(n['saturated-fat_100g']),
      monoinsaturadaG: _num(n['monounsaturated-fat_100g']),
      poliinsaturadaG: _num(n['polyunsaturated-fat_100g']),
      azucaresG: _num(n['sugars_100g']),
      sodioMg: sodioG == null ? null : sodioG * 1000,
      fibraG: _num(n['fiber_100g']),
      proteinaG: _num(n['proteins_100g']),
      esBebida: categorias.contains('en:beverages'),
      aditivos: aditivos,
      grupoNova: (_num(prod['nova_group']))?.toInt(),
      nutriScore: (ns != null && ns.length == 1) ? ns : null,
    ),
  );
}

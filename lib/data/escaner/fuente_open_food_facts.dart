import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../application/escaner/servicio_escaner.dart';
import '../../domain/escaner/producto.dart';

/// Ficha de producto desde Open Food Facts (API v2, lectura sin cuenta,
/// licencia ODbL). Solo se envía el código de barras.
class FuenteOpenFoodFacts implements FuenteProductos {
  FuenteOpenFoodFacts({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  static const _campos = 'product_name,product_name_es,brands,quantity,'
      'nutriments,additives_tags,nova_group,nutriscore_grade,allergens_tags,'
      'traces_tags,ingredients_text,ingredients_text_es,image_front_small_url,'
      'categories_tags';

  @override
  Future<ProductoEscaneado?> buscar(String codigo) async {
    final uri = Uri.https('world.openfoodfacts.org',
        '/api/v2/product/$codigo', {'fields': _campos});
    final http.Response r;
    try {
      r = await _cliente.get(uri, headers: const {
        'User-Agent':
            'NUTRIAPP/0.1 (https://github.com/alvarogonzalezortega07-bot/NUTRIAPP)',
      }).timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw const FuenteNoDisponible('tiempo de espera agotado');
    } on http.ClientException catch (e) {
      // El cliente de E/S convierte los fallos de red en ClientException.
      throw FuenteNoDisponible(e.message);
    }
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) {
      throw FuenteNoDisponible('servicio no disponible (HTTP ${r.statusCode})');
    }
    final json = jsonDecode(utf8.decode(r.bodyBytes));
    if (json is! Map) return null;
    return productoDeOpenFoodFacts(codigo, json.cast<String, Object?>());
  }
}

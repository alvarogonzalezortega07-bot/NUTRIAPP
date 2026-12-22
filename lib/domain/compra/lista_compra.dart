/// Lista de la compra (módulo 15). Se calcula exclusivamente a partir del
/// plan vigente y de la opción que se come cada día: nunca suma todas las
/// alternativas como si se consumieran a la vez.
library;

import '../alimentos/alimento.dart';
import '../dieta/plan.dart';

/// Opción de cada comida para un día del mes (1..31): rotación diaria
/// (día 1 → opción 1, día 2 → opción 2…, y vuelta a empezar).
int opcionDelDia(int dia, int numeroOpciones) => (dia - 1) % numeroOpciones;

class ArticuloCompra {
  const ArticuloCompra({
    required this.alimentoId,
    required this.nombre,
    required this.grupo,
    required this.gramos,
    required this.perecedero,
  });

  final String alimentoId;
  final String nombre;
  final GrupoAlimento grupo;
  final double gramos;
  final bool perecedero;

  /// Cantidad de compra: gramos redondeados al alza a 50 g; los huevos en
  /// unidades (50 g de porción comestible por huevo grande, USDA).
  String get cantidadCompra {
    if (alimentoId == 'huevo') {
      final unidades = (gramos / 50).ceil();
      return '$unidades ${unidades == 1 ? 'huevo' : 'huevos'}';
    }
    final g = ((gramos / 50).ceil() * 50).toInt();
    return g >= 1000
        ? '${(g / 1000).toStringAsFixed(g % 1000 == 0 ? 0 : 2)} kg'
        : '$g g';
  }

  /// Aviso de estado: algunos alimentos se pesan cocinados en el plan.
  bool get pesoCocinado =>
      alimentoId.endsWith('_cocida') ||
      alimentoId.endsWith('_cocido') ||
      alimentoId == 'boniato_asado';
}

/// Alimentos frescos que conviene comprar por semanas.
const _perecederos = {
  'pollo_pechuga', 'pavo_pechuga', 'ternera_picada_magra', 'salmon', //
  'bacalao', 'huevo', 'clara_huevo', 'tofu', 'yogur_griego_0',
  'leche_semidesnatada', 'queso_cottage', 'pan_integral',
};

class CalculadoraCompra {
  const CalculadoraCompra(this.base);

  final BaseAlimentos base;

  /// Suma las cantidades de los días [desde]..[hasta] (inclusive) del plan.
  List<ArticuloCompra> calcular(PlanMensual plan, int desde, int hasta) {
    if (desde < 1 || hasta < desde) return const [];
    final gramos = <String, double>{};
    final nombres = <String, String>{};
    for (var dia = desde; dia <= hasta; dia++) {
      for (final comida in plan.comidas) {
        if (comida.alternativas.isEmpty) continue;
        final alt =
            comida.alternativas[opcionDelDia(dia, comida.alternativas.length)];
        for (final r in alt.raciones) {
          gramos[r.alimentoId] = (gramos[r.alimentoId] ?? 0) + r.gramos;
          nombres[r.alimentoId] = r.nombre;
        }
      }
    }
    final articulos = [
      for (final e in gramos.entries)
        ArticuloCompra(
          alimentoId: e.key,
          nombre: nombres[e.key]!,
          grupo: base.porId(e.key)?.grupo ?? GrupoAlimento.verdura,
          gramos: e.value,
          perecedero: _perecederos.contains(e.key) ||
              base.porId(e.key)?.grupo == GrupoAlimento.fruta ||
              base.porId(e.key)?.grupo == GrupoAlimento.verdura,
        ),
    ]..sort((a, b) {
        final g = a.grupo.index.compareTo(b.grupo.index);
        return g != 0 ? g : a.nombre.compareTo(b.nombre);
      });
    return articulos;
  }
}

/// Periodos de compra de un mes: semanas de 7 días y el mes completo.
class PeriodoCompra {
  const PeriodoCompra(this.clave, this.etiqueta, this.desde, this.hasta);
  final String clave;
  final String etiqueta;
  final int desde;
  final int hasta;

  static List<PeriodoCompra> delMes(int anio, int mes) {
    final dias = DateTime(anio, mes + 1, 0).day;
    final periodos = <PeriodoCompra>[];
    for (var s = 0; s * 7 < dias; s++) {
      final desde = s * 7 + 1;
      final hasta = (desde + 6) > dias ? dias : desde + 6;
      periodos.add(
        PeriodoCompra(
          'S${s + 1}',
          'Semana ${s + 1} (días $desde–$hasta)',
          desde,
          hasta,
        ),
      );
    }
    periodos.add(PeriodoCompra('MES', 'Mes completo (días 1–$dias)', 1, dias));
    return periodos;
  }
}

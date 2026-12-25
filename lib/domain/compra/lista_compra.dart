/// Lista de la compra (módulo 15). Se calcula exclusivamente a partir del
/// plan vigente y de la opción que se come cada día: nunca suma todas las
/// alternativas como si se consumieran a la vez.
library;

import '../alimentos/alimento.dart';
import '../dieta/plan.dart';

/// Opción de cada comida para un día del mes (1..31) dentro del plan
/// de [anio]/[mes]: rotación por fecha absoluta (ARQ-24), la misma
/// que usa la vista del plan. Sin opciones devuelve 0 (ARQ-36).
int opcionDelDia(int dia, int numeroOpciones, {int anio = 2026, int mes = 1}) =>
    PlanMensual.opcionEnFecha(DateTime(anio, mes, dia), numeroOpciones);

class ArticuloCompra {
  const ArticuloCompra({
    required this.alimentoId,
    required this.nombre,
    required this.grupo,
    required this.gramos,
    required this.perecedero,
    this.estadoPeso = EstadoPeso.tal,
    this.factorCompra = 1,
  });

  final String alimentoId;
  final String nombre;
  final GrupoAlimento grupo;

  /// Gramos tal como se comen en el plan (peso cocinado/escurrido si
  /// el alimento se pesa así).
  final double gramos;
  final bool perecedero;

  /// Estado en que se pesa (ARQ-25): dato del alimento, no detección
  /// por sufijo del id (fallaba en 33 alimentos: «Alubia blanca
  /// cocida» con id `alubia_blanca`, conservas escurridas…).
  final EstadoPeso estadoPeso;

  /// Conversión a peso de compra (ARQ-25): cocido→crudo en
  /// cereales/legumbres rinde ≈2,5× (factor 0,4); escurrido→peso
  /// neto de la conserva ≈1,54; cocinado con merma ≈1,1.
  final double factorCompra;

  /// Gramos a comprar ya convertidos.
  double get gramosCompra => gramos * factorCompra;

  /// Firma de cantidad para las marcas de adquirido (ARQ-25): si al
  /// regenerar el plan cambia la cantidad a comprar, la marca
  /// anterior no vale para la nueva cantidad.
  double get firmaCantidad => (gramosCompra / 50).ceil() * 50.0;

  /// Cantidad de compra: gramos convertidos redondeados al alza a
  /// 50 g; los huevos en unidades (50 g por huevo grande, USDA).
  String get cantidadCompra {
    if (alimentoId == 'huevo') {
      final unidades = (gramos / 50).ceil();
      return '$unidades ${unidades == 1 ? 'huevo' : 'huevos'}';
    }
    final g = firmaCantidad.toInt();
    return g >= 1000
        ? '${(g / 1000).toStringAsFixed(g % 1000 == 0 ? 0 : 2)} kg'
        : '$g g';
  }

  /// Aviso de estado: el plan pesa este alimento ya cocinado o
  /// escurrido; la cantidad de compra ya va convertida.
  bool get pesoCocinado =>
      estadoPeso == EstadoPeso.cocinado ||
      estadoPeso == EstadoPeso.escurrido ||
      alimentoId.endsWith('_cocida') ||
      alimentoId.endsWith('_cocido') ||
      alimentoId == 'boniato_asado';
}

/// Factor cocido→compra según estado y grupo (ARQ-25). Valores
/// orientativos de rendimiento culinario habitual.
double factorCompraDe(Alimento a) {
  final estado = EstadoPeso.deNombre(a.nombre);
  return switch (estado) {
    EstadoPeso.escurrido => 1.54,
    EstadoPeso.cocinado => switch (a.grupo) {
        GrupoAlimento.cereal || GrupoAlimento.legumbre => 0.4,
        GrupoAlimento.tuberculo || GrupoAlimento.verdura => 1.1,
        GrupoAlimento.proteina => 1.25,
        _ => 1.0,
      },
    _ => 1.0,
  };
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
        final alt = comida.alternativas[opcionDelDia(
          dia,
          comida.alternativas.length,
          anio: plan.anio,
          mes: plan.mes,
        )];
        for (final r in alt.raciones) {
          gramos[r.alimentoId] = (gramos[r.alimentoId] ?? 0) + r.gramos;
          nombres[r.alimentoId] = r.nombre;
        }
      }
    }
    final articulos = [
      for (final e in gramos.entries)
        () {
          final a = base.porId(e.key);
          return ArticuloCompra(
            alimentoId: e.key,
            nombre: nombres[e.key]!,
            grupo: a?.grupo ?? GrupoAlimento.verdura,
            gramos: e.value,
            perecedero: _perecederos.contains(e.key) ||
                a?.grupo == GrupoAlimento.fruta ||
                a?.grupo == GrupoAlimento.verdura,
            estadoPeso:
                a == null ? EstadoPeso.tal : EstadoPeso.deNombre(a.nombre),
            factorCompra: a == null ? 1 : factorCompraDe(a),
          );
        }(),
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

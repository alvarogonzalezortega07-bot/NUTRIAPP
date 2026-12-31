/// Sustitución inteligente (módulo 05): equivalencias por energía,
/// macronutrientes, rol culinario y frecuencia. Una sustitución nunca
/// ignora un alérgeno excluido (módulo 07).
library;

import '../alimentos/alimento.dart';
import 'generador.dart';
import 'plan.dart';

class PropuestaSustitucion {
  const PropuestaSustitucion({
    required this.alimento,
    required this.gramos,
    required this.nutrientes,
    required this.diferenciaKcal,
    required this.diferenciaProteinaG,
    required this.puntuacion,
    this.diferenciaSodioMg,
  });

  final Alimento alimento;

  /// Gramos recalculados para igualar la energía de la ración original.
  final double gramos;
  final Nutrientes nutrientes;
  final double diferenciaKcal;
  final double diferenciaProteinaG;

  /// RA3-ARQ-12: diferencia de sodio frente a la ración original;
  /// null si falta el dato en alguno de los dos alimentos.
  final double? diferenciaSodioMg;

  /// Menor = más equivalente.
  final double puntuacion;

  EstadoPeso get estado => EstadoPeso.deNombre(alimento.nombre);

  Racion comoRacion() => Racion(
        alimentoId: alimento.id,
        nombre: alimento.nombre,
        gramos: gramos,
        nutrientes: nutrientes,
      );
}

class SustitucionInteligente {
  const SustitucionInteligente(
    this.base, {
    this.alergenosExcluidos = const {},
    this.alimentosExcluidos = const {},
  });

  final BaseAlimentos base;
  final Set<Alergeno> alergenosExcluidos;
  final Set<String> alimentosExcluidos;

  bool permitido(Alimento a) =>
      !alimentosExcluidos.contains(a.id) &&
      a.alergenos.intersection(alergenosExcluidos).isEmpty;

  /// Alternativas equivalentes a [original] en una comida de tipo [tipo],
  /// de más a menos equivalente.
  List<PropuestaSustitucion> proponer(
    Racion original,
    TipoComida tipo, {
    int maximo = 8,
  }) {
    // RA3-ARQ-12/20: bordes que antes producían propuestas absurdas
    // o coste sin tope.
    if (maximo <= 0 ||
        !original.gramos.isFinite ||
        original.gramos <= 0 ||
        !original.nutrientes.kcal.isFinite ||
        original.nutrientes.kcal < 0) {
      return const [];
    }
    final actual = base.porId(original.alimentoId);
    final delMomento = GeneradorDietas.rolesDe(tipo);
    var roles = (actual?.roles ?? const <RolCulinario>{}).intersection(
      delMomento,
    );
    if (roles.isEmpty) roles = actual?.roles ?? const {};
    if (roles.isEmpty) return const [];
    final verdura = roles.contains(RolCulinario.verdura);
    final o = original.nutrientes;
    final propuestas = <PropuestaSustitucion>[];
    for (final a in base.alimentos) {
      if (a.id == original.alimentoId || !permitido(a)) continue;
      if (a.roles.intersection(roles).isEmpty) continue;
      if (a.por100g.kcal <= 0) continue;
      // Verduras: mismo peso (ración fija). Resto: igualar la energía.
      var g = verdura ? original.gramos : o.kcal / a.por100g.kcal * 100;
      final min = a.racionMinG ?? 5;
      final max = a.racionMaxG ?? 400;
      g = g.clamp(min, max).toDouble();
      g = (g / 5).round() * 5;
      if (g < min) g = min;
      if (g > max) g = max;
      if (g <= 0) continue;
      final n = a.paraGramos(g);
      // RA3-ARQ-12: la puntuación ya no es ciega a sodio/proteína:
      // una equivalencia en kcal/macros que multiplica el sodio o
      // dispara la proteína (contexto renal) deja de encabezar la
      // lista. El sodio se mide en mg por ración frente al original.
      final sodioOriginal = actual?.micros['sodio_mg'];
      final sodioNuevo = a.micros['sodio_mg'];
      final difSodio = (sodioOriginal == null || sodioNuevo == null)
          ? null
          : sodioNuevo * g / 100 - sodioOriginal * original.gramos / 100;
      final penalizacionSodio =
          difSodio == null ? 0.05 : (difSodio > 0 ? difSodio / 1000 : 0.0);
      final penalizacionProteina = (n.proteinaG - o.proteinaG).abs() / 50;
      propuestas.add(
        PropuestaSustitucion(
          alimento: a,
          gramos: g,
          nutrientes: n,
          diferenciaKcal: n.kcal - o.kcal,
          diferenciaProteinaG: n.proteinaG - o.proteinaG,
          diferenciaSodioMg: difSodio,
          puntuacion: _distancia(o, n) +
              (3 - a.frecuencia) * 0.05 +
              penalizacionSodio +
              penalizacionProteina,
        ),
      );
    }
    propuestas.sort((x, y) {
      final c = x.puntuacion.compareTo(y.puntuacion);
      return c != 0 ? c : x.alimento.id.compareTo(y.alimento.id);
    });
    return propuestas.take(maximo).toList();
  }

  /// Distancia entre perfiles: reparto energético de proteínas,
  /// carbohidratos y grasas, más el error relativo de energía.
  static double _distancia(Nutrientes o, Nutrientes n) {
    List<double> reparto(Nutrientes x) {
      final t = x.proteinaG * 4 + x.carbohidratosG * 4 + x.grasaG * 9;
      if (t <= 0) return const [0, 0, 0];
      return [x.proteinaG * 4 / t, x.carbohidratosG * 4 / t, x.grasaG * 9 / t];
    }

    final a = reparto(o);
    final b = reparto(n);
    var d = 0.0;
    for (var i = 0; i < 3; i++) {
      d += (a[i] - b[i]).abs();
    }
    final energia = o.kcal <= 0 ? 0.0 : (n.kcal - o.kcal).abs() / o.kcal;
    return d + energia;
  }
}

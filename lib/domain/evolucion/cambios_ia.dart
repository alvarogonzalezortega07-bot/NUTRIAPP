/// Cambios tipados propuestos por la IA para tablas, campos y gráficos (IA-05).
/// Dart puro: fórmulas deterministas y coherencia numérica exacta.
library;

import '../motor/imc.dart';
import 'medicion.dart';

enum TipoCambioIa { campoPerfil, medicion, celdaTabla, puntoGrafico }

class CambioIaTipado {
  const CambioIaTipado({
    required this.tipo,
    required this.campo,
    required this.valorPropuesto,
    required this.origen,
    required this.justificacion,
    this.unidad,
    this.permisoExplicito = false,
  });

  final TipoCambioIa tipo;
  final String campo;
  final String valorPropuesto;
  final String origen;
  final String justificacion;
  final String? unidad;
  final bool permisoExplicito;
}

class ResultadoCambioIa {
  const ResultadoCambioIa.ok(this.valorAplicado) : error = null;
  const ResultadoCambioIa.error(this.error) : valorAplicado = null;
  final double? valorAplicado;
  final String? error;
  bool get esValido => error == null;
}

const _limites = <String, (double, double)>{
  'peso': (25, 350),
  'pesoKg': (25, 350),
  'altura': (100, 250),
  'alturaCm': (100, 250),
  'cintura': (40, 250),
  'cinturaCm': (40, 250),
  'cadera': (50, 250),
  'grasa': (3, 70),
  'grasaPct': (3, 70),
};

/// Aplica un cambio solo con permiso explícito, tipo numérico y límites.
ResultadoCambioIa aplicarCambioIa(CambioIaTipado c) {
  if (!c.permisoExplicito) {
    return const ResultadoCambioIa.error(
      'Hace falta permiso explícito para aplicar el cambio.',
    );
  }
  if (c.origen.trim().isEmpty || c.justificacion.trim().isEmpty) {
    return const ResultadoCambioIa.error(
      'El cambio debe citar origen y justificación.',
    );
  }
  final n = double.tryParse(c.valorPropuesto.replaceAll(',', '.'));
  // ARQ-08: «NaN»/«Infinity»/«-Infinity» parsean como double: fuera.
  if (n == null || !n.isFinite) {
    return const ResultadoCambioIa.error('El valor propuesto no es numérico.');
  }
  final lim = _limites[c.campo];
  if (lim != null &&
      (!lim.$1.isFinite || !lim.$2.isFinite || n < lim.$1 || n > lim.$2)) {
    return ResultadoCambioIa.error('Valor fuera de límites para ${c.campo}.');
  }
  return ResultadoCambioIa.ok(n);
}

class SerieGrafico {
  const SerieGrafico({required this.etiqueta, required this.puntos});
  final String etiqueta;
  final List<(DateTime, double)> puntos;
}

/// Serie de peso: la misma fuente para la tabla y el gráfico.
SerieGrafico seriePeso(List<Medicion> mediciones) {
  // ARQ-08: puntos no finitos fuera de la serie (tabla y gráfico).
  final m = [
    for (final x in mediciones)
      if (x.pesoKg.isFinite) x,
  ]..sort((a, b) => a.fecha.compareTo(b.fecha));
  return SerieGrafico(
    etiqueta: 'peso_kg',
    puntos: [for (final x in m) (x.fecha, x.pesoKg)],
  );
}

SerieGrafico serieImc(List<Medicion> mediciones, {double? alturaCm}) {
  final m = List.of(mediciones)..sort((a, b) => a.fecha.compareTo(b.fecha));
  return SerieGrafico(
    etiqueta: 'imc',
    puntos: [
      for (final x in m)
        if (x.imc(alturaActualCm: alturaCm).resultado case final r?)
          (x.fecha, r.valor),
    ],
  );
}

/// Tabla y gráfico coinciden exactamente con las mediciones.
bool graficoCoincideConTabla(
  SerieGrafico grafico,
  List<(DateTime, double)> tabla,
) {
  if (grafico.puntos.length != tabla.length) return false;
  for (var i = 0; i < tabla.length; i++) {
    if (grafico.puntos[i].$1 != tabla[i].$1) return false;
    if (grafico.puntos[i].$2 != tabla[i].$2) return false;
  }
  return true;
}

bool imcCoincideConMedicion(Medicion m, {double? alturaCm}) {
  if (!m.pesoKg.isFinite) return false;
  final e = evaluarImc(pesoKg: m.pesoKg, alturaCm: m.alturaCm ?? alturaCm);
  final r = e.resultado;
  if (r == null) return m.alturaCm == null && alturaCm == null;
  final esperado = m.pesoKg /
      (((m.alturaCm ?? alturaCm)! / 100) * ((m.alturaCm ?? alturaCm)! / 100));
  return (r.valor - esperado).abs() < 1e-9;
}

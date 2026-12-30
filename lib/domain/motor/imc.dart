/// Índice de masa corporal: cálculo CANÓNICO y determinista (OMS).
///
/// IMC = peso (kg) / altura (m)². Solo intervienen el peso y la altura: la
/// edad, el sexo, la composición corporal o los informes NO alteran la cifra
/// (la IA puede interpretarla, nunca cambiarla). Se redondea únicamente al
/// presentarla. Dart puro.
library;

import 'modelos.dart';

enum UnidadAltura { cm, m, pulgadas }

enum UnidadPeso { kg, lb }

/// Conversión explícita de altura a centímetros.
double alturaACm(double valor, UnidadAltura u) {
  if (!valor.isFinite || valor <= 0) {
    throw ArgumentError.value(valor, 'valor', 'Altura no válida.');
  }
  return switch (u) {
    UnidadAltura.cm => valor,
    UnidadAltura.m => valor * 100,
    UnidadAltura.pulgadas => valor * 2.54,
  };
}

/// Conversión explícita de peso a kilogramos (1 lb = 0,45359237 kg).
double pesoAKg(double valor, UnidadPeso u) {
  if (!valor.isFinite || valor <= 0) {
    throw ArgumentError.value(valor, 'valor', 'Peso no válido.');
  }
  return switch (u) {
    UnidadPeso.kg => valor,
    UnidadPeso.lb => valor * 0.45359237,
  };
}

/// Límites de plausibilidad para adultos (evitan errores de tecleo y de
/// unidades; p. ej. 1,75 escrito en el campo de centímetros).
const pesoMinKg = 20.0, pesoMaxKg = 400.0;
const alturaMinCm = 100.0, alturaMaxCm = 250.0;

/// Valor calculado del IMC con los datos que lo originan.
class ResultadoImc {
  const ResultadoImc({
    required this.valor,
    required this.pesoKg,
    required this.alturaCm,
    this.fecha,
    this.origen = 'perfil',
  });

  /// Valor exacto (sin redondear).
  final double valor;
  final double pesoKg;
  final double alturaCm;
  final DateTime? fecha;
  final String origen;

  CategoriaImc get categoria => categoriaImcOms(valor);

  /// Presentación con un decimal y coma decimal.
  String get texto => valor.toStringAsFixed(1).replaceAll('.', ',');
}

/// Resultado de la evaluación: o un valor, o el motivo por el que no se
/// calcula (nunca se inventa una cifra).
class EvaluacionImc {
  const EvaluacionImc._(this.resultado, this.motivo);
  const EvaluacionImc.ok(ResultadoImc r) : this._(r, null);
  const EvaluacionImc.falta(String motivo) : this._(null, motivo);

  final ResultadoImc? resultado;
  final String? motivo;
  bool get calculado => resultado != null;
}

/// Calcula el IMC validando los datos. Si falta algo o no es plausible,
/// devuelve el motivo («Completa peso y altura», etc.).
EvaluacionImc evaluarImc({
  required double? pesoKg,
  required double? alturaCm,
  DateTime? fecha,
  String origen = 'perfil',
}) {
  final peso =
      (pesoKg != null && pesoKg.isFinite && pesoKg > 0) ? pesoKg : null;
  final altura =
      (alturaCm != null && alturaCm.isFinite && alturaCm > 0) ? alturaCm : null;
  if (peso == null && altura == null) {
    return const EvaluacionImc.falta('Completa peso y altura');
  }
  if (peso == null) return const EvaluacionImc.falta('Completa el peso');
  if (altura == null) return const EvaluacionImc.falta('Completa la altura');
  if (altura >= 0.9 && altura <= 2.5) {
    return const EvaluacionImc.falta(
      'La altura va en centímetros (p. ej. 175)',
    );
  }
  if (altura < alturaMinCm || altura > alturaMaxCm) {
    return const EvaluacionImc.falta('Altura fuera de rango (100–250 cm)');
  }
  if (peso < pesoMinKg || peso > pesoMaxKg) {
    return const EvaluacionImc.falta('Peso fuera de rango (20–400 kg)');
  }
  final m = altura / 100;
  return EvaluacionImc.ok(
    ResultadoImc(
      valor: peso / (m * m),
      pesoKg: peso,
      alturaCm: altura,
      fecha: fecha,
      origen: origen,
    ),
  );
}

/// Categorías de la OMS para adultos: < 18,5 bajo peso; 18,5–24,9 normal;
/// 25–29,9 sobrepeso; ≥ 30 obesidad. Se clasifica con el valor exacto.
CategoriaImc categoriaImcOms(double valor) {
  // RA3-ARQ-20: NaN/no positivo no es «bajo peso» ni «obesidad»
  // por accidente de las comparaciones.
  if (!valor.isFinite || valor <= 0) {
    throw ArgumentError.value(valor, 'valor', 'IMC no válido.');
  }
  if (valor < 18.5) return CategoriaImc.bajoPeso;
  if (valor < 25) return CategoriaImc.normopeso;
  if (valor < 30) return CategoriaImc.sobrepeso;
  return CategoriaImc.obesidad;
}

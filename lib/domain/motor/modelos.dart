/// Modelos del dominio del motor nutricional.
///
/// Capa de dominio: Dart puro, sin dependencias de Flutter ni de la IA.
library;

/// Número finito leído de JSON (ARQ-08/ARQ-27): acepta `num` y texto
/// numérico (esquemas antiguos), pero rechaza NaN e Infinity —también
/// como texto («NaN», «Infinity» los parsea `double.tryParse`)— y
/// cualquier otro tipo. Devuelve null si no hay número finito.
double? numeroFinito(Object? valor) {
  if (valor is num) return valor.isFinite ? valor.toDouble() : null;
  if (valor is String) {
    final n = double.tryParse(valor.trim().replaceAll(',', '.'));
    return (n != null && n.isFinite) ? n : null;
  }
  return null;
}

/// Entero finito leído de JSON; null si no lo hay (ver [numeroFinito]).
int? enteroFinito(Object? valor) => numeroFinito(valor)?.toInt();

/// Enum por nombre sin lanzar (ARQ-27): un valor de una versión futura
/// (o corrupto) devuelve null y el llamador aplica su fallback seguro o
/// pone el registro en cuarentena, sin tumbar el agregado entero.
T? enumPorNombre<T extends Enum>(List<T> valores, Object? nombre) =>
    valores.where((v) => v.name == nombre).firstOrNull;

enum Sexo { hombre, mujer }

/// Factores de actividad física aplicados a la TMB para estimar el GET.
enum NivelActividad {
  sedentario(1.2, 'Sedentario'),
  ligero(1.375, 'Ligero (1-3 días/semana)'),
  moderado(1.55, 'Moderado (3-5 días/semana)'),
  intenso(1.725, 'Intenso (6-7 días/semana)'),
  muyIntenso(1.9, 'Muy intenso (doble sesión o trabajo físico)');

  const NivelActividad(this.factor, this.etiqueta);

  final double factor;
  final String etiqueta;
}

enum MetodoTmb {
  mifflinStJeor('Mifflin-St Jeor'),
  harrisBenedictRevisada('Harris-Benedict revisada (Roza y Shizgal, 1984)'),
  cunningham('Cunningham (masa libre de grasa)');

  const MetodoTmb(this.nombre);

  final String nombre;
}

enum CategoriaImc {
  bajoPeso('Bajo peso'),
  normopeso('Normopeso'),
  sobrepeso('Sobrepeso'),
  obesidad('Obesidad');

  const CategoriaImc(this.etiqueta);

  final String etiqueta;
}

/// Datos corporales mínimos para los cálculos.
class DatosCorporales {
  const DatosCorporales({
    required this.pesoKg,
    required this.alturaCm,
    required this.edad,
    required this.sexo,
    this.masaLibreGrasaKg,
  });

  final double pesoKg;
  final double alturaCm;
  final int edad;
  final Sexo sexo;

  /// Opcional. Si existe, permite usar la fórmula de Cunningham.
  final double? masaLibreGrasaKg;
}

/// Error de validación con el campo afectado y un mensaje comprensible.
class ErrorValidacion {
  const ErrorValidacion(this.campo, this.mensaje);

  final String campo;
  final String mensaje;

  @override
  String toString() => '$campo: $mensaje';
}

/// Resultado de un cálculo: valor o lista de errores, nunca ambos.
class Resultado<T> {
  const Resultado.ok(T this.valor) : errores = const [];

  const Resultado.error(this.errores) : valor = null;

  final T? valor;
  final List<ErrorValidacion> errores;

  bool get esValido => errores.isEmpty;
}

class ResultadoTmb {
  const ResultadoTmb({
    required this.kcal,
    required this.metodo,
    required this.supuestos,
  });

  final double kcal;
  final MetodoTmb metodo;

  /// Supuestos y limitaciones que la interfaz debe mostrar al usuario.
  final List<String> supuestos;
}

class RepartoMacros {
  const RepartoMacros({
    required this.pctProteina,
    required this.pctGrasa,
    required this.pctCarbohidratos,
  });

  final int pctProteina;
  final int pctGrasa;
  final int pctCarbohidratos;

  int get suma => pctProteina + pctGrasa + pctCarbohidratos;
}

class MacrosGramos {
  const MacrosGramos({
    required this.proteinaG,
    required this.grasaG,
    required this.carbohidratosG,
  });

  final double proteinaG;
  final double grasaG;
  final double carbohidratosG;
}

/// Motor de cálculo nutricional autónomo (sin IA).
///
/// Todas las funciones son puras y deterministas para poder probarlas.
/// La IA nunca sustituye a este motor: solo propone, y el motor valida.
library;

import 'modelos.dart';
import 'imc.dart';

/// Rangos válidos de entrada. Fuera de ellos no se calcula.
class LimitesEntrada {
  static const double pesoMinKg = 30;
  static const double pesoMaxKg = 300;
  static const double alturaMinCm = 120;
  static const double alturaMaxCm = 230;
  static const int edadMin = 18;
  static const int edadMax = 100;

  /// Política de seguridad: ajuste energético permitido sobre el GET.
  static const double ajusteMinPct = -25;
  static const double ajusteMaxPct = 20;
}

class CalculadoraNutricional {
  const CalculadoraNutricional();

  static const double kcalPorGramoProteina = 4;
  static const double kcalPorGramoCarbohidrato = 4;
  static const double kcalPorGramoGrasa = 9;

  /// Valida los datos corporales. Lista vacía = datos válidos.
  /// ARQ-08: NaN/Infinity se rechazan explícitamente (las comparaciones
  /// con NaN son falsas y dejarían pasar un peso NaN al motor).
  List<ErrorValidacion> validar(DatosCorporales d) {
    final errores = <ErrorValidacion>[];
    if (!d.pesoKg.isFinite ||
        d.pesoKg < LimitesEntrada.pesoMinKg ||
        d.pesoKg > LimitesEntrada.pesoMaxKg) {
      errores.add(
        const ErrorValidacion('peso', 'Debe estar entre 30 y 300 kg.'),
      );
    }
    if (!d.alturaCm.isFinite ||
        d.alturaCm < LimitesEntrada.alturaMinCm ||
        d.alturaCm > LimitesEntrada.alturaMaxCm) {
      errores.add(
        const ErrorValidacion('altura', 'Debe estar entre 120 y 230 cm.'),
      );
    }
    if (d.edad < LimitesEntrada.edadMin || d.edad > LimitesEntrada.edadMax) {
      errores.add(
        const ErrorValidacion(
          'edad',
          'La aplicación está destinada a adultos de 18 a 100 años.',
        ),
      );
    }
    final mlg = d.masaLibreGrasaKg;
    if (mlg != null && (!mlg.isFinite || mlg <= 0 || mlg >= d.pesoKg)) {
      errores.add(
        const ErrorValidacion(
          'masaLibreGrasa',
          'Debe ser mayor que 0 y menor que el peso corporal.',
        ),
      );
    } else if (mlg != null && d.pesoKg.isFinite && d.pesoKg > 0) {
      // ARQ-18: una MLG del 99 % del peso (1 % de grasa) disparaba
      // Cunningham sin contraste. Grasa corporal plausible en
      // adultos: 3–65 % (esencial ≈3 % H / 10–13 % M; por encima de
      // 65 % el dato de composición no es creíble para calcular).
      final grasaPct = (d.pesoKg - mlg) / d.pesoKg * 100;
      if (grasaPct < 3 || grasaPct > 65) {
        errores.add(
          ErrorValidacion(
            'masaLibreGrasa',
            'La masa libre de grasa implica un '
                '${grasaPct.toStringAsFixed(0)} % de grasa corporal, '
                'fuera del rango plausible (3–65 %). Revisa el dato: '
                'no se calcula con él.',
          ),
        );
      }
    }
    return errores;
  }

  /// Índice de masa corporal (kg/m²). Entradas no finitas o altura
  /// no positiva: [ArgumentError] (ARQ-08, nunca un NaN silencioso que
  /// contamine gráficos o la huella; quien no pueda garantizar datos
  /// válidos debe pasar antes por [validar]/`evaluarImc`).
  double imc(double pesoKg, double alturaCm) {
    _exigirFinito(pesoKg, 'pesoKg');
    _exigirFinito(alturaCm, 'alturaCm');
    if (alturaCm <= 0) {
      throw ArgumentError.value(alturaCm, 'alturaCm', 'Debe ser positiva.');
    }
    // RA3-ARQ-20: peso no positivo daba un IMC negativo clasificado
    // como bajo peso en vez de un error de entrada.
    if (pesoKg <= 0) {
      throw ArgumentError.value(pesoKg, 'pesoKg', 'Debe ser positivo.');
    }
    final m = alturaCm / 100;
    return pesoKg / (m * m);
  }

  /// Categorías de la OMS para adultos. Un valor no finito no se
  /// clasifica como «saludable» por accidente: lanza [ArgumentError].
  CategoriaImc categoriaImc(double valor) {
    _exigirFinito(valor, 'imc');
    if (valor <= 0) {
      throw ArgumentError.value(valor, 'imc', 'Debe ser positivo.');
    }
    return categoriaImcOms(valor);
  }

  static void _exigirFinito(double valor, String campo) {
    if (!valor.isFinite) {
      throw ArgumentError.value(valor, campo, 'Debe ser un número finito.');
    }
  }

  static void _exigirDatosFinitos(DatosCorporales d) {
    _exigirFinito(d.pesoKg, 'pesoKg');
    _exigirFinito(d.alturaCm, 'alturaCm');
    final mlg = d.masaLibreGrasaKg;
    if (mlg != null) _exigirFinito(mlg, 'masaLibreGrasaKg');
  }

  double tmbMifflinStJeor(DatosCorporales d) {
    _exigirDatosFinitos(d);
    final base = 10 * d.pesoKg + 6.25 * d.alturaCm - 5 * d.edad;
    return d.sexo == Sexo.hombre ? base + 5 : base - 161;
  }

  double tmbHarrisBenedictRevisada(DatosCorporales d) {
    _exigirDatosFinitos(d);
    if (d.sexo == Sexo.hombre) {
      return 88.362 + 13.397 * d.pesoKg + 4.799 * d.alturaCm - 5.677 * d.edad;
    }
    return 447.593 + 9.247 * d.pesoKg + 3.098 * d.alturaCm - 4.330 * d.edad;
  }

  double tmbCunningham(double masaLibreGrasaKg) {
    _exigirFinito(masaLibreGrasaKg, 'masaLibreGrasaKg');
    return 500 + 22 * masaLibreGrasaKg;
  }

  /// Calcula la TMB. Si no se indica método: Cunningham cuando hay masa
  /// libre de grasa; si no, Mifflin-St Jeor.
  Resultado<ResultadoTmb> calcularTmb(DatosCorporales d, {MetodoTmb? metodo}) {
    final errores = validar(d);
    if (errores.isNotEmpty) return Resultado.error(errores);

    final elegido = metodo ??
        (d.masaLibreGrasaKg != null
            ? MetodoTmb.cunningham
            : MetodoTmb.mifflinStJeor);

    switch (elegido) {
      case MetodoTmb.mifflinStJeor:
        return Resultado.ok(
          ResultadoTmb(
            kcal: tmbMifflinStJeor(d),
            metodo: elegido,
            supuestos: const [
              'Estimación para adultos sin datos de composición corporal.',
              'Puede desviarse en personas muy musculadas o con obesidad.',
            ],
          ),
        );
      case MetodoTmb.harrisBenedictRevisada:
        return Resultado.ok(
          ResultadoTmb(
            kcal: tmbHarrisBenedictRevisada(d),
            metodo: elegido,
            supuestos: const [
              'Ecuación revisada de 1984; tiende a sobrestimar ligeramente.',
            ],
          ),
        );
      case MetodoTmb.cunningham:
        final mlg = d.masaLibreGrasaKg;
        if (mlg == null) {
          return const Resultado.error([
            ErrorValidacion(
              'masaLibreGrasa',
              'Cunningham requiere la masa libre de grasa.',
            ),
          ]);
        }
        final kcalCunningham = tmbCunningham(mlg);
        final kcalMifflin = tmbMifflinStJeor(d);
        // ARQ-18: contraste entre métodos. Si Cunningham y
        // Mifflin-St Jeor difieren más del 15 %, se avisa con ambas
        // cifras en vez de presentar la mayor como certeza.
        final difiere = kcalMifflin > 0 &&
            (kcalCunningham - kcalMifflin).abs() / kcalMifflin > 0.15;
        return Resultado.ok(
          ResultadoTmb(
            kcal: kcalCunningham,
            metodo: elegido,
            supuestos: [
              'Indicada para personas activas o deportistas.',
              'Su precisión depende de la medición de masa libre de grasa.',
              if (difiere)
                'Aviso: Cunningham (${kcalCunningham.round()} kcal) y '
                    'Mifflin-St Jeor (${kcalMifflin.round()} kcal) '
                    'difieren más del 15 %; revisa la masa libre de '
                    'grasa o coméntalo con un profesional.',
            ],
          ),
        );
    }
  }

  /// Nivel de actividad que implican las sesiones semanales según
  /// las etiquetas de [NivelActividad] (ARQ-16).
  static NivelActividad nivelPorSesiones(int sesionesSemana) =>
      switch (sesionesSemana) {
        <= 0 => NivelActividad.sedentario,
        1 || 2 => NivelActividad.ligero,
        3 || 4 || 5 => NivelActividad.moderado,
        6 || 7 => NivelActividad.intenso,
        _ => NivelActividad.muyIntenso,
      };

  /// Factor de actividad reconciliado con las sesiones (ARQ-16).
  /// Antes el GET usaba solo `actividad`: sedentario + 7 sesiones de
  /// fuerza (o muy intenso + 0) daba un gasto incoherente sin aviso.
  /// Si el nivel declarado y el que implican las sesiones difieren en
  /// 2 o más escalones, se usa la media de ambos factores y se avisa;
  /// con 0–1 escalones manda lo declarado (el trabajo diario también
  /// cuenta y no sale en las sesiones).
  (double, String?) factorActividadReconciliado(
    NivelActividad actividad,
    int sesionesSemana,
  ) {
    final implicado = nivelPorSesiones(sesionesSemana);
    if ((actividad.index - implicado.index).abs() < 2) {
      return (actividad.factor, null);
    }
    final factor = (actividad.factor + implicado.factor) / 2;
    return (
      factor,
      'Actividad reconciliada: declaraste «${actividad.etiqueta}» '
          'pero $sesionesSemana sesiones/semana implican '
          '«${implicado.etiqueta}»; el gasto se calcula con el '
          'factor medio ${factor.toStringAsFixed(2).replaceAll('.', ',')} '
          'en vez de ${actividad.factor.toStringAsFixed(2).replaceAll('.', ',')}. '
          'Revisa tu nivel de actividad en PERFIL.',
    );
  }

  /// Gasto energético total = TMB × factor de actividad.
  double gastoEnergeticoTotal(double tmbKcal, NivelActividad actividad) {
    _exigirFinito(tmbKcal, 'tmbKcal');
    if (tmbKcal <= 0) {
      throw ArgumentError.value(tmbKcal, 'tmbKcal', 'Debe ser positivo.');
    }
    return tmbKcal * actividad.factor;
  }

  /// Objetivo calórico con ajuste porcentual (déficit negativo, superávit
  /// positivo) limitado por la política de seguridad.
  Resultado<double> objetivoCalorico(double getKcal, double ajustePct) {
    if (!getKcal.isFinite || getKcal <= 0) {
      return const Resultado.error([
        ErrorValidacion(
          'get',
          'El gasto energético debe ser finito y positivo.',
        ),
      ]);
    }
    if (!ajustePct.isFinite ||
        ajustePct < LimitesEntrada.ajusteMinPct ||
        ajustePct > LimitesEntrada.ajusteMaxPct) {
      return const Resultado.error([
        ErrorValidacion(
          'ajuste',
          'El ajuste debe estar entre -25 % y +20 % para evitar restricciones extremas.',
        ),
      ]);
    }
    final objetivo = getKcal * (1 + ajustePct / 100);
    // RA3-ARQ-20: un GET enorme pero finito desbordaba a Infinity.
    if (!objetivo.isFinite) {
      return const Resultado.error([
        ErrorValidacion('get', 'El gasto energético no es plausible.'),
      ]);
    }
    return Resultado.ok(objetivo);
  }

  /// Convierte kcal y porcentajes en gramos de cada macronutriente.
  Resultado<MacrosGramos> macros(double kcal, RepartoMacros r) {
    if (!kcal.isFinite || kcal <= 0) {
      return const Resultado.error([
        ErrorValidacion('kcal', 'Las calorías deben ser positivas.'),
      ]);
    }
    if (r.pctProteina < 0 ||
        r.pctGrasa < 0 ||
        r.pctCarbohidratos < 0 ||
        r.pctProteina > 100 ||
        r.pctGrasa > 100 ||
        r.pctCarbohidratos > 100) {
      return const Resultado.error([
        ErrorValidacion('reparto', 'Cada porcentaje debe estar entre 0 y 100.'),
      ]);
    }
    if (r.suma != 100) {
      return Resultado.error([
        ErrorValidacion(
          'reparto',
          'Los porcentajes deben sumar 100 (ahora ${r.suma}).',
        ),
      ]);
    }
    return Resultado.ok(
      MacrosGramos(
        proteinaG: kcal * r.pctProteina / 100 / kcalPorGramoProteina,
        grasaG: kcal * r.pctGrasa / 100 / kcalPorGramoGrasa,
        carbohidratosG:
            kcal * r.pctCarbohidratos / 100 / kcalPorGramoCarbohidrato,
      ),
    );
  }

  /// Reparte las kcal diarias entre comidas según pesos relativos.
  /// Redondea a kcal enteras conservando el total exacto (resto mayor).
  Resultado<List<int>> repartoComidas(int kcalDia, List<double> pesos) {
    // RA3-ARQ-20: menos kcal que comidas dejaba comidas a 0 kcal.
    if (kcalDia < pesos.length) {
      return const Resultado.error([
        ErrorValidacion(
          'kcal',
          'Las calorías no alcanzan para repartir entre las comidas.',
        ),
      ]);
    }
    if (kcalDia <= 0) {
      return const Resultado.error([
        ErrorValidacion('kcal', 'Las calorías deben ser positivas.'),
      ]);
    }
    if (pesos.isEmpty || pesos.any((p) => !p.isFinite || p <= 0)) {
      return const Resultado.error([
        ErrorValidacion('comidas', 'Cada comida necesita un peso positivo.'),
      ]);
    }
    final total = pesos.fold<double>(0, (a, b) => a + b);
    if (!total.isFinite) {
      return const Resultado.error([
        ErrorValidacion('comidas', 'Cada comida necesita un peso positivo.'),
      ]);
    }
    final exactos = [for (final p in pesos) kcalDia * p / total];
    final enteros = [for (final e in exactos) e.floor()];
    var resto = kcalDia - enteros.fold<int>(0, (a, b) => a + b);
    final orden = List<int>.generate(pesos.length, (i) => i)
      ..sort(
        (a, b) => (exactos[b] - enteros[b]).compareTo(exactos[a] - enteros[a]),
      );
    for (final i in orden) {
      if (resto == 0) break;
      enteros[i]++;
      resto--;
    }
    return Resultado.ok(enteros);
  }
}

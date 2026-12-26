import '../../domain/dieta/plan.dart';
import '../../domain/suplementacion/suplementos.dart';
import '../dieta/servicio_dietas.dart';

class ResultadoSuplementacion {
  const ResultadoSuplementacion(this.plan, this.evaluaciones);

  /// null si no hay dieta vigente (no se evalúa sin plan validado).
  final PlanMensual? plan;
  final List<Evaluacion> evaluaciones;

  bool get ningunoAValorar =>
      evaluaciones.every((e) => e.estado == EstadoSuplemento.noIndicado);
}

/// Evaluación mensual de SUPLEMENTACIÓN vinculada a la DIETA ACTUAL.
class ServicioSuplementacion {
  ServicioSuplementacion(this.dietas);

  final ServicioDietas dietas;

  Future<ResultadoSuplementacion> evaluar(DateTime fecha) async {
    final plan = await dietas.planDelMes(fecha);
    final perfil = await dietas.perfiles.cargar();
    if (plan == null || perfil == null) {
      return const ResultadoSuplementacion(null, []);
    }
    final cob = await dietas.coberturaMicros(plan);
    // Las analíticas de INFORMES CLÍNICOS (validadas por el motor) prevalecen.
    final clinico = await dietas.clinico?.call();
    return ResultadoSuplementacion(
      plan,
      evaluarSuplementos(
        perfil,
        plan,
        cob,
        await dietas.baseAlimentos(),
        clinico: clinico,
      ),
    );
  }
}

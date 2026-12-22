import 'dart:convert';

import '../../domain/dieta/plan.dart';
import '../ajustes/servicio_ajustes.dart';

/// Aviso local programado (lo muestra Android aunque la app esté cerrada).
class AvisoProgramado {
  const AvisoProgramado({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.hora,
    required this.minuto,
    this.repeticion = 'diaria',
    this.dia = 0,
  });

  final int id;
  final String titulo;
  final String texto;
  final int hora;
  final int minuto;

  /// diaria · semanal (dia = 1 lunes … 7 domingo) · mensual (dia del mes).
  final String repeticion;
  final int dia;

  Map<String, Object?> aJson() => {
        'id': id,
        'titulo': titulo,
        'texto': texto,
        'hora': hora,
        'minuto': minuto,
        'repeticion': repeticion,
        'dia': dia,
      };
}

/// Planificador de la plataforma (Android: AlarmManager + notificaciones).
abstract interface class PlanificadorAvisos {
  Future<bool> permiso();
  Future<bool> pedirPermiso();

  /// Sustituye todos los avisos por [avisos]. Devuelve cuántos quedaron.
  Future<int> programar(List<AvisoProgramado> avisos);
}

class PlanificadorAvisosMemoria implements PlanificadorAvisos {
  PlanificadorAvisosMemoria({this.concedido = true});
  bool concedido;
  List<AvisoProgramado> programados = const [];

  @override
  Future<bool> permiso() async => concedido;
  @override
  Future<bool> pedirPermiso() async => concedido;
  @override
  Future<int> programar(List<AvisoProgramado> avisos) async {
    programados = List.of(avisos);
    return avisos.length;
  }
}

/// Calcula los avisos según las preferencias y el plan vigente:
/// * comidas: uno diario por cada comida del plan, a la hora elegida;
/// * seguimiento y progreso: semanal, para registrar el peso en Evolución;
/// * nuevas dietas: el día 1 de cada mes, cuando toca el plan del mes nuevo.
List<AvisoProgramado> calcularAvisos(
  PreferenciasGenerales p,
  PlanMensual? plan,
) {
  final avisos = <AvisoProgramado>[];
  if (p.avisoComidas) {
    final tipos = plan == null
        ? TipoComida.values
        : [for (final c in plan.comidas) c.tipo];
    for (final t in tipos) {
      final (h, m) = PreferenciasGenerales.horaDe(
        p.horasComidas[t.name] ??
            PreferenciasGenerales.horasPorDefecto[t.name]!,
      );
      final comida = plan?.comidas.where((c) => c.tipo == t).firstOrNull;
      avisos.add(
        AvisoProgramado(
          id: 100 + t.index,
          titulo: '${t.etiqueta} · NUTRIAPP',
          texto: comida == null
              ? 'Es la hora de tu ${t.etiqueta.toLowerCase()}. Consulta tu dieta actual.'
              : 'Es la hora de tu ${t.etiqueta.toLowerCase()} (${comida.kcalObjetivo} kcal en tu plan). Toca para ver las opciones.',
          hora: h,
          minuto: m,
        ),
      );
    }
  }
  if (p.avisoProgreso) {
    final (h, m) = PreferenciasGenerales.horaDe(p.horaProgreso);
    avisos.add(
      AvisoProgramado(
        id: 200,
        titulo: 'Seguimiento y progreso',
        texto:
            'Registra tu peso de la semana en Evolución y progreso para ajustar tu plan.',
        hora: h,
        minuto: m,
        repeticion: 'semanal',
        dia: p.diaProgreso,
      ),
    );
  }
  if (p.avisoDietas) {
    avisos.add(
      const AvisoProgramado(
        id: 300,
        titulo: 'Nuevo mes, nuevo plan',
        texto:
            'Ya puedes generar tu dieta personalizada de este mes en NUTRIAPP.',
        hora: 9,
        minuto: 0,
        repeticion: 'mensual',
        dia: 1,
      ),
    );
  }
  return avisos;
}

/// Mantiene programados los avisos reales según Ajustes y el plan vigente.
class ServicioAvisos {
  ServicioAvisos({
    required this.planificador,
    required this.ajustes,
    required this.planVigente,
  });

  final PlanificadorAvisos planificador;
  final ServicioAjustes ajustes;
  final Future<PlanMensual?> Function() planVigente;

  Future<bool> permiso() async {
    try {
      return await planificador.permiso();
    } on Object {
      return false;
    }
  }

  Future<bool> pedirPermiso() => planificador.pedirPermiso();

  /// Programa los avisos activos. Devuelve cuántos quedaron programados.
  Future<int> sincronizar() async {
    PlanMensual? plan;
    try {
      plan = await planVigente();
    } on Object {
      plan = null;
    }
    final lista = calcularAvisos(ajustes.general.value, plan);
    return planificador.programar(lista);
  }

  static String codificar(List<AvisoProgramado> l) =>
      jsonEncode([for (final a in l) a.aJson()]);
}

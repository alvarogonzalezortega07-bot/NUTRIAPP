import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/estilo.dart';

const _meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

/// Título del plan del mes local vigente, p. ej. «DIETA - NOVIEMBRE 2026».
String tituloDietaDelMes(DateTime fecha) =>
    'DIETA - ${_meses[fecha.month - 1]} ${fecha.year}';

/// Portada futurista: las ocho carpetas de neón alrededor de DIETA ACTUAL, con
/// el holograma IA (analizador de alimentos) bajo la carpeta central.
class PantallaInicio extends StatelessWidget {
  const PantallaInicio({
    super.key,
    required this.alAbrir,
    required this.fecha,
    required this.alBuscarAlimentos,
    this.planDelMes,
  });

  final ValueChanged<Carpeta> alAbrir;
  final DateTime fecha;
  final VoidCallback alBuscarAlimentos;

  /// Plan vigente del mes (para mostrar su estado real en la carpeta central).
  final Future<PlanMensual?>? planDelMes;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      // Escala del diseño (400 × 530 unidades): cabe entera en pantalla, en
      // vertical y en horizontal, sin tener que desplazarse.
      final h = math.max(0.72, math.min(r.maxWidth / 400, (r.maxHeight - 24) / 530));
      final ancho = 400 * h;
      final margen = 14 * h; // borde de la pantalla
      final hueco = 16 * h; // separación entre carpetas
      final lateral = (ancho - 2 * margen - 2 * hueco) * 0.29;
      final central = ancho - 2 * margen - 2 * hueco - 2 * lateral - 1;
      Widget carpeta(Carpeta c, double alto, {bool destacada = false, Widget? extra}) => SizedBox(
            height: alto,
            child: CarpetaNeon(
              key: Key('portada_${c.name}'),
              carpeta: c,
              destacada: destacada,
              extra: extra,
              alPulsar: () => alAbrir(c),
            ),
          );
      return Center(
        child: SizedBox(
          width: ancho,
          child: ListView(
            padding: EdgeInsets.fromLTRB(margen, 4 * h, margen, 18 * h),
            children: [
              Text(tituloDietaDelMes(fecha),
                  key: const Key('titulo_mes_portada'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 11.5,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w800)),
              SizedBox(height: 12 * h),
              // Fila superior: Perfil, Evolución y progreso, e Informes.
              Row(
                children: [
                  SizedBox(width: lateral, child: carpeta(Carpeta.perfil, 140 * h)),
                  SizedBox(width: hueco),
                  SizedBox(width: central, child: carpeta(Carpeta.evolucion, 140 * h)),
                  SizedBox(width: hueco),
                  SizedBox(width: lateral, child: carpeta(Carpeta.informes, 140 * h)),
                ],
              ),
              SizedBox(height: hueco + 4 * h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: lateral,
                    child: Column(children: [
                      carpeta(Carpeta.suplementacion, 128 * h),
                      SizedBox(height: hueco + 4 * h),
                      carpeta(Carpeta.compra, 140 * h),
                    ]),
                  ),
                  SizedBox(width: hueco),
                  SizedBox(
                    width: central,
                    child: Column(children: [
                      carpeta(Carpeta.dietaActual, 204 * h,
                          destacada: true, extra: _EstadoPlan(plan: planDelMes)),
                      SizedBox(
                        height: 82 * h + 4 * h,
                        child: PedestalIa(
                            key: const Key('boton_buscar_alimentos'), alPulsar: alBuscarAlimentos),
                      ),
                    ]),
                  ),
                  SizedBox(width: hueco),
                  SizedBox(
                    width: lateral,
                    child: Column(children: [
                      carpeta(Carpeta.misDietas, 128 * h),
                      SizedBox(height: hueco + 4 * h),
                      carpeta(Carpeta.escaner, 140 * h),
                    ]),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// Estado real del plan del mes dentro de la carpeta central.
class _EstadoPlan extends StatelessWidget {
  const _EstadoPlan({this.plan});

  final Future<PlanMensual?>? plan;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PlanMensual?>(
      future: plan,
      builder: (context, snap) {
        final p = snap.data;
        final texto = p == null ? 'Pendiente de generar' : '${p.kcalObjetivo} kcal · ${p.comidas.length} comidas';
        return Container(
          key: Key(p == null ? 'estado_dieta_pendiente' : 'estado_dieta_vigente'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0x55062A0E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(p == null ? Icons.schedule_rounded : Icons.event_available_rounded,
                  color: Colors.white, size: 14),
              const SizedBox(width: 4),
              Text(texto,
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
            ]),
          ),
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../application/dieta/servicio_dietas.dart';
import '../../application/informes/servicio_informes.dart';
import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/estado_async.dart';
import '../widgets/estilo.dart';
import '../widgets/icono_carpeta.dart';
import '../widgets/vista_plan.dart';

/// Carpeta 3 — MIS DIETAS: archivo por año y mes. Solo consulta; las
/// versiones de un mismo mes se conservan todas.
class PantallaMisDietas extends StatefulWidget {
  const PantallaMisDietas({
    super.key,
    required this.servicio,
    required this.informes,
    this.visible = true,
    this.alIrDieta,
  });

  final ServicioDietas servicio;
  final ServicioInformes informes;

  /// ARQ-35: con estado conservado, al volver a verse recarga datos.
  final bool visible;

  /// UX-12: CTA del archivo vacío.
  final VoidCallback? alIrDieta;

  @override
  State<PantallaMisDietas> createState() => _PantallaMisDietasState();
}

class _PantallaMisDietasState extends State<PantallaMisDietas> {
  late Future<List<PlanMensual>> _archivo = widget.servicio.archivo();

  void _reintentar() {
    setState(() {
      _archivo = widget.servicio.archivo();
    });
  }

  @override
  void didUpdateWidget(PantallaMisDietas old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) _reintentar();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PlanMensual>>(
      future: _archivo,
      builder: (context, snap) {
        // PERF-UI-03: con datos previos no se sustituye por spinner
        // (conserva lista y scroll al volver a la carpeta).
        if (snap.connectionState != ConnectionState.done && !snap.hasData) {
          return const EstadoCarga(mensaje: 'Cargando tu archivo de dietas…');
        }
        if (snap.hasError) {
          return EstadoError(
            accion: 'No se pudo leer el archivo',
            error: snap.error,
            alReintentar: _reintentar,
          );
        }
        final planes = snap.data ?? const [];
        if (planes.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Aparicion(
                orden: 0,
                child: CabeceraCarpeta(carpeta: Carpeta.misDietas),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(32, 32, 32, 8),
                child: Text(
                  'Aún no hay dietas archivadas. Genera la primera y '
                  'quedará guardada aquí por meses.',
                  key: Key('archivo_vacio'),
                  textAlign: TextAlign.center,
                ),
              ),
              if (widget.alIrDieta != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: FilledButton.icon(
                    key: const Key('cta_misdietas_dieta'),
                    onPressed: widget.alIrDieta,
                    icon: const Icon(Icons.restaurant_rounded),
                    label: const Text('Generar mi primera dieta'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
            ],
          );
        }
        final anios = {for (final p in planes) p.anio}.toList();
        final meses = {for (final p in planes) '${p.anio}-${p.mes}'}.length;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Aparicion(
              orden: 0,
              child: CabeceraCarpeta(
                carpeta: Carpeta.misDietas,
                pie: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChipCabecera(
                      icono: Icons.calendar_month_rounded,
                      texto: '$meses ${meses == 1 ? 'mes' : 'meses'}',
                      carpeta: Carpeta.misDietas,
                    ),
                    ChipCabecera(
                      icono: Icons.layers_rounded,
                      texto: '${planes.length} '
                          '${planes.length == 1 ? 'versión' : 'versiones'}',
                      carpeta: Carpeta.misDietas,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final anio in anios) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                child: Text(
                  '$anio',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              for (final p in planes.where((x) => x.anio == anio))
                Card(
                  color: colorSuperficieFicha,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ListTile(
                    key: Key('archivo_${p.id}'),
                    leading: const IconoCarpeta(
                      carpeta: Carpeta.misDietas,
                      tamano: 40,
                    ),
                    title: Text(
                      tituloPlan(p),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      'Versión ${p.version} · ${p.kcalObjetivo} kcal/día',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Scaffold(
                          backgroundColor: ColoresApp.fondo,
                          appBar: AppBar(
                            title: Text(tituloPlan(p)),
                            backgroundColor: Carpeta.misDietas.colorClaro,
                          ),
                          body: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              BotonesPdf(plan: p, informes: widget.informes),
                              const SizedBox(height: 12),
                              VistaPlan(plan: p),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../application/dieta/servicio_dietas.dart';
import '../../application/informes/servicio_informes.dart';
import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/estado_async.dart';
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
  });

  final ServicioDietas servicio;
  final ServicioInformes informes;

  /// ARQ-35: con estado conservado, al volver a verse recarga datos.
  final bool visible;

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
        if (snap.connectionState != ConnectionState.done) {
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
            children: const [
              Aparicion(
                orden: 0,
                child: CabeceraCarpeta(carpeta: Carpeta.misDietas),
              ),
              Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aún no hay dietas archivadas. Genera la primera desde DIETA ACTUAL.',
                  key: Key('archivo_vacio'),
                  textAlign: TextAlign.center,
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
                  color: Colors.white,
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

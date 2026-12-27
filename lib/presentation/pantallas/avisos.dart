import 'package:material_ui/material_ui.dart';

import '../../ai/motor_analisis.dart';
import '../../application/actualizacion/servicio_actualizacion.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../tema/tokens.dart';
import '../widgets/estilo.dart';

/// Panel de la campana: estado real de lo que importa ahora mismo
/// (actualización, IA local, plan del mes). Nada inventado.
Future<void> mostrarAvisos(
  BuildContext context, {
  required ServicioActualizacion actualizacion,
  required ServicioClinico clinico,
  required Future<PlanMensual?> planDelMes,
  required ValueChanged<Carpeta> alAbrir,
  required VoidCallback alAjustes,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _HojaAvisos(
      actualizacion: actualizacion,
      clinico: clinico,
      planDelMes: planDelMes,
      alAbrir: alAbrir,
      alAjustes: alAjustes,
    ),
  );
}

class _HojaAvisos extends StatefulWidget {
  const _HojaAvisos({
    required this.actualizacion,
    required this.clinico,
    required this.planDelMes,
    required this.alAbrir,
    required this.alAjustes,
  });

  final ServicioActualizacion actualizacion;
  final ServicioClinico clinico;
  final Future<PlanMensual?> planDelMes;
  final ValueChanged<Carpeta> alAbrir;
  final VoidCallback alAjustes;

  @override
  State<_HojaAvisos> createState() => _HojaAvisosState();
}

class _HojaAvisosState extends State<_HojaAvisos> {
  // UX-20: futuro creado una vez, no en cada build.
  late final Future<InfoIa> _infoIa = widget.clinico.infoIa();

  ServicioActualizacion get actualizacion => widget.actualizacion;
  Future<PlanMensual?> get planDelMes => widget.planDelMes;
  ValueChanged<Carpeta> get alAbrir => widget.alAbrir;
  VoidCallback get alAjustes => widget.alAjustes;

  (IconData, Color, String) _actualizacion() => switch (actualizacion.fase) {
        FaseActualizacion.desactivada => (
            Icons.system_update_rounded,
            Colors.blueGrey,
            'Actualizaciones automáticas no disponibles en esta vista.',
          ),
        FaseActualizacion.alDia => (
            Icons.verified_rounded,
            const Color(0xFF1E9E1A),
            'La app está al día.',
          ),
        FaseActualizacion.descargando => (
            Icons.downloading_rounded,
            const Color(0xFF1252C4),
            'Descargando la versión nueva${actualizacion.progreso != null ? ' (${actualizacion.progreso} %)' : ''}.',
          ),
        FaseActualizacion.lista => (
            Icons.new_releases_rounded,
            const Color(0xFFE2580B),
            'Versión nueva lista: se instala sola al salir de la app.',
          ),
        FaseActualizacion.requiereToque => (
            Icons.lock_open_rounded,
            Tokens.colorError,
            'Falta conceder el permiso de actualizaciones (Ajustes).',
          ),
        FaseActualizacion.error => (
            Icons.error_outline_rounded,
            Tokens.colorError,
            'No se pudo comprobar si hay versión nueva. Se reintentará sola.',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (iA, cA, tA) = _actualizacion();
    return Container(
      key: const Key('hoja_avisos'),
      margin: const EdgeInsets.all(10),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: decoracionCristal(neonCian, radio: 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0x330B2A5B),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.notifications_rounded, color: Color(0xFFE2580B)),
                SizedBox(width: 8),
                Text(
                  'AVISOS',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: Color(0xFF092A43),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Aviso(
              icono: iA,
              color: cA,
              texto: tA,
              alPulsar: actualizacion.fase == FaseActualizacion.requiereToque
                  ? () {
                      Navigator.pop(context);
                      alAjustes();
                    }
                  : null,
            ),
            FutureBuilder<InfoIa>(
              future: _infoIa,
              builder: (context, s) {
                // UX2-03: error de estado IA visible en avisos.
                if (s.hasError) {
                  return const _Aviso(
                    icono: Icons.memory_rounded,
                    color: Tokens.colorError,
                    texto: 'No se pudo comprobar el estado de la IA local.',
                  );
                }
                final i = s.data;
                if (i == null) return const SizedBox.shrink();
                final (ic, co, tx) = switch (i.estado) {
                  EstadoIa.lista => (
                      Icons.memory_rounded,
                      const Color(0xFF1E9E1A),
                      '${i.modelo} lista en el dispositivo.',
                    ),
                  EstadoIa.disponible => (
                      Icons.memory_rounded,
                      const Color(0xFF1252C4),
                      '${i.modelo} verificada; falta la inferencia de comprobación.',
                    ),
                  EstadoIa.descargando => (
                      Icons.memory_rounded,
                      const Color(0xFF1252C4),
                      'Descargando ${i.modelo}${i.progreso != null ? ' (${i.progreso} %)' : ''}.',
                    ),
                  EstadoIa.noInstalada => (
                      Icons.memory_rounded,
                      const Color(0xFFE2580B),
                      '${i.modelo} se descargará sola al entrar.',
                    ),
                  EstadoIa.verificando => (
                      Icons.memory_rounded,
                      const Color(0xFF1252C4),
                      'Verificando ${i.modelo} (SHA-256).',
                    ),
                  EstadoIa.cargando => (
                      Icons.memory_rounded,
                      const Color(0xFF1252C4),
                      'Cargando ${i.modelo} en memoria.',
                    ),
                  EstadoIa.sinConexion => (
                      Icons.memory_rounded,
                      const Color(0xFFE2580B),
                      'Sin conexión: ${i.modelo} se reanudará sola.',
                    ),
                  EstadoIa.sinEspacio => (
                      Icons.memory_rounded,
                      Tokens.colorError,
                      i.detalle ?? 'Espacio insuficiente para ${i.modelo}.',
                    ),
                  EstadoIa.error => (
                      Icons.memory_rounded,
                      Tokens.colorError,
                      'La IA local tuvo un error: ${i.detalle ?? 'se reintentará'}.',
                    ),
                  EstadoIa.enPausa => (
                      Icons.memory_rounded,
                      const Color(0xFFE2580B),
                      '${i.modelo}: descarga en pausa.',
                    ),
                  EstadoIa.noDisponible => (
                      Icons.memory_rounded,
                      Colors.blueGrey,
                      'La IA local no está disponible en esta vista.',
                    ),
                };
                return _Aviso(icono: ic, color: co, texto: tx);
              },
            ),
            FutureBuilder<PlanMensual?>(
              future: planDelMes,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const SizedBox.shrink();
                }
                // UX2-03: error ≠ «dieta pendiente de generar».
                if (s.hasError) {
                  return _Aviso(
                    icono: Icons.restaurant_menu_rounded,
                    color: Tokens.colorError,
                    texto: 'No se pudo comprobar tu dieta de este mes.',
                    alPulsar: () {
                      Navigator.pop(context);
                      alAbrir(Carpeta.dietaActual);
                    },
                  );
                }
                final p = s.data;
                return _Aviso(
                  icono: Icons.restaurant_menu_rounded,
                  color: p == null
                      ? const Color(0xFFE2580B)
                      : const Color(0xFF1E9E1A),
                  texto: p == null
                      ? 'La dieta de este mes está pendiente de generar.'
                      : 'Dieta del mes vigente: ${p.kcalObjetivo} kcal/día.',
                  alPulsar: () {
                    Navigator.pop(context);
                    alAbrir(Carpeta.dietaActual);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.icono,
    required this.color,
    required this.texto,
    this.alPulsar,
  });

  final IconData icono;
  final Color color;
  final String texto;
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          onTap: alPulsar,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icono, color: color),
          ),
          title: Text(
            texto,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          trailing:
              alPulsar == null ? null : const Icon(Icons.chevron_right_rounded),
        ),
      ),
    );
  }
}

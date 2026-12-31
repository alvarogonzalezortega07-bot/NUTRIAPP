import 'dart:async';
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

  // Para mostrar «Sin avisos» solo cuando todo resolvió sin filas.
  bool _iaResueltaSinFila = false;
  bool _planResueltoSinFila = false;

  StreamSubscription<void>? _subActualizacion;

  @override
  void initState() {
    super.initState();
    // RA3-UX-05/06: la hoja refleja cambios en vivo (antes foto fija).
    _subActualizacion = widget.actualizacion.cambios.listen((_) {
      if (mounted) setState(() {});
    });
    unawaited(_infoIa.then((i) {
      final sinFila = i.estado != EstadoIa.descargando &&
          i.estado != EstadoIa.verificando &&
          i.estado != EstadoIa.sinEspacio &&
          i.estado != EstadoIa.error &&
          i.estado != EstadoIa.enPausa;
      if (mounted && sinFila) {
        setState(() => _iaResueltaSinFila = true);
      }
    }, onError: (_) {}));
    unawaited(widget.planDelMes.then((plan) {
      if (mounted && plan != null) {
        setState(() => _planResueltoSinFila = true);
      }
    }, onError: (_) {}));
  }

  @override
  void dispose() {
    unawaited(_subActualizacion?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  ServicioActualizacion get actualizacion => widget.actualizacion;
  Future<PlanMensual?> get planDelMes => widget.planDelMes;
  ValueChanged<Carpeta> get alAbrir => widget.alAbrir;
  VoidCallback get alAjustes => widget.alAjustes;

  /// Solo fases accionables o con progreso real; al día o desactivada
  /// no ocupan fila (interfaz limpia).
  (IconData, Color, String)? _actualizacion() => switch (actualizacion.fase) {
        FaseActualizacion.desactivada || FaseActualizacion.alDia => null,
        FaseActualizacion.descargando => (
            Icons.downloading_rounded,
            acentoTexto(const Color(0xFF1252C4)),
            'Descargando la versión nueva${actualizacion.progreso != null ? ' (${actualizacion.progreso} %)' : ''}.',
          ),
        FaseActualizacion.lista => (
            Icons.new_releases_rounded,
            acentoTexto(const Color(0xFFE2580B)),
            'Versión nueva lista: se instala sola al salir de la app.',
          ),
        FaseActualizacion.requiereToque => (
            Icons.lock_open_rounded,
            acentoTexto(Tokens.colorError),
            'Falta conceder el permiso de actualizaciones (Ajustes).',
          ),
        FaseActualizacion.error => (
            Icons.error_outline_rounded,
            acentoTexto(Tokens.colorError),
            'No se pudo comprobar si hay versión nueva. Se reintentará sola.',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final avisoActualizacion = _actualizacion();
    // RA3-UX-06: hoja con scroll y alto máximo; con escala de texto
    // grande o muchos avisos antes desbordaba sin poder desplazar.
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Container(
        key: const Key('hoja_avisos'),
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: decoracionCristal(neonCian, radio: 26),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorTextoPanelSecundario.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.notifications_rounded,
                        color: Color(0xFFE2580B)),
                    const SizedBox(width: 8),
                    Text(
                      'AVISOS',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: colorTextoPanel,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (avisoActualizacion == null &&
                    _iaResueltaSinFila &&
                    _planResueltoSinFila)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Sin avisos.',
                      key: const Key('sin_avisos'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colorTextoPanelSecundario,
                      ),
                    ),
                  ),
                if (avisoActualizacion != null)
                  _Aviso(
                    icono: avisoActualizacion.$1,
                    color: avisoActualizacion.$2,
                    texto: avisoActualizacion.$3,
                    alPulsar:
                        actualizacion.fase == FaseActualizacion.requiereToque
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
                      return _Aviso(
                        icono: Icons.memory_rounded,
                        color: acentoTexto(Tokens.colorError),
                        texto: 'No se pudo comprobar el estado de la IA local.',
                      );
                    }
                    final i = s.data;
                    if (i == null) return const SizedBox.shrink();
                    // Solo actividad real o error accionable: lista, espera,
                    // carga en memoria o sin conexión no ocupan fila.
                    final aviso = switch (i.estado) {
                      EstadoIa.descargando => (
                          Icons.memory_rounded,
                          acentoTexto(const Color(0xFF1252C4)),
                          'Descargando la IA local${i.progreso != null ? ' (${i.progreso} %)' : ''}.',
                        ),
                      EstadoIa.verificando => (
                          Icons.memory_rounded,
                          acentoTexto(const Color(0xFF1252C4)),
                          'Comprobando que la descarga de la IA local es auténtica.',
                        ),
                      EstadoIa.sinEspacio => (
                          Icons.memory_rounded,
                          acentoTexto(Tokens.colorError),
                          i.detalle ?? 'Espacio insuficiente para la IA local.',
                        ),
                      EstadoIa.error => (
                          Icons.memory_rounded,
                          acentoTexto(Tokens.colorError),
                          'La IA local tuvo un error: ${i.detalle ?? 'se reintentará'}.',
                        ),
                      EstadoIa.enPausa => (
                          Icons.memory_rounded,
                          acentoTexto(const Color(0xFFE2580B)),
                          'Descarga de la IA local en pausa.',
                        ),
                      _ => null,
                    };
                    if (aviso == null) return const SizedBox.shrink();
                    return _Aviso(
                        icono: aviso.$1, color: aviso.$2, texto: aviso.$3);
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
                        color: acentoTexto(Tokens.colorError),
                        texto: 'No se pudo comprobar tu dieta de este mes.',
                        alPulsar: () {
                          Navigator.pop(context);
                          alAbrir(Carpeta.dietaActual);
                        },
                      );
                    }
                    // Dieta vigente: sin fila; solo pendiente es accionable.
                    if (s.data != null) return const SizedBox.shrink();
                    return _Aviso(
                      icono: Icons.restaurant_menu_rounded,
                      color: acentoTexto(const Color(0xFFE2580B)),
                      texto: 'La dieta de este mes está pendiente de generar.',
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
        color: colorSuperficieFicha,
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
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colorTextoPanel,
            ),
          ),
          trailing: alPulsar == null
              ? null
              : Icon(Icons.chevron_right_rounded, color: colorTextoPanel),
        ),
      ),
    );
  }
}

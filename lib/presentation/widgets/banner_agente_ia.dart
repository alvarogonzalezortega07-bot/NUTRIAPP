import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ai/estado_agente.dart';
import '../../application/ia/agente_ia.dart';
import '../tema/carpetas.dart';

/// Estado único del agente: progreso, tamaño, tiempo restante, pausa y aviso
/// de datos móviles. No forma parte del diseño cerrado de la portada.
class BannerAgenteIa extends StatefulWidget {
  const BannerAgenteIa(
      {super.key, required this.agente, this.soloActividad = false});

  final AgenteIa agente;

  /// UX-07: en la portada solo aparece con descarga/pausa/error, para
  /// no alterar su diseño cerrado cuando la IA ya está lista.
  final bool soloActividad;

  @override
  State<BannerAgenteIa> createState() => _BannerAgenteIaState();
}

class _BannerAgenteIaState extends State<BannerAgenteIa> {
  StreamSubscription<void>? _sub;
  EstadoAgente? _e;

  @override
  void initState() {
    super.initState();
    _e = widget.agente.estado;
    _sub = widget.agente.cambios.listen((_) {
      if (mounted) setState(() => _e = widget.agente.estado);
    });
    unawaited(widget.agente.refrescar());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    if (e == null || e.fase == FaseAgente.noDisponible) {
      return const SizedBox.shrink();
    }
    if (widget.soloActividad &&
        e.fase != FaseAgente.descargando &&
        e.fase != FaseAgente.verificando &&
        e.fase != FaseAgente.enPausa &&
        e.fase != FaseAgente.error) {
      return const SizedBox.shrink();
    }
    final pct = e.progreso;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('banner_agente_ia'),
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xF2E8F6FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF8CC8DA)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    e.resumen,
                    key: const Key('estado_agente_ia'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: Color(0xFF092A43),
                    ),
                  ),
                ),
                if (e.fase == FaseAgente.descargando)
                  TextButton(
                    key: const Key('pausar_descarga_ia'),
                    onPressed: () => unawaited(widget.agente.pausar()),
                    child: const Text('Pausar'),
                  ),
                if (e.fase == FaseAgente.enPausa)
                  TextButton(
                    key: const Key('reanudar_descarga_ia'),
                    onPressed: () => unawaited(widget.agente.reanudar()),
                    child: const Text('Reanudar'),
                  ),
                if (e.fase == FaseAgente.analizando)
                  TextButton(
                    key: const Key('cancelar_analisis_ia'),
                    onPressed: () =>
                        unawaited(widget.agente.cancelarAnalisis()),
                    child: const Text('Cancelar'),
                  ),
              ],
            ),
            if (pct != null &&
                (e.fase == FaseAgente.descargando ||
                    e.fase == FaseAgente.enPausa))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(
                  value: pct / 100,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            if (e.datosMoviles && e.fase == FaseAgente.descargando)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Aviso: estás usando datos móviles. Gemma ocupa unos 3,66 GB.',
                  key: Key('aviso_datos_moviles_ia'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45F00),
                  ),
                ),
              ),
            if (e.detalle != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  e.detalle!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: ColoresApp.textoSecundario,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

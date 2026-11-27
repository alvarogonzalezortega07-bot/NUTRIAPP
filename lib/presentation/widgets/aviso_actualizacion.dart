import 'package:material_ui/material_ui.dart';

import '../../application/actualizacion/servicio_actualizacion.dart';
import '../tema/carpetas.dart';

/// Aviso discreto de actualización. Solo pide un toque la primera vez
/// (permiso de Android o confirmación); después todo es automático.
class AvisoActualizacion extends StatelessWidget {
  const AvisoActualizacion({super.key, required this.servicio});

  final ServicioActualizacion servicio;

  @override
  Widget build(BuildContext context) {
    final v = servicio.disponible;
    final (texto, boton) = switch (servicio.fase) {
      FaseActualizacion.descargando =>
        ('⬇️ Descargando NUTRIAPP ${v?.version ?? ''} · ${servicio.progreso ?? 0} %', false),
      FaseActualizacion.lista =>
        ('✨ NUTRIAPP ${v?.version ?? ''} lista: se instalará sola al salir de la app', false),
      FaseActualizacion.requiereToque =>
        ('🔄 NUTRIAPP ${v?.version ?? ''} lista. Toca para activar las actualizaciones automáticas', true),
      _ => ('', false),
    };
    if (texto.isEmpty) return const SizedBox.shrink();
    return Material(
      key: const Key('aviso_actualizacion'),
      color: Colors.transparent,
      child: InkWell(
        onTap: boton ? servicio.actualizarAhora : null,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [
              Carpeta.informes.colorOscuro,
              Carpeta.suplementacion.colorOscuro,
            ]),
          ),
          child: Row(children: [
            Expanded(
              child: Text(texto,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            if (boton) ...[
              const SizedBox(width: 8),
              const Icon(Icons.system_update_rounded, color: Colors.white),
            ],
          ]),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Barra superior. En Inicio: marca y Ajustes. En cualquier carpeta:
/// botón Inicio (arriba a la izquierda), botón Atrás y título con el color
/// propio de la carpeta.
class BarraSuperior extends StatelessWidget {
  const BarraSuperior({
    super.key,
    required this.carpeta,
    required this.alInicio,
    required this.alAtras,
    required this.alAjustes,
  });

  final Carpeta carpeta;
  final VoidCallback alInicio;
  final VoidCallback alAtras;
  final VoidCallback alAjustes;

  @override
  Widget build(BuildContext context) {
    final enInicio = carpeta == Carpeta.inicio;
    final colorTexto = enInicio ? ColoresApp.texto : carpeta.textoSobreColor;
    return Container(
      decoration: BoxDecoration(
        gradient: enInicio ? null : carpeta.degradado,
        color: enInicio ? ColoresApp.fondo : null,
        borderRadius: enInicio
            ? null
            : const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
          child: Row(
            children: [
              _BotonRedondo(
                key: const Key('boton_inicio'),
                icono: Icons.home_rounded,
                etiqueta: 'Inicio',
                color: colorTexto,
                fondo: enInicio
                    ? Carpeta.inicio.colorOscuro.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.22),
                alPulsar: alInicio,
              ),
              if (!enInicio) ...[
                const SizedBox(width: 6),
                _BotonRedondo(
                  key: const Key('boton_atras'),
                  icono: Icons.arrow_back_rounded,
                  etiqueta: 'Atrás',
                  color: colorTexto,
                  fondo: Colors.white.withValues(alpha: 0.22),
                  alPulsar: alAtras,
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        enInicio ? 'NUTRIAPP' : carpeta.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorTexto,
                          fontSize: enInicio ? 22 : 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: enInicio ? 0.6 : 0.2,
                        ),
                      ),
                    ),
                    Text(
                      carpeta.descripcion,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: colorTexto.withValues(alpha: 0.85),
                          fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (enInicio)
                _BotonRedondo(
                  key: const Key('boton_ajustes'),
                  icono: Icons.settings_rounded,
                  etiqueta: 'Ajustes',
                  color: ColoresApp.texto,
                  fondo: Colors.white,
                  alPulsar: alAjustes,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.color,
    required this.fondo,
    required this.alPulsar,
  });

  final IconData icono;
  final String etiqueta;
  final Color color;
  final Color fondo;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: etiqueta,
      child: Material(
        color: fondo,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: alPulsar,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(icono, color: color, semanticLabel: etiqueta),
          ),
        ),
      ),
    );
  }
}

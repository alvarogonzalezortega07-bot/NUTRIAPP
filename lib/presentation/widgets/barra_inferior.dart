import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'icono_carpeta.dart';

/// Barra inferior persistente: Inicio + 8 carpetas, con desplazamiento
/// horizontal en pantallas estrechas y apartado activo resaltado.
class BarraInferior extends StatelessWidget {
  const BarraInferior({
    super.key,
    required this.activa,
    required this.alSeleccionar,
  });

  final Carpeta activa;
  final ValueChanged<Carpeta> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 12,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 82,
          child: LayoutBuilder(builder: (context, restricciones) {
            const anchoMinimo = 70.0;
            final cabenTodas =
                restricciones.maxWidth >= anchoMinimo * Carpeta.values.length;
            final elementos = [
              for (final c in Carpeta.values)
                _Elemento(
                  carpeta: c,
                  activa: c == activa,
                  ancho: cabenTodas
                      ? restricciones.maxWidth / Carpeta.values.length
                      : anchoMinimo,
                  alPulsar: () => alSeleccionar(c),
                ),
            ];
            return ListView(
              key: const Key('barra_inferior'),
              scrollDirection: Axis.horizontal,
              physics: cabenTodas
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(),
              children: elementos,
            );
          }),
        ),
      ),
    );
  }
}

class _Elemento extends StatelessWidget {
  const _Elemento({
    required this.carpeta,
    required this.activa,
    required this.ancho,
    required this.alPulsar,
  });

  final Carpeta carpeta;
  final bool activa;
  final double ancho;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activa,
      label: carpeta.etiquetaCorta,
      child: InkWell(
        onTap: alPulsar,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: ancho,
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            color: activa ? const Color(0xFFEEF5EF) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: activa ? carpeta.colorOscuro : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconoCarpeta(carpeta: carpeta, tamano: 32),
              const SizedBox(height: 4),
              Text(
                carpeta.etiquetaCorta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: activa ? FontWeight.w700 : FontWeight.w500,
                  color: activa ? ColoresApp.texto : ColoresApp.textoSecundario,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

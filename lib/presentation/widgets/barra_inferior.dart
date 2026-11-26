import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'icono_carpeta.dart';

/// Barra inferior ligera con los mismos iconos 3D de la portada: Perfil,
/// Informes, DIETA ACTUAL (central y destacada) y Mis dietas. El resto de
/// apartados (Suplementos, Evolución, Escáner, Compra) se abre desde la
/// portada.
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
      elevation: 16,
      shadowColor: const Color(0x33000000),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              for (final c in Carpeta.barraIzquierda)
                Expanded(
                  child: _Elemento(
                    key: Key('barra_${c.name}'),
                    etiqueta: c.etiquetaCorta,
                    carpeta: c,
                    color: c.colorOscuro,
                    activa: c == activa,
                    alPulsar: () => alSeleccionar(c),
                  ),
                ),
              Expanded(
                child: _BotonCentral(
                  activa: activa == Carpeta.dietaActual,
                  alPulsar: () => alSeleccionar(Carpeta.dietaActual),
                ),
              ),
              for (final c in Carpeta.barraDerecha)
                Expanded(
                  child: _Elemento(
                    key: Key('barra_${c.name}'),
                    etiqueta: c.etiquetaCorta,
                    carpeta: c,
                    color: c.colorOscuro,
                    activa: c == activa,
                    alPulsar: () => alSeleccionar(c),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Elemento extends StatelessWidget {
  const _Elemento({
    super.key,
    required this.etiqueta,
    required this.carpeta,
    required this.color,
    required this.activa,
    required this.alPulsar,
  });

  final String etiqueta;

  final Carpeta carpeta;
  final Color color;
  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final c = carpeta;
    return Semantics(
      button: true,
      selected: activa,
      label: etiqueta,
      excludeSemantics: true,
      child: InkWell(
        onTap: alPulsar,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: activa ? color.withValues(alpha: 0.14) : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: activa ? 1.12 : 1.0,
                child: IconoCarpeta(carpeta: c, tamano: 32),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: activa ? FontWeight.w800 : FontWeight.w500,
                color: activa ? color : ColoresApp.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonCentral extends StatelessWidget {
  const _BotonCentral({required this.activa, required this.alPulsar});

  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activa,
      label: Carpeta.dietaActual.etiquetaCorta,
      excludeSemantics: true,
      child: InkWell(
        onTap: alPulsar,
        customBorder: const CircleBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: activa ? 1.06 : 1.0,
              child: const IconoCarpeta(carpeta: Carpeta.dietaActual, tamano: 42),
            ),
            const SizedBox(height: 1),
            Text(
              Carpeta.dietaActual.etiquetaCorta,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Carpeta.dietaActual.colorOscuro,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

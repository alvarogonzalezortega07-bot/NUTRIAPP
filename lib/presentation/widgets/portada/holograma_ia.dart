
import 'package:material_ui/material_ui.dart';

import '../estilo.dart';

/// Holograma central de inteligencia artificial: plataforma metálica
/// luminosa, anillos de luz y chip «IA» (pieza del diseño matriz).
/// Al pulsarlo se abre el análisis de cualquier alimento con la IA.
class HologramaIa extends StatelessWidget {
  const HologramaIa({super.key, required this.alPulsar});

  final VoidCallback alPulsar;

  /// Pieza del diseño matriz: plataforma metálica con anillos de luz y chip
  /// «IA», recortada del propio diseño.
  static const imagen = 'assets/portada/c2_plataforma.png';

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final w = r.maxWidth, h = r.maxHeight;
      return Semantics(
        button: true,
        label: 'Buscar y analizar cualquier alimento con la IA',
        onTap: alPulsar,
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Image.asset(imagen,
                  fit: BoxFit.contain, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
            ),
          ),
          Positioned(
            left: w * 0.22,
            right: w * 0.22,
            top: 0,
            bottom: 0,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const Key('boton_buscar_alimentos'),
                onTap: alPulsar,
                borderRadius: BorderRadius.circular(h * 0.3),
                splashColor: neonCian.withValues(alpha: 0.3),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

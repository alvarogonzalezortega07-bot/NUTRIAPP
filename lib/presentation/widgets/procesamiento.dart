import 'package:material_ui/material_ui.dart';

import 'superficies.dart';

class NucleoHolografico extends StatelessWidget {
  const NucleoHolografico({super.key, this.tamano = 48, this.enCurso = false});

  final double tamano;
  final bool enCurso;

  @override
  Widget build(BuildContext context) {
    final animar = enCurso && !MediaQuery.disableAnimationsOf(context);
    final brillo = intensidadLuminosidad(AmbienteVisual.de(context));
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: tamano,
        child: Stack(
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: azulNutriapp,
                border: Border.all(color: cianNutriapp.withValues(alpha: .55)),
                boxShadow: [
                  if (brillo > 0)
                    BoxShadow(
                      color: cianNutriapp.withValues(alpha: brillo * .68),
                      blurRadius: tamano * .36,
                    ),
                ],
              ),
              child: SizedBox.square(
                dimension: tamano * .78,
                child: Icon(Icons.memory_rounded,
                    color: cianNutriapp, size: tamano * .52),
              ),
            ),
            if (animar)
              const SizedBox.expand(
                child: CircularProgressIndicator(
                  color: cianNutriapp,
                  backgroundColor: Color(0x5075EFFF),
                  strokeWidth: 2,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class EstadoProcesamiento extends StatelessWidget {
  const EstadoProcesamiento({
    super.key,
    required this.fase,
    this.progreso,
  });

  final String fase;
  final double? progreso;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: marcoLuminoso(context: context, claro: true, radio: 13),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Row(
              children: [
                const NucleoHolografico(tamano: 34, enCurso: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(fase,
                          style: const TextStyle(
                            color: azulNutriapp,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          )),
                      if (progreso != null) ...[
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: progreso!.clamp(0, 1)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

import 'package:material_ui/material_ui.dart';

import '../../application/ajustes/servicio_ajustes.dart';
import 'estilo.dart';
import 'fondo_ia.dart';

/// Fondo común de la portada y de todas las pantallas interiores: la red
/// neuronal futurista de [FondoIA], vectorial y siempre nítida.
///
/// Se monta una sola vez en la raíz de la app (detrás del Scaffold), así
/// continúa idéntico al navegar entre apartados y abarca la barra de estado,
/// los extremos y la barra inferior. En los interiores ([interior]) añade un
/// velo azul noche para que paneles, campos, gráficos y textos se lean.
/// Imagen del fondo común (portada e interiores).
const recursoFondoInvernadero = 'assets/portada/fondo_invernadero.jpg';

class FondoEcosistema extends StatelessWidget {
  const FondoEcosistema({super.key, this.interior = false});

  final bool interior;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // El fondo del diseño de referencia (invernadero bio-tecnológico),
            // sin carpetas, reconstruido por IA y ampliado ×4. Si faltara, el
            // fondo vectorial equivalente.
            Image.asset(
              recursoFondoInvernadero,
              // PERF-UI-04: decodificar a ancho de pantalla, no 1408×3040.
              cacheWidth: (MediaQuery.sizeOf(context).width *
                      MediaQuery.devicePixelRatioOf(context))
                  .ceil()
                  .clamp(360, 1440),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              errorBuilder: (context, error, pila) => FondoIA(
                intensidad:
                    estiloActual.resplandor ? estiloActual.intensidad : 0.3,
              ),
            ),
            // Tono nocturno azul del diseño de referencia (el centro reconstruido
            // por la IA queda algo más claro): velo suave en la portada.
            if (!interior)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x14031226),
                      Color(0x5C031226),
                      Color(0x47031226),
                      Color(0x1A031226),
                    ],
                    stops: [0, 0.4, 0.75, 1],
                  ),
                ),
              ),
            if (interior)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x8C031522),
                      Color(0x66041C30),
                      Color(0x80031522),
                    ],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
            if (estiloActual.modo == ModoVisual.nocturno)
              const ColoredBox(color: Color(0x99020812)),
          ],
        ),
      ),
    );
  }
}

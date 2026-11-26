import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import '../widgets/icono_carpeta.dart';

/// Contenido provisional de una carpeta aún no desarrollada. Indica la fase
/// del plan en la que se implementará; nunca simula funciones inexistentes.
class PantallaCarpetaPendiente extends StatelessWidget {
  const PantallaCarpetaPendiente({
    super.key,
    required this.carpeta,
    required this.fase,
  });

  final Carpeta carpeta;
  final String fase;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconoCarpeta(carpeta: carpeta, tamano: 96),
            const SizedBox(height: 20),
            Text(
              carpeta.titulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: carpeta.colorOscuro),
            ),
            const SizedBox(height: 6),
            Text(
              'En desarrollo: $fase',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15, color: ColoresApp.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }
}

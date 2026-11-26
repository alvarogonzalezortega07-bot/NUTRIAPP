import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import '../widgets/icono_carpeta.dart';

/// Pantalla provisional de una carpeta aún no desarrollada. Indica la fase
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CabeceraCarpeta(carpeta: carpeta),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconoCarpeta(carpeta: carpeta, tamano: 72),
                  const SizedBox(height: 16),
                  Text(
                    'En desarrollo: $fase',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Cabecera coloreada común a todas las carpetas.
class CabeceraCarpeta extends StatelessWidget {
  const CabeceraCarpeta({super.key, required this.carpeta, this.subtitulo});

  final Carpeta carpeta;
  final String? subtitulo;

  @override
  Widget build(BuildContext context) {
    final sub = subtitulo;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: carpeta.degradado,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                carpeta.titulo,
                style: TextStyle(
                  color: carpeta.textoSobreColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (sub != null) ...[
              const SizedBox(height: 4),
              Text(sub,
                  style: TextStyle(
                      color: carpeta.textoSobreColor, fontSize: 12.5)),
            ],
          ],
        ),
      ),
    );
  }
}

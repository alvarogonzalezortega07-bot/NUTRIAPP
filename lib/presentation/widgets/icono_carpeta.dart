import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Icono 3D de carpeta: base con degradado, canto inferior más oscuro,
/// brillo superior, sombra de color y pictograma con relieve.
class IconoCarpeta extends StatelessWidget {
  const IconoCarpeta({super.key, required this.carpeta, this.tamano = 48});

  final Carpeta carpeta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(tamano * 0.32);
    final canto = tamano * 0.07;
    return SizedBox(
      width: tamano,
      height: tamano + canto,
      child: Stack(
        children: [
          // Canto inferior (da volumen).
          Positioned(
            left: 0,
            right: 0,
            top: canto,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radio,
                color: Color.lerp(carpeta.colorOscuro, Colors.black, 0.25),
                boxShadow: [
                  BoxShadow(
                    color: carpeta.colorOscuro.withValues(alpha: 0.40),
                    blurRadius: tamano * 0.30,
                    offset: Offset(0, tamano * 0.14),
                  ),
                ],
              ),
            ),
          ),
          // Cara principal.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: tamano,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radio,
                gradient: carpeta.degradado,
              ),
            ),
          ),
          // Brillo superior.
          Positioned(
            left: tamano * 0.10,
            right: tamano * 0.10,
            top: tamano * 0.06,
            height: tamano * 0.42,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(tamano * 0.26),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.55),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // Pictograma con relieve.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: tamano,
            child: Center(
              child: Icon(
                carpeta.icono,
                size: tamano * 0.52,
                color: carpeta.textoSobreColor,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: tamano * 0.06,
                    offset: Offset(0, tamano * 0.03),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

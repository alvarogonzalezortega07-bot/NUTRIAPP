import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Icono con volumen: degradado, sombra suave y brillo superior.
class IconoCarpeta extends StatelessWidget {
  const IconoCarpeta({super.key, required this.carpeta, this.tamano = 44});

  final Carpeta carpeta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        gradient: carpeta.degradado,
        borderRadius: BorderRadius.circular(tamano / 3),
        boxShadow: [
          BoxShadow(
            color: carpeta.colorOscuro.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(carpeta.icono, color: Colors.white, size: tamano * 0.52),
    );
  }
}

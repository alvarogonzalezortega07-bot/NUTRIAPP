import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Botón 3D de cada apartado: pastilla con relieve (canto inferior, brillo
/// y sombra de color) en blanco perla degradado, para que el emblema se vea
/// nítido sobre el recuadro de color. El emblema es un pictograma extruido
/// en 3D: capas de profundidad, cara sombreada con el color del apartado y
/// reflejo especular.
class IconoCarpeta extends StatelessWidget {
  const IconoCarpeta({super.key, required this.carpeta, this.tamano = 48});

  final Carpeta carpeta;
  final double tamano;

  static const _perla1 = Color(0xFFFFFFFF);
  static const _perla2 = Color(0xFFF3F1EC);
  static const _perla3 = Color(0xFFE2E0DA);

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(tamano * 0.30);
    final canto = tamano * 0.07;
    return SizedBox(
      width: tamano,
      height: tamano + canto,
      child: Stack(
        children: [
          // Canto inferior perlado (volumen del botón) y sombra de color.
          Positioned(
            left: 0,
            right: 0,
            top: canto,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radio,
                color: Color.lerp(_perla3, carpeta.colorOscuro, 0.18),
                boxShadow: [
                  BoxShadow(
                    color: carpeta.colorOscuro.withValues(alpha: 0.45),
                    blurRadius: tamano * 0.28,
                    offset: Offset(0, tamano * 0.13),
                  ),
                ],
              ),
            ),
          ),
          // Cara en blanco perla degradado con un leve reflejo iridiscente.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: tamano,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radio,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _perla1,
                    _perla2,
                    Color.lerp(_perla3, carpeta.colorClaro, 0.10)!,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.9),
                    width: tamano * 0.015),
              ),
            ),
          ),
          // Brillo superior.
          Positioned(
            left: tamano * 0.10,
            right: tamano * 0.10,
            top: tamano * 0.05,
            height: tamano * 0.36,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(tamano * 0.24),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.95),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: tamano,
            child: Center(
              child: EmblemaTresD(carpeta: carpeta, tamano: tamano * 0.58),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pictograma extruido en 3D con el color del apartado.
class EmblemaTresD extends StatelessWidget {
  const EmblemaTresD({super.key, required this.carpeta, required this.tamano});

  final Carpeta carpeta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final icono = carpeta.icono;
    final profundidad = (tamano * 0.09).clamp(1.5, 8.0);
    final pasos = (profundidad / 0.8).ceil();
    final lateral = Color.lerp(carpeta.colorOscuro, Colors.black, 0.40)!;
    return SizedBox(
      width: tamano,
      height: tamano + profundidad,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Sombra proyectada suave.
          Positioned(
            top: profundidad * 1.6,
            left: profundidad * 0.4,
            child: Icon(icono,
                size: tamano,
                color: carpeta.colorOscuro.withValues(alpha: 0.18)),
          ),
          // Capas laterales (extrusión).
          for (var i = pasos; i >= 1; i--)
            Positioned(
              top: profundidad * i / pasos,
              left: 0,
              child: Icon(icono,
                  size: tamano,
                  color: Color.lerp(lateral, carpeta.colorOscuro,
                      1 - i / pasos * 0.6)),
            ),
          // Cara frontal sombreada.
          Positioned(
            top: 0,
            left: 0,
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(carpeta.colorClaro, Colors.white, 0.15)!,
                  carpeta.colorOscuro,
                ],
              ).createShader(r),
              child: Icon(icono, size: tamano, color: Colors.white),
            ),
          ),
          // Reflejo especular en la mitad superior.
          Positioned(
            top: 0,
            left: 0,
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.60),
                  Colors.white.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.5],
              ).createShader(r),
              child: Icon(icono, size: tamano, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

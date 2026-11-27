import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Pulsador cuadrado de cada apartado (el mismo en la portada, la barra
/// inferior y las cabeceras): cristal claro esmerilado con borde luminoso,
/// halo de luz, ilustración 3D realista renderizada con Blender (Cycles) y
/// efecto de hundirse al pulsar.
class IconoCarpeta extends StatefulWidget {
  const IconoCarpeta({super.key, required this.carpeta, this.tamano = 48});

  final Carpeta carpeta;
  final double tamano;

  @override
  State<IconoCarpeta> createState() => _IconoCarpetaState();
}

class _IconoCarpetaState extends State<IconoCarpeta> {
  bool _pulsado = false;

  void _pulsar(bool v) {
    if (_pulsado != v) setState(() => _pulsado = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.carpeta;
    final t = widget.tamano;
    final hundido = _pulsado ? t * 0.05 : 0.0;
    // Listener no consume el toque: el recuadro que lo contiene sigue
    // recibiendo la pulsación.
    return Listener(
      onPointerDown: (_) => _pulsar(true),
      onPointerUp: (_) => _pulsar(false),
      onPointerCancel: (_) => _pulsar(false),
      child: SizedBox(
        width: t,
        height: t * 1.08,
        child: Stack(
          children: [
            // Base y sombra de color (se reduce al hundirse).
            Positioned(
              left: 0,
              right: 0,
              top: t * 0.08,
              height: t,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 110),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(t * 0.28),
                  color: Color.lerp(c.colorClaro, c.colorOscuro, 0.45),
                  boxShadow: [
                    BoxShadow(
                      color: c.colorClaro.withValues(alpha: _pulsado ? 0.30 : 0.55),
                      blurRadius: t * 0.22,
                      spreadRadius: -t * 0.04,
                    ),
                    BoxShadow(
                      color: c.colorOscuro.withValues(alpha: _pulsado ? 0.25 : 0.50),
                      blurRadius: t * (_pulsado ? 0.10 : 0.26),
                      offset: Offset(0, t * (_pulsado ? 0.03 : 0.12)),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 110),
              left: 0,
              right: 0,
              top: hundido,
              height: t,
              child: _Cupula(carpeta: c, tamano: t),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cupula extends StatelessWidget {
  const _Cupula({required this.carpeta, required this.tamano});

  final Carpeta carpeta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final t = tamano;
    final radio = t * 0.28;
    final claro = carpeta.colorClaro;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Cristal claro esmerilado con borde luminoso del color del apartado.
        Container(
          width: t,
          height: t,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radio),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                Color.lerp(Colors.white, claro, 0.10)!,
                Color.lerp(Colors.white, claro, 0.28)!,
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
            border: Border.all(color: Colors.white, width: (t * 0.025).clamp(1.0, 3.0)),
            boxShadow: [
              BoxShadow(color: claro.withValues(alpha: 0.55), blurRadius: t * 0.18, spreadRadius: -t * 0.02),
            ],
          ),
        ),
        // Halo de luz detrás de la ilustración.
        Container(
          width: t * 0.78,
          height: t * 0.78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              Colors.white,
              Colors.white.withValues(alpha: 0.0),
            ]),
          ),
        ),
        // Sombra suave de apoyo.
        Positioned(
          bottom: t * 0.10,
          child: Container(
            width: t * 0.52,
            height: t * 0.09,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(t),
              gradient: RadialGradient(colors: [
                Color.lerp(carpeta.colorOscuro, Colors.black, 0.3)!.withValues(alpha: 0.30),
                Colors.transparent,
              ]),
            ),
          ),
        ),
        // Reflejo de cristal.
        Positioned(
          top: t * 0.06,
          left: t * 0.10,
          child: IgnorePointer(
            child: Container(
              width: t * 0.5,
              height: t * 0.16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(t * 0.1),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white.withValues(alpha: 0.85), Colors.white.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
        ),
        // Ilustración 3D realista (render propio con Blender).
        Image.asset(
          carpeta.imagen,
          width: t * 0.84,
          height: t * 0.84,
          filterQuality: FilterQuality.high,
          semanticLabel: carpeta.etiquetaCorta,
          errorBuilder: (context, error, pila) => Icon(carpeta.icono, size: t * 0.5, color: carpeta.colorOscuro),
        ),
      ],
    );
  }
}

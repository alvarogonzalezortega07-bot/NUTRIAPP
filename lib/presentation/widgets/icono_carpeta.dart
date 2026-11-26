import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Pulsador 3D de cada apartado: bisel exterior con el color del tema,
/// cúpula en blanco perla con brillo y sombra interior, ilustración 3D
/// realista (Fluent Emoji 3D, MIT) y efecto de hundirse al pulsar.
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
                  shape: BoxShape.circle,
                  color: Color.lerp(c.colorOscuro, Colors.black, 0.35),
                  boxShadow: [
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
    return Stack(
      alignment: Alignment.center,
      children: [
        // Bisel exterior con el color del apartado.
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(carpeta.colorClaro, Colors.white, 0.45)!,
                carpeta.colorClaro,
                carpeta.colorOscuro,
              ],
            ),
          ),
          child: SizedBox(width: t, height: t),
        ),
        // Cúpula en blanco perla (degradado radial con reflejo).
        Container(
          width: t * 0.84,
          height: t * 0.84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(-0.35, -0.45),
              radius: 1.05,
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFF7F5F0),
                Color(0xFFE6E2DA),
              ],
              stops: [0.0, 0.55, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: t * 0.05,
                offset: Offset(0, t * 0.02),
              ),
            ],
          ),
        ),
        // Brillo especular superior de la cúpula.
        Positioned(
          top: t * 0.11,
          child: IgnorePointer(
            child: Container(
              width: t * 0.50,
              height: t * 0.22,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.elliptical(t * 0.25, t * 0.11)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.85),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Ilustración 3D realista.
        Image.asset(
          carpeta.imagen,
          width: t * 0.56,
          height: t * 0.56,
          filterQuality: FilterQuality.high,
          semanticLabel: carpeta.etiquetaCorta,
          errorBuilder: (context, error, pila) => Icon(carpeta.icono,
              size: t * 0.46, color: carpeta.colorOscuro),
        ),
      ],
    );
  }
}

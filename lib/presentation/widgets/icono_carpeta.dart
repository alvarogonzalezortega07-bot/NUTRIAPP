import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Pulsador cuadrado futurista de cada apartado: base de cristal oscuro con
/// aro de neón en el color del tema, panel interior en blanco perla con
/// reflejo, marcas de visor en las esquinas, ilustración 3D realista
/// (Fluent Emoji 3D, MIT) y efecto de hundirse al pulsar.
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
                  color: Color.lerp(c.colorOscuro, Colors.black, 0.45),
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
    return Stack(
      alignment: Alignment.center,
      children: [
        // Aro de neón: degradado vivo del apartado sobre cristal oscuro.
        Container(
          width: t,
          height: t,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radio),
            gradient: SweepGradient(
              colors: [
                Color.lerp(carpeta.colorClaro, Colors.white, 0.55)!,
                carpeta.colorClaro,
                carpeta.colorOscuro,
                carpeta.colorClaro,
                Color.lerp(carpeta.colorClaro, Colors.white, 0.55)!,
              ],
            ),
          ),
        ),
        // Cristal oscuro entre el aro y el panel perla.
        Container(
          width: t * 0.92,
          height: t * 0.92,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radio * 0.88),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(carpeta.colorOscuro, const Color(0xFF0B1020), 0.55)!,
                const Color(0xFF0B1020),
              ],
            ),
          ),
        ),
        // Panel interior en blanco perla con un toque del color del tema.
        Container(
          width: t * 0.82,
          height: t * 0.82,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radio * 0.74),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFFFFFFFF),
                const Color(0xFFF6F4EF),
                Color.lerp(const Color(0xFFE9E5DD), carpeta.colorClaro, 0.18)!,
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: carpeta.colorClaro.withValues(alpha: 0.45),
                blurRadius: t * 0.06,
              ),
            ],
          ),
        ),
        // Marcas de visor en las esquinas (toque futurista).
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PintorVisor(color: carpeta.colorOscuro, t: t),
            ),
          ),
        ),
        // Reflejo diagonal de cristal.
        Positioned(
          top: t * 0.10,
          left: t * 0.10,
          child: IgnorePointer(
            child: Container(
              width: t * 0.46,
              height: t * 0.20,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(t * 0.12),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.9),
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
          width: t * 0.60,
          height: t * 0.60,
          filterQuality: FilterQuality.high,
          semanticLabel: carpeta.etiquetaCorta,
          errorBuilder: (context, error, pila) => Icon(carpeta.icono,
              size: t * 0.46, color: carpeta.colorOscuro),
        ),
      ],
    );
  }
}

class _PintorVisor extends CustomPainter {
  _PintorVisor({required this.color, required this.t});

  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t < 40) return; // En la barra inferior el visor sería ruido.
    final p = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = t * 0.022
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final m = size.width * 0.17;
    final l = size.width * 0.10;
    final w = size.width;
    final h = size.height;
    for (final (x, y, dx, dy) in [
      (m, m, 1.0, 1.0),
      (w - m, m, -1.0, 1.0),
      (m, h - m, 1.0, -1.0),
      (w - m, h - m, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + l * dx, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + l * dy), p);
    }
  }

  @override
  bool shouldRepaint(_PintorVisor old) => old.color != color || old.t != t;
}

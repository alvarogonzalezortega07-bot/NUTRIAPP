import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Pulsador cuadrado «IA futurista» de cada apartado (el mismo en la
/// portada y en la barra inferior): aro holográfico neón + cian, núcleo
/// oscuro con circuitos de red neuronal, rejilla, halo de energía,
/// ilustración 3D (Fluent Emoji 3D, MIT), distintivo «IA» y efecto de
/// hundirse al pulsar.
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

  static const _noche = Color(0xFF070B1A);
  static const _cian = Color(0xFF39E6FF);

  @override
  Widget build(BuildContext context) {
    final t = tamano;
    final radio = t * 0.28;
    final claro = carpeta.colorClaro;
    final neon = Color.lerp(claro, Colors.white, 0.35)!;
    return Stack(
      alignment: Alignment.center,
      children: [
        // Aro holográfico: neón del apartado + cian «IA».
        Container(
          width: t,
          height: t,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radio),
            gradient: SweepGradient(
              colors: [_cian, neon, carpeta.colorOscuro, claro, _cian],
              stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
            ),
            boxShadow: [BoxShadow(color: _cian.withValues(alpha: 0.35), blurRadius: t * 0.12)],
          ),
        ),
        // Núcleo oscuro con brillo del apartado (pantalla holográfica).
        Container(
          width: t * 0.90,
          height: t * 0.90,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radio * 0.86),
            gradient: RadialGradient(
              center: const Alignment(0, -0.1),
              radius: 0.85,
              colors: [
                Color.lerp(carpeta.colorOscuro, _noche, 0.15)!,
                Color.lerp(carpeta.colorOscuro, _noche, 0.65)!,
                _noche,
              ],
              stops: const [0.0, 0.6, 1.0],
            ),
          ),
        ),
        // Circuitos de red neuronal, rejilla y visor.
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PintorCircuito(neon: neon, cian: _cian, t: t),
            ),
          ),
        ),
        // Halo de energía detrás de la ilustración.
        Container(
          width: t * 0.62,
          height: t * 0.62,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              neon.withValues(alpha: 0.75),
              claro.withValues(alpha: 0.25),
              claro.withValues(alpha: 0.0),
            ], stops: const [0.0, 0.55, 1.0]),
          ),
        ),
        // Reflejo de cristal superior.
        Positioned(
          top: t * 0.07,
          left: t * 0.12,
          right: t * 0.12,
          child: IgnorePointer(
            child: Container(
              height: t * 0.16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(t * 0.10),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
        ),
        // Ilustración 3D con resplandor.
        Container(
          decoration: BoxDecoration(
            boxShadow: [BoxShadow(color: neon.withValues(alpha: 0.55), blurRadius: t * 0.14)],
            shape: BoxShape.circle,
          ),
          child: Image.asset(
            carpeta.imagen,
            width: t * 0.56,
            height: t * 0.56,
            filterQuality: FilterQuality.high,
            semanticLabel: carpeta.etiquetaCorta,
            errorBuilder: (context, error, pila) => Icon(carpeta.icono, size: t * 0.44, color: neon),
          ),
        ),
        // Distintivo «IA».
        if (t >= 40)
          Positioned(
            top: t * 0.075,
            right: t * 0.075,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: t * 0.04, vertical: t * 0.012),
              decoration: BoxDecoration(
                color: _noche,
                borderRadius: BorderRadius.circular(t * 0.06),
                border: Border.all(color: _cian, width: t * 0.012),
                boxShadow: [BoxShadow(color: _cian.withValues(alpha: 0.6), blurRadius: t * 0.05)],
              ),
              child: Text('IA',
                  style: TextStyle(
                      color: _cian,
                      fontSize: t * 0.105,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                      letterSpacing: t * 0.006)),
            ),
          )
        else
          Positioned(
            top: t * 0.12,
            right: t * 0.12,
            child: Container(
              width: t * 0.12,
              height: t * 0.12,
              decoration: BoxDecoration(
                color: _cian,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: _cian, blurRadius: t * 0.08)],
              ),
            ),
          ),
      ],
    );
  }
}

/// Trazas de circuito con nodos (red neuronal), rejilla tenue y marcas de
/// visor en las esquinas.
class _PintorCircuito extends CustomPainter {
  _PintorCircuito({required this.neon, required this.cian, required this.t});

  final Color neon;
  final Color cian;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final grosor = (t * 0.016).clamp(0.6, 3.0);
    // Rejilla holográfica.
    final rejilla = Paint()
      ..color = cian.withValues(alpha: 0.07)
      ..strokeWidth = grosor * 0.6;
    for (var i = 1; i < 6; i++) {
      final x = w * (0.08 + 0.84 * i / 6);
      canvas.drawLine(Offset(x, h * 0.1), Offset(x, h * 0.9), rejilla);
      canvas.drawLine(Offset(w * 0.1, x * h / w), Offset(w * 0.9, x * h / w), rejilla);
    }
    // Trazas que salen de los bordes hacia el centro, con nodo final.
    final traza = Paint()
      ..color = neon.withValues(alpha: 0.55)
      ..strokeWidth = grosor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final nodo = Paint()..color = cian.withValues(alpha: 0.9);
    final rutas = <List<Offset>>[
      [Offset(w * 0.08, h * 0.30), Offset(w * 0.20, h * 0.30), Offset(w * 0.27, h * 0.37)],
      [Offset(w * 0.08, h * 0.70), Offset(w * 0.18, h * 0.70), Offset(w * 0.24, h * 0.62)],
      [Offset(w * 0.92, h * 0.40), Offset(w * 0.80, h * 0.40), Offset(w * 0.74, h * 0.46)],
      [Offset(w * 0.92, h * 0.76), Offset(w * 0.82, h * 0.76), Offset(w * 0.76, h * 0.68)],
      [Offset(w * 0.40, h * 0.92), Offset(w * 0.40, h * 0.82), Offset(w * 0.45, h * 0.77)],
      [Offset(w * 0.62, h * 0.92), Offset(w * 0.62, h * 0.84)],
    ];
    for (final r in rutas) {
      final path = Path()..moveTo(r.first.dx, r.first.dy);
      for (final o in r.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, traza);
      canvas.drawCircle(r.last, grosor * 1.6, nodo);
    }
    if (t < 40) return; // En la barra inferior el visor sería ruido.
    final visor = Paint()
      ..color = cian.withValues(alpha: 0.85)
      ..strokeWidth = t * 0.02
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final m = w * 0.13;
    final l = w * 0.09;
    for (final (x, y, dx, dy) in [
      (m, m, 1.0, 1.0),
      (m, h - m, 1.0, -1.0),
      (w - m, h - m, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + l * dx, y), visor);
      canvas.drawLine(Offset(x, y), Offset(x, y + l * dy), visor);
    }
  }

  @override
  bool shouldRepaint(_PintorCircuito old) => old.neon != neon || old.t != t;
}

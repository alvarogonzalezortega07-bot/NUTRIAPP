import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../estilo.dart';

/// Holograma central de inteligencia artificial: plataforma metálica
/// luminosa, anillos de luz y chip «IA» flotando, dibujados con Flutter.
/// Al pulsarlo se abre el análisis de cualquier alimento con la IA.
class HologramaIa extends StatelessWidget {
  const HologramaIa({super.key, required this.alPulsar});

  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final w = r.maxWidth, h = r.maxHeight;
      final chip = math.min(h * 0.46, w * 0.30);
      return Semantics(
        button: true,
        label: 'Buscar y analizar cualquier alimento con la IA',
        onTap: alPulsar,
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                  painter: _PintorPlataforma(estiloActual.resplandor ? 0.6 + 0.4 * estiloActual.intensidad : 0.3)),
            ),
          ),
          Positioned(
            left: (w - chip) / 2,
            top: h * 0.04,
            width: chip,
            height: chip,
            child: _ChipIa(lado: chip),
          ),
          Positioned(
            left: w * 0.22,
            right: w * 0.22,
            top: 0,
            bottom: 0,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const Key('boton_buscar_alimentos'),
                onTap: alPulsar,
                borderRadius: BorderRadius.circular(h * 0.3),
                splashColor: neonCian.withValues(alpha: 0.3),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

class _ChipIa extends StatelessWidget {
  const _ChipIa({required this.lado});
  final double lado;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PintorPatillas(),
      child: Padding(
        padding: EdgeInsets.all(lado * 0.13),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(lado * 0.14),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF14427E), Color(0xFF061A3D)],
            ),
            border: Border.all(color: const Color(0xFF8CF2FF), width: math.max(1.2, lado * 0.035)),
            boxShadow: [
              BoxShadow(color: neonCian.withValues(alpha: 0.85), blurRadius: lado * 0.25),
            ],
          ),
          child: Center(
            child: MediaQuery.withNoTextScaling(
              child: FittedBox(
                child: Padding(
                  padding: EdgeInsets.all(lado * 0.05),
                  child: Text('IA',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.w900,
                        fontSize: lado * 0.42,
                        color: Colors.white,
                        shadows: [Shadow(color: neonCian, blurRadius: lado * 0.15)],
                      )),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Patillas del chip (circuito).
class _PintorPatillas extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0xFF7FE8FF)
      ..strokeWidth = math.max(1.0, s.width * 0.025)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final t = 0.28 + i * 0.148;
      final x = s.width * t, y = s.height * t;
      canvas.drawLine(Offset(x, 0), Offset(x, s.height * 0.13), p);
      canvas.drawLine(Offset(x, s.height), Offset(x, s.height * 0.87), p);
      canvas.drawLine(Offset(0, y), Offset(s.width * 0.13, y), p);
      canvas.drawLine(Offset(s.width, y), Offset(s.width * 0.87, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

/// Plataforma metálica con superficie luminosa, anillos y haz de luz.
class _PintorPlataforma extends CustomPainter {
  _PintorPlataforma(this.k);
  final double k;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final cx = w / 2;
    final rx = w * 0.46;
    final ry = h * 0.16;
    final cySup = h * 0.70; // superficie superior
    final grosor = h * 0.13;

    // Haz de luz ascendente.
    final haz = Rect.fromLTRB(cx - rx * 0.55, 0, cx + rx * 0.55, cySup);
    canvas.drawRect(
        haz,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [neonCian.withValues(alpha: 0.38 * k), neonCian.withValues(alpha: 0)],
          ).createShader(haz));

    // Halo en el suelo.
    final halo = Rect.fromCenter(center: Offset(cx, cySup + grosor), width: rx * 2.6, height: ry * 3.2);
    canvas.drawOval(
        halo,
        Paint()
          ..shader = RadialGradient(colors: [
            neonCian.withValues(alpha: 0.45 * k),
            neonCian.withValues(alpha: 0),
          ]).createShader(halo));

    // Canto metálico (cilindro).
    final canto = Path()
      ..addArc(Rect.fromCenter(center: Offset(cx, cySup + grosor), width: rx * 2, height: ry * 2), 0, math.pi)
      ..lineTo(cx - rx, cySup)
      ..arcTo(Rect.fromCenter(center: Offset(cx, cySup), width: rx * 2, height: ry * 2), math.pi, -math.pi, false)
      ..close();
    canvas.drawPath(
        canto,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFF5B6B80),
            Color(0xFFE8F4FF),
            Color(0xFF8193AA),
            Color(0xFFF4FAFF),
            Color(0xFF4A586C),
          ], stops: [0, 0.3, 0.5, 0.72, 1])
              .createShader(Rect.fromLTWH(cx - rx, cySup, rx * 2, grosor + ry)));
    // Franja luminosa del canto.
    canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, cySup + grosor * 0.55), width: rx * 2, height: ry * 2),
        0.08,
        math.pi - 0.16,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, grosor * 0.22)
          ..color = const Color(0xFF7FF4FF)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, grosor * 0.12));

    // Superficie superior luminosa con anillos concéntricos y rejilla.
    final sup = Rect.fromCenter(center: Offset(cx, cySup), width: rx * 2, height: ry * 2);
    canvas.drawOval(
        sup,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFF9FF6FF), Color(0xFF1C8FE0), Color(0xFF0A3C80)], stops: [0, 0.55, 1])
              .createShader(sup));
    final anillo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, h * 0.012)
      ..color = Colors.white.withValues(alpha: 0.75);
    for (final f in [0.92, 0.66, 0.40]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cySup), width: rx * 2 * f, height: ry * 2 * f), anillo);
    }
    canvas.drawOval(
        sup,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.4, h * 0.02)
          ..color = const Color(0xFFDDF8FF));

    // Anillos holográficos flotantes alrededor del chip.
    final flot = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, h * 0.016)
      ..color = neonCian.withValues(alpha: 0.85 * k)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(0.6, h * 0.008));
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.30), width: rx * 1.25, height: ry * 0.9), flot);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.46), width: rx * 1.6, height: ry * 1.1), flot);
  }

  @override
  bool shouldRepaint(covariant _PintorPlataforma o) => o.k != k;
}

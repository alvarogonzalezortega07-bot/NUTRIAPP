import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../estilo.dart';

/// Núcleo de inteligencia artificial de la portada, 100 % vectorial: base
/// holográfica elíptica con anillos de luz, haz ascendente y chip «IA» en el
/// centro. Es el nodo al que se conectan todas las carpetas. Al pulsarlo se
/// abre el análisis de cualquier alimento con la IA.
class HologramaIa extends StatelessWidget {
  const HologramaIa({super.key, required this.alPulsar});

  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final h = r.maxHeight;
      return Semantics(
        button: true,
        label: 'Buscar y analizar cualquier alimento con la IA',
        onTap: alPulsar,
        excludeSemantics: true,
        child: Stack(children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: PintorNucleoIa(estiloActual.resplandor ? estiloActual.intensidad : 0.3)),
            ),
          ),
          Positioned.fill(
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

/// Dibujo del núcleo IA (también lo usan las pruebas de distribución).
class PintorNucleoIa extends CustomPainter {
  const PintorNucleoIa(this.intensidad);

  final double intensidad;

  static const _cian = Color(0xFF3FF0FF);
  static const _verde = Color(0xFFFF5FDC); // magenta holográfico

  /// Centro del chip «IA» dentro de una caja de tamaño [s] (punto al que
  /// llegan las conexiones de las carpetas).
  static Offset centroChip(Size s) => Offset(s.width / 2, s.height * 0.42);

  /// Radio del chip «IA» dentro de una caja de tamaño [s].
  static double radioChip(Size s) => math.min(s.width * 0.20, s.height * 0.30);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final k = 0.5 + 0.5 * intensidad.clamp(0.0, 1.0);
    final c = centroChip(s);
    final rc = radioChip(s);

    // Base elíptica: varios anillos concéntricos en perspectiva.
    final base = Offset(w / 2, h * 0.86);
    final ancho = w * 0.92, alto = math.min(h * 0.22, ancho * 0.22);
    canvas.drawOval(
        Rect.fromCenter(center: base, width: ancho, height: alto),
        Paint()
          ..shader = RadialGradient(colors: [
            _cian.withValues(alpha: 0.55 * k),
            const Color(0xFF0A5D9E).withValues(alpha: 0.35 * k),
            Colors.transparent,
          ], stops: const [0, 0.55, 1])
              .createShader(Rect.fromCenter(center: base, width: ancho, height: alto)));
    for (var i = 0; i < 4; i++) {
      final f = 1 - i * 0.2;
      canvas.drawOval(
          Rect.fromCenter(center: base, width: ancho * f, height: alto * f),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 0 ? 2.2 : 1.2
            ..color = Color.lerp(_cian, Colors.white, i * 0.15)!.withValues(alpha: (0.85 - i * 0.15) * k));
    }
    // Marcas de escala en el anillo exterior.
    final marca = Paint()
      ..strokeWidth = 1.4
      ..color = _cian.withValues(alpha: 0.7 * k);
    for (var i = 0; i < 36; i++) {
      final a = i * math.pi / 18;
      final p1 = base + Offset(math.cos(a) * ancho * 0.5, math.sin(a) * alto * 0.5);
      final p2 = base + Offset(math.cos(a) * ancho * 0.46, math.sin(a) * alto * 0.46);
      canvas.drawLine(p1, p2, marca);
    }

    // Haz de luz de la base al chip.
    final haz = Path()
      ..moveTo(base.dx - ancho * 0.30, base.dy)
      ..lineTo(c.dx - rc * 0.9, c.dy)
      ..lineTo(c.dx + rc * 0.9, c.dy)
      ..lineTo(base.dx + ancho * 0.30, base.dy)
      ..close();
    canvas.drawPath(
        haz,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [_cian.withValues(alpha: 0.38 * k), _cian.withValues(alpha: 0.05 * k)],
          ).createShader(Rect.fromPoints(Offset(0, c.dy), Offset(w, base.dy))));

    // Anillos orbitales alrededor del chip.
    for (var i = 0; i < 3; i++) {
      final rr = rc * (1.35 + i * 0.32);
      canvas.drawArc(
          Rect.fromCircle(center: c, radius: rr),
          -math.pi / 2 + i * 1.1,
          math.pi * (1.25 - i * 0.2),
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.4 - i * 0.5
            ..color = (i.isEven ? _cian : _verde).withValues(alpha: (0.9 - i * 0.2) * k));
    }

    // Halo y chip hexagonal.
    canvas.drawCircle(
        c,
        rc * 1.8,
        Paint()
          ..shader = RadialGradient(colors: [_cian.withValues(alpha: 0.55 * k), Colors.transparent])
              .createShader(Rect.fromCircle(center: c, radius: rc * 1.8)));
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 6 + i * math.pi / 3;
      final p = c + Offset(math.cos(a) * rc, math.sin(a) * rc);
      i == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
    }
    hex.close();
    canvas.drawPath(
        hex,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A8FE0), Color(0xFF07306E)],
          ).createShader(Rect.fromCircle(center: c, radius: rc)));
    canvas.drawPath(
        hex,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, rc * 0.07)
          ..color = Color.lerp(_cian, Colors.white, 0.3)!);

    // Texto «IA».
    final tp = TextPainter(
      text: TextSpan(
        text: 'IA',
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w900,
          fontSize: rc * 0.95,
          height: 1,
          color: Colors.white,
          shadows: [Shadow(color: _cian, blurRadius: rc * 0.35)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(covariant PintorNucleoIa o) => o.intensidad != intensidad;
}

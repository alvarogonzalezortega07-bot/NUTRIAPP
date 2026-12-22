import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Fondo «invernadero bio-tecnológico» de NUTRIAPP (solarpunk /
/// eco-cyberpunk), común a la portada y a todos los apartados (allí con un
/// velo encima): un único ecosistema.
///
/// Escena dibujada con Flutter a la resolución de cada pantalla (siempre
/// nítida), determinista y sin animación:
/// - cielo nocturno azul petróleo que se aclara a turquesa y esmeralda;
/// - cúpulas geodésicas de cristal de un laboratorio botánico futurista,
///   con su entramado de luz y reflejos;
/// - pistas de circuito turquesa con pastillas brillantes;
/// - plantas bioluminiscentes (helechos, hojas y lianas con nervios de luz)
///   que crecen desde los laterales y el suelo;
/// - niebla esmeralda al pie, esporas de luz y bokeh.
class FondoIA extends StatelessWidget {
  const FondoIA({super.key, this.intensidad = 1});

  /// 0–1: brillo de los efectos (Ajustes → intensidad de efectos luminosos).
  final double intensidad;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: PintorFondoIA(intensidad),
          child: const SizedBox.expand(),
        ),
      );
}

class PintorFondoIA extends CustomPainter {
  const PintorFondoIA(this.intensidad);

  final double intensidad;

  static const _turquesa = Color(0xFF2CF2E0);
  static const _cian = Color(0xFF3AD8FF);
  static const _esmeralda = Color(0xFF2BFF8E);
  static const _lima = Color(0xFFB6FF5C);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    final k = 0.45 + 0.55 * intensidad.clamp(0.0, 1.0);
    final ref = math.min(w, h);
    final rnd = math.Random(2027);

    // 1. Cielo: azul petróleo arriba, turquesa en el centro, esmeralda abajo.
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF021226),
            Color(0xFF04304A),
            Color(0xFF07424F),
            Color(0xFF063A35),
            Color(0xFF02201C),
          ],
          stops: [0, 0.32, 0.55, 0.8, 1],
        ).createShader(r),
    );

    // 2. Luz ambiental: halos turquesa (centro alto) y esmeralda (pie).
    void halo(Offset c, double rx, double ry, Color col, double a) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1, ry / rx);
      canvas.drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..shader = RadialGradient(
            colors: [
              col.withValues(alpha: a * k),
              col.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx)),
      );
      canvas.restore();
    }

    halo(Offset(w * 0.5, h * 0.16), w * 0.75, h * 0.20, _cian, 0.30);
    halo(Offset(w * 0.5, h * 0.62), w * 0.80, h * 0.30, _turquesa, 0.16);
    halo(Offset(w * 0.5, h * 0.98), w * 0.95, h * 0.22, _esmeralda, 0.30);

    // 3. Estrellas tenues en lo alto (el cielo visto a través del cristal).
    final estrella = Paint();
    for (var i = 0; i < 110; i++) {
      estrella.color = Colors.white.withValues(
        alpha: (0.08 + rnd.nextDouble() * 0.4) * k,
      );
      canvas.drawCircle(
        Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.45),
        0.4 + rnd.nextDouble() * 0.8,
        estrella,
      );
    }

    // 4. Cúpulas geodésicas de cristal (una grande al fondo y dos laterales).
    void cupula(Offset base, double radio, double alpha) {
      final rect = Rect.fromCircle(center: base, radius: radio);
      final arco = Path()
        ..moveTo(base.dx - radio, base.dy)
        ..arcTo(rect, math.pi, math.pi, false)
        ..close();
      canvas.drawPath(
        arco,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _cian.withValues(alpha: 0.10 * alpha * k),
              _turquesa.withValues(alpha: 0.05 * alpha * k),
              _esmeralda.withValues(alpha: 0.10 * alpha * k),
            ],
          ).createShader(rect),
      );
      // Entramado: meridianos y paralelos de la cúpula.
      final linea = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = _turquesa.withValues(alpha: 0.30 * alpha * k);
      for (var i = 1; i < 8; i++) {
        final f = math.cos(i * math.pi / 8);
        canvas.drawArc(
          Rect.fromCenter(
            center: base,
            width: radio * 2 * f.abs(),
            height: radio * 2,
          ),
          math.pi,
          math.pi,
          false,
          linea,
        );
      }
      for (var j = 1; j < 6; j++) {
        final y = base.dy - radio * math.sin(j * math.pi / 12);
        final x = radio * math.cos(j * math.pi / 12);
        canvas.drawLine(Offset(base.dx - x, y), Offset(base.dx + x, y), linea);
      }
      // Contorno brillante de la cúpula.
      canvas.drawArc(
        rect,
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..color = _cian.withValues(alpha: 0.65 * alpha * k),
      );
      // Reflejo curvo en el cristal.
      canvas.drawArc(
        rect.deflate(radio * 0.12),
        math.pi * 1.12,
        math.pi * 0.28,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = radio * 0.03
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.18 * alpha * k),
      );
    }

    final suelo = h * 0.90;
    cupula(Offset(w * 0.5, suelo), math.max(w, h * 0.55) * 0.62, 1.0);
    cupula(Offset(w * 0.06, suelo), ref * 0.42, 0.8);
    cupula(Offset(w * 0.94, suelo), ref * 0.40, 0.8);

    // 5. Pistas de circuito turquesa desde los laterales.
    final pista = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final pastilla = Paint();
    for (var i = 0; i < 18; i++) {
      final izquierda = i.isEven;
      final y0 = h * (0.08 + 0.05 * i) + rnd.nextDouble() * 10;
      final largo = w * (0.06 + rnd.nextDouble() * 0.12);
      final codo = largo * (0.4 + rnd.nextDouble() * 0.3);
      final sube = (rnd.nextDouble() - 0.5) * ref * 0.08;
      final x0 = izquierda ? 0.0 : w;
      final sg = izquierda ? 1.0 : -1.0;
      final fin = Offset(x0 + sg * largo, y0 + sube);
      pista.color = _turquesa.withValues(alpha: 0.32 * k);
      canvas.drawPath(
        Path()
          ..moveTo(x0, y0)
          ..lineTo(x0 + sg * codo, y0)
          ..lineTo(x0 + sg * (codo + sube.abs()), y0 + sube)
          ..lineTo(fin.dx, fin.dy),
        pista,
      );
      pastilla.color = _turquesa.withValues(alpha: 0.9 * k);
      canvas.drawCircle(fin, 2.4, pastilla);
      canvas.drawCircle(
        fin,
        6,
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..color = _turquesa.withValues(alpha: 0.5 * k),
      );
    }

    // 6. Plantas bioluminiscentes.
    void hoja(
      Offset base,
      double largo,
      double angulo,
      double ancho,
      Color col,
    ) {
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.rotate(angulo);
      final p = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(ancho, -largo * 0.45, 0, -largo)
        ..quadraticBezierTo(-ancho, -largo * 0.45, 0, 0)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, ancho * 0.6)
          ..color = col.withValues(alpha: 0.35 * k),
      );
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              const Color(0xFF0B5A3C).withValues(alpha: 0.95),
              Color.lerp(col, Colors.white, 0.1)!.withValues(alpha: 0.85),
            ],
          ).createShader(Rect.fromLTWH(-ancho, -largo, ancho * 2, largo)),
      );
      // Nervio central y nervios laterales de luz.
      final nervio = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, ancho * 0.06)
        ..color = Colors.white.withValues(alpha: 0.75 * k);
      canvas.drawLine(Offset.zero, Offset(0, -largo * 0.95), nervio);
      for (var j = 1; j < 5; j++) {
        final y = -largo * j / 5.5;
        final a = ancho * 0.55 * (1 - (j / 5.5 - 0.45).abs());
        canvas.drawLine(Offset(0, y), Offset(a, y - largo * 0.06), nervio);
        canvas.drawLine(Offset(0, y), Offset(-a, y - largo * 0.06), nervio);
      }
      canvas.restore();
    }

    void planta(Offset base, double escala, bool izquierda) {
      final sg = izquierda ? 1.0 : -1.0;
      // Helecho: abanico de hojas.
      for (var i = 0; i < 7; i++) {
        final ang = sg * (-0.95 + i * 0.30) + (rnd.nextDouble() - 0.5) * 0.12;
        final largo = escala * (0.55 + rnd.nextDouble() * 0.45);
        final col = [_esmeralda, _turquesa, _lima][i % 3];
        hoja(base, largo, ang, largo * 0.20, col);
      }
      // Liana con frutos de luz.
      final liana = Path()..moveTo(base.dx, base.dy);
      var p = base;
      for (var i = 0; i < 5; i++) {
        final q = p + Offset(sg * escala * 0.12, -escala * 0.28);
        liana.quadraticBezierTo(
          p.dx - sg * escala * 0.15,
          (p.dy + q.dy) / 2,
          q.dx,
          q.dy,
        );
        p = q;
        canvas.drawCircle(
          q,
          escala * 0.025,
          Paint()
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, escala * 0.02)
            ..color = _lima.withValues(alpha: 0.9 * k),
        );
      }
      canvas.drawPath(
        liana,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, escala * 0.012)
          ..color = _esmeralda.withValues(alpha: 0.55 * k),
      );
    }

    final escalaPlanta = ref * 0.30;
    planta(Offset(-ref * 0.02, h * 0.995), escalaPlanta, true);
    planta(Offset(w + ref * 0.02, h * 0.995), escalaPlanta * 0.95, false);
    planta(Offset(-ref * 0.03, h * 0.55), escalaPlanta * 0.6, true);
    planta(Offset(w + ref * 0.03, h * 0.50), escalaPlanta * 0.6, false);
    // Brotes pequeños a lo largo del suelo.
    for (var i = 0; i < 9; i++) {
      final x = w * (0.08 + i * 0.105);
      hoja(
        Offset(x, h),
        ref * (0.05 + rnd.nextDouble() * 0.05),
        (rnd.nextDouble() - 0.5) * 0.9,
        ref * 0.018,
        i.isEven ? _esmeralda : _turquesa,
      );
    }

    // 7. Niebla esmeralda al pie.
    final niebla = Rect.fromLTWH(0, h * 0.82, w, h * 0.18);
    canvas.drawRect(
      niebla,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _esmeralda.withValues(alpha: 0),
            _esmeralda.withValues(alpha: 0.16 * k),
          ],
        ).createShader(niebla),
    );

    // 8. Esporas de luz y bokeh.
    for (var i = 0; i < 60; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final rad = 0.8 + rnd.nextDouble() * 2.2;
      final col = [_esmeralda, _turquesa, _lima, _cian][i % 4];
      canvas.drawCircle(
        p,
        rad * 2.4,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, rad * 1.5)
          ..color = col.withValues(alpha: 0.45 * k),
      );
      canvas.drawCircle(
        p,
        rad * 0.6,
        Paint()..color = Colors.white.withValues(alpha: 0.85 * k),
      );
    }
    for (var i = 0; i < 18; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final rad = ref * (0.008 + rnd.nextDouble() * 0.025);
      canvas.drawCircle(
        p,
        rad,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, rad * 0.7)
          ..color = (i.isEven ? _turquesa : _esmeralda).withValues(
            alpha: (0.08 + rnd.nextDouble() * 0.14) * k,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant PintorFondoIA o) => o.intensidad != intensidad;
}

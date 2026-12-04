import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Fondo de NUTRIAPP con el estilo del diseño de referencia del usuario:
/// placa de circuitos azul tecnológico con luz cian.
///
/// - azul eléctrico intenso con un foco de luz en la parte alta (detrás de
///   la marca) y bordes más profundos;
/// - pistas de circuito en ángulo recto con sus pastillas brillantes, más
///   densas en los laterales;
/// - rejilla fina de cuadrícula tecnológica;
/// - destellos horizontales de luz cian y ámbar a la altura de las
///   plataformas «IA» y suelo luminoso al pie;
/// - chispas y bokeh.
///
/// Se dibuja con Flutter a la resolución de cada pantalla (siempre nítido),
/// determinista y sin animación. Es el mismo fondo en la portada y en todos
/// los apartados (allí con un velo encima): un único ecosistema.
class FondoIA extends StatelessWidget {
  const FondoIA({super.key, this.intensidad = 1});

  /// 0–1: brillo de los efectos (Ajustes → intensidad de efectos luminosos).
  final double intensidad;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: PintorFondoIA(intensidad), child: const SizedBox.expand()),
      );
}

class PintorFondoIA extends CustomPainter {
  const PintorFondoIA(this.intensidad);

  final double intensidad;

  static const _cian = Color(0xFF39E6FF);
  static const _azul = Color(0xFF2F8BFF);
  static const _ambar = Color(0xFFFFB547);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    final k = 0.45 + 0.55 * intensidad.clamp(0.0, 1.0);
    final ref = math.min(w, h);
    final rnd = math.Random(704);

    // 1. Azul eléctrico con el centro y la parte alta más luminosos.
    canvas.drawRect(
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, -0.35),
            radius: 1.15,
            colors: [Color(0xFF1C6FD6), Color(0xFF0E4BA8), Color(0xFF082F78), Color(0xFF041A48)],
            stops: [0, 0.35, 0.7, 1],
          ).createShader(r));
    // Foco de luz detrás de la marca.
    final foco = Offset(w / 2, h * 0.06);
    canvas.drawCircle(
        foco,
        ref * 0.7,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFF8FF3FF).withValues(alpha: 0.45 * k),
            _cian.withValues(alpha: 0.12 * k),
            Colors.transparent,
          ], stops: const [0, 0.4, 1])
              .createShader(Rect.fromCircle(center: foco, radius: ref * 0.7)));

    // 2. Cuadrícula fina.
    final cuad = Paint()
      ..strokeWidth = 0.6
      ..color = const Color(0xFF7FD8FF).withValues(alpha: 0.07 * k);
    final paso = math.max(16.0, ref * 0.045);
    for (var x = 0.0; x < w; x += paso) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), cuad);
    }
    for (var y = 0.0; y < h; y += paso) {
      canvas.drawLine(Offset(0, y), Offset(w, y), cuad);
    }

    // 3. Pistas de circuito en ángulo recto (más en los laterales).
    final pista = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final pad = Paint();
    for (var i = 0; i < 46; i++) {
      final izquierda = i.isEven;
      // Concentradas en el 30 % de cada lado.
      var x = izquierda ? rnd.nextDouble() * w * 0.3 : w - rnd.nextDouble() * w * 0.3;
      var y = rnd.nextDouble() * h;
      final p = Path()..moveTo(x, y);
      final tramos = 2 + rnd.nextInt(3);
      for (var t = 0; t < tramos; t++) {
        if (t.isEven) {
          y += (rnd.nextBool() ? 1 : -1) * paso * (1 + rnd.nextInt(4));
        } else {
          final dx = paso * (1 + rnd.nextInt(3));
          x += izquierda ? dx : -dx;
          // Codo a 45° antes del tramo horizontal.
          p.lineTo(x - (izquierda ? dx * 0.3 : -dx * 0.3), y);
        }
        p.lineTo(x, y);
      }
      final a = 0.18 + rnd.nextDouble() * 0.30;
      halo
        ..strokeWidth = 4
        ..color = _cian.withValues(alpha: a * 0.6 * k);
      canvas.drawPath(p, halo);
      pista
        ..strokeWidth = 1.2
        ..color = Color.lerp(_cian, Colors.white, 0.2)!.withValues(alpha: a * k);
      canvas.drawPath(p, pista);
      pad.color = Colors.white.withValues(alpha: (a + 0.3).clamp(0, 1) * k);
      canvas.drawCircle(Offset(x, y), 2.2, pad);
      canvas.drawCircle(
          Offset(x, y),
          5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = _cian.withValues(alpha: a * k));
    }

    // 4. Destellos horizontales de luz (como en las plataformas «IA»).
    void destello(double y, Color col, double largo, double a) {
      final rr = Rect.fromCenter(center: Offset(w / 2, y), width: w * largo, height: ref * 0.012);
      canvas.drawRect(
          rr.inflate(ref * 0.01),
          Paint()
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ref * 0.012)
            ..shader = LinearGradient(colors: [
              Colors.transparent,
              col.withValues(alpha: a * k),
              Colors.white.withValues(alpha: a * 0.8 * k),
              col.withValues(alpha: a * k),
              Colors.transparent,
            ], stops: const [0, 0.3, 0.5, 0.7, 1])
                .createShader(rr));
    }

    destello(h * 0.62, _cian, 1.0, 0.35);
    destello(h * 0.885, _ambar, 1.1, 0.45);
    destello(h * 0.905, _cian, 0.9, 0.40);

    // 5. Suelo luminoso al pie, con rejilla en perspectiva.
    final horizonte = h * 0.86;
    final suelo = Rect.fromLTRB(0, horizonte, w, h);
    canvas.drawRect(
        suelo,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_azul.withValues(alpha: 0.30 * k), const Color(0xFF031540).withValues(alpha: 0.7)],
          ).createShader(suelo));
    final rejilla = Paint()..strokeWidth = 1;
    for (var i = -16; i <= 16; i++) {
      rejilla.color = _cian.withValues(alpha: (0.22 - i.abs() * 0.01).clamp(0.04, 0.22) * k);
      canvas.drawLine(Offset(w / 2 + i * w * 0.03, horizonte), Offset(w / 2 + i * w * 0.15, h), rejilla);
    }
    for (var j = 1; j <= 8; j++) {
      final t = math.pow(j / 8, 1.8).toDouble();
      rejilla.color = _cian.withValues(alpha: (0.08 + 0.14 * t) * k);
      final y = horizonte + (h - horizonte) * t;
      canvas.drawLine(Offset(0, y), Offset(w, y), rejilla);
    }

    // 6. Viñeta azul profunda en los bordes.
    canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            radius: 0.95,
            colors: [Colors.transparent, const Color(0xFF020C2C).withValues(alpha: 0.55)],
            stops: const [0.6, 1],
          ).createShader(r));

    // 7. Bokeh y chispas.
    for (var i = 0; i < 24; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final rad = ref * (0.006 + rnd.nextDouble() * 0.022);
      canvas.drawCircle(
          p,
          rad,
          Paint()
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rad * 0.6)
            ..color = (i % 3 == 0 ? _ambar : _cian).withValues(alpha: (0.12 + rnd.nextDouble() * 0.22) * k));
    }
    final chispa = Paint()..strokeWidth = 1;
    for (var i = 0; i < 18; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final t = 3.0 + rnd.nextDouble() * 6;
      chispa.color = Colors.white.withValues(alpha: 0.75 * k);
      canvas.drawLine(p - Offset(t, 0), p + Offset(t, 0), chispa);
      canvas.drawLine(p - Offset(0, t), p + Offset(0, t), chispa);
      canvas.drawCircle(p, 1.4, Paint()..color = Colors.white.withValues(alpha: 0.95 * k));
    }
  }

  @override
  bool shouldRepaint(covariant PintorFondoIA o) => o.intensidad != intensidad;
}

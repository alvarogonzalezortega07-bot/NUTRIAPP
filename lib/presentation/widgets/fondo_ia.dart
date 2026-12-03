import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Fondo «red neuronal» de NUTRIAPP: azul noche profundo, núcleo de luz cian
/// en el centro, red de neuronas y sinapsis, pistas de circuito en los
/// laterales, rejilla hexagonal y suelo holográfico en perspectiva.
///
/// Es 100 % vectorial (se dibuja con Flutter a la resolución exacta de cada
/// pantalla), así que siempre se ve nítido: no hay imagen que escalar ni
/// desenfocar. Es determinista (misma semilla), sin animación.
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

  static const _cian = Color(0xFF29E6FF);
  static const _azul = Color(0xFF2F7BFF);
  static const _violeta = Color(0xFF8B5CFF);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    final k = 0.45 + 0.55 * intensidad.clamp(0.0, 1.0);
    final ref = math.min(w, h);

    // 1. Base: azul noche con el centro más claro.
    canvas.drawRect(
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, -0.05),
            radius: 1.05,
            colors: [Color(0xFF0B3C7A), Color(0xFF07275A), Color(0xFF041638), Color(0xFF020A1E)],
            stops: [0, 0.35, 0.7, 1],
          ).createShader(r));

    // 2. Halos de color (cian en el centro, azul y violeta en los bordes).
    void halo(Offset c, double radio, Color color, double a) {
      final rr = Rect.fromCircle(center: c, radius: radio);
      canvas.drawCircle(
          c,
          radio,
          Paint()
            ..shader = RadialGradient(colors: [color.withValues(alpha: a * k), color.withValues(alpha: 0)])
                .createShader(rr));
    }

    halo(Offset(w * 0.5, h * 0.5), ref * 0.75, _cian, 0.20);
    halo(Offset(w * 0.08, h * 0.22), ref * 0.55, _azul, 0.22);
    halo(Offset(w * 0.95, h * 0.30), ref * 0.50, _violeta, 0.16);
    halo(Offset(w * 0.15, h * 0.88), ref * 0.45, _violeta, 0.12);
    halo(Offset(w * 0.90, h * 0.85), ref * 0.50, _azul, 0.18);

    // 3. Rejilla hexagonal muy tenue.
    final hex = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFF6FD8FF).withValues(alpha: 0.06 * k);
    final lado = math.max(14.0, ref * 0.038);
    final dx = lado * math.sqrt(3), dy = lado * 1.5;
    for (var fila = 0; fila * dy < h + lado; fila++) {
      for (var col = -1; col * dx < w + dx; col++) {
        final cx = col * dx + (fila.isOdd ? dx / 2 : 0), cy = fila * dy;
        final p = Path();
        for (var i = 0; i < 6; i++) {
          final ang = math.pi / 6 + i * math.pi / 3;
          final pt = Offset(cx + lado * math.cos(ang), cy + lado * math.sin(ang));
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(p..close(), hex);
      }
    }

    // 4. Red neuronal: nodos (más densos hacia los bordes) unidos con sus
    //    vecinos cercanos por sinapsis de luz.
    final rnd = math.Random(2026);
    final nodos = <Offset>[];
    final n = (w * h / 5200).clamp(60, 260).round();
    while (nodos.length < n) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      // Menos nodos en el centro (donde van las carpetas) para no competir.
      final d = ((p.dx - w / 2) / (w / 2)).abs().clamp(0.0, 1.0);
      if (rnd.nextDouble() < 0.35 + 0.65 * d) nodos.add(p);
    }
    final maxDist = ref * 0.16;
    final linea = Paint()..strokeWidth = 0.8;
    for (var i = 0; i < nodos.length; i++) {
      var enlaces = 0;
      for (var j = i + 1; j < nodos.length && enlaces < 3; j++) {
        final dist = (nodos[i] - nodos[j]).distance;
        if (dist < maxDist) {
          final a = (1 - dist / maxDist) * 0.32 * k;
          linea.color = Color.lerp(_cian, _azul, rnd.nextDouble())!.withValues(alpha: a);
          canvas.drawLine(nodos[i], nodos[j], linea);
          enlaces++;
        }
      }
    }
    final brillo = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final punto = Paint();
    for (final p in nodos) {
      final t = rnd.nextDouble();
      final c = t < 0.7 ? _cian : (t < 0.9 ? _azul : _violeta);
      final rad = 1.0 + rnd.nextDouble() * 1.8;
      brillo.color = c.withValues(alpha: 0.55 * k);
      canvas.drawCircle(p, rad * 2.4, brillo);
      punto.color = Color.lerp(c, Colors.white, 0.55)!.withValues(alpha: 0.95 * k);
      canvas.drawCircle(p, rad, punto);
    }

    // 5. Pistas de circuito que entran desde los laterales.
    final pista = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final pad = Paint();
    for (var i = 0; i < 9; i++) {
      final izquierda = i.isEven;
      final y0 = h * (0.12 + 0.09 * i) + rnd.nextDouble() * 18;
      final largo = w * (0.10 + rnd.nextDouble() * 0.14);
      final codo = largo * (0.45 + rnd.nextDouble() * 0.3);
      final sube = (rnd.nextDouble() - 0.5) * ref * 0.10;
      final x0 = izquierda ? 0.0 : w;
      final sgn = izquierda ? 1 : -1;
      final p = Path()
        ..moveTo(x0, y0)
        ..lineTo(x0 + sgn * codo, y0)
        ..lineTo(x0 + sgn * (codo + sube.abs()), y0 + sube)
        ..lineTo(x0 + sgn * largo, y0 + sube);
      pista.color = _cian.withValues(alpha: 0.30 * k);
      canvas.drawPath(p, pista);
      final fin = Offset(x0 + sgn * largo, y0 + sube);
      pad.color = _cian.withValues(alpha: 0.85 * k);
      canvas.drawCircle(fin, 2.6, pad);
      canvas.drawCircle(
          fin,
          6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = _cian.withValues(alpha: 0.45 * k));
    }

    // 6. Suelo holográfico en perspectiva (último 22 % de la pantalla).
    final horizonte = h * 0.78;
    final suelo = Paint()
      ..strokeWidth = 1
      ..color = _cian.withValues(alpha: 0.10 * k);
    for (var i = -14; i <= 14; i++) {
      canvas.drawLine(Offset(w / 2 + i * w * 0.03, horizonte), Offset(w / 2 + i * w * 0.16, h), suelo);
    }
    for (var j = 1; j <= 9; j++) {
      final t = math.pow(j / 9, 1.8).toDouble();
      final y = horizonte + (h - horizonte) * t;
      canvas.drawLine(Offset(0, y), Offset(w, y), suelo);
    }
    canvas.drawRect(
        Rect.fromLTWH(0, horizonte - 1, w, 2),
        Paint()
          ..shader = LinearGradient(colors: [
            _cian.withValues(alpha: 0),
            _cian.withValues(alpha: 0.45 * k),
            _cian.withValues(alpha: 0),
          ]).createShader(Rect.fromLTWH(0, horizonte - 1, w, 2)));

    // 7. Polvo de luz.
    final polvo = Paint();
    for (var i = 0; i < 90; i++) {
      polvo.color = Colors.white.withValues(alpha: (0.08 + rnd.nextDouble() * 0.35) * k);
      canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 0.5 + rnd.nextDouble() * 1.1, polvo);
    }
  }

  @override
  bool shouldRepaint(covariant PintorFondoIA o) => o.intensidad != intensidad;
}

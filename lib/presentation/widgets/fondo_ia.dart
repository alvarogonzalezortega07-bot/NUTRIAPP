import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Fondo «núcleo holográfico» de NUTRIAPP.
///
/// Escena futurista dibujada con Flutter a la resolución exacta de cada
/// pantalla (siempre nítida, sin imágenes que escalar):
/// - cielo azul noche con auroras azul, magenta, violeta y cian;
/// - un gran globo holográfico de datos (meridianos, paralelos y una
///   constelación de nodos de IA unidos por sinapsis) con dos órbitas de luz
///   y sus satélites;
/// - haces de luz verticales y un suelo de rejilla en perspectiva con el
///   horizonte encendido;
/// - marcos HUD en las esquinas, destellos y bokeh a distintas profundidades.
///
/// Determinista (semilla fija) y sin animación, para que las pruebas y las
/// capturas sean estables.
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

  static const _cian = Color(0xFF2EF2FF);
  static const _azul = Color(0xFF3A7BFF);
  static const _magenta = Color(0xFFE040FB);
  static const _violeta = Color(0xFF7C4DFF);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    final k = 0.45 + 0.55 * intensidad.clamp(0.0, 1.0);
    final ref = math.min(w, h);
    final rnd = math.Random(4242);

    // 1. Cielo: degradado vertical azul noche.
    canvas.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020818), Color(0xFF061536), Color(0xFF0A1F4D), Color(0xFF041029)],
            stops: [0, 0.38, 0.72, 1],
          ).createShader(r));

    // 2. Auroras: grandes manchas elípticas de color difuminadas.
    void aurora(Offset c, double rx, double ry, Color col, double a) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1, ry / rx);
      canvas.drawCircle(
          Offset.zero,
          rx,
          Paint()
            ..shader = RadialGradient(colors: [col.withValues(alpha: a * k), col.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: Offset.zero, radius: rx)));
      canvas.restore();
    }

    aurora(Offset(w * 0.15, h * 0.18), w * 0.75, h * 0.20, _azul, 0.34);
    aurora(Offset(w * 0.92, h * 0.30), w * 0.60, h * 0.22, _magenta, 0.22);
    aurora(Offset(w * 0.10, h * 0.78), w * 0.55, h * 0.18, _violeta, 0.24);
    aurora(Offset(w * 0.85, h * 0.86), w * 0.55, h * 0.16, _cian, 0.16);

    // 3. Estrellas / polvo lejano.
    final polvo = Paint();
    for (var i = 0; i < 160; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.85);
      polvo.color = Colors.white.withValues(alpha: (0.10 + rnd.nextDouble() * 0.45) * k);
      canvas.drawCircle(p, 0.4 + rnd.nextDouble() * 0.9, polvo);
    }

    // 4. Globo holográfico de datos.
    final c = Offset(w * 0.5, h * 0.50);
    final rg = math.max(w, h) * 0.36;
    canvas.drawCircle(
        c,
        rg * 1.35,
        Paint()
          ..shader = RadialGradient(colors: [
            _cian.withValues(alpha: 0.20 * k),
            _azul.withValues(alpha: 0.10 * k),
            Colors.transparent,
          ], stops: const [0, 0.55, 1])
              .createShader(Rect.fromCircle(center: c, radius: rg * 1.35)));
    canvas.drawCircle(
        c,
        rg,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.45),
            colors: [
              const Color(0xFF6FE7FF).withValues(alpha: 0.18 * k),
              const Color(0xFF0D3C7A).withValues(alpha: 0.12 * k),
              const Color(0xFF020A1E).withValues(alpha: 0.0),
            ],
            stops: const [0, 0.6, 1],
          ).createShader(Rect.fromCircle(center: c, radius: rg)));
    final malla = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (var i = 0; i < 12; i++) {
      final f = math.cos(i * math.pi / 12).abs();
      malla.color = Color.lerp(_cian, _azul, f)!.withValues(alpha: (0.10 + 0.24 * (1 - f)) * k);
      canvas.drawOval(Rect.fromCenter(center: c, width: rg * 2 * f, height: rg * 2), malla);
    }
    for (var i = -5; i <= 5; i++) {
      final lat = i * math.pi / 12;
      final y = c.dy + rg * math.sin(lat);
      final rx = rg * math.cos(lat);
      malla.color = _cian.withValues(alpha: (0.12 + 0.12 * math.cos(lat)) * k);
      canvas.drawOval(Rect.fromCenter(center: Offset(c.dx, y), width: rx * 2, height: rx * 0.34), malla);
    }
    canvas.drawCircle(
        c,
        rg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..color = _cian.withValues(alpha: 0.6 * k));
    // Constelación de nodos de IA en la cara visible del globo.
    final nodos = <Offset>[];
    for (var i = 0; i < 80; i++) {
      final lon = rnd.nextDouble() * math.pi * 2;
      final lat = math.asin(rnd.nextDouble() * 2 - 1);
      if (math.cos(lon) < -0.1) continue;
      nodos.add(Offset(c.dx + rg * math.cos(lat) * math.sin(lon), c.dy - rg * math.sin(lat)));
    }
    final sinapsis = Paint()..strokeWidth = 0.9;
    for (var i = 0; i < nodos.length; i++) {
      var n = 0;
      for (var j = i + 1; j < nodos.length && n < 3; j++) {
        final d = (nodos[i] - nodos[j]).distance;
        if (d < rg * 0.32) {
          sinapsis.color = (j.isEven ? _cian : _magenta).withValues(alpha: (1 - d / (rg * 0.32)) * 0.5 * k);
          canvas.drawLine(nodos[i], nodos[j], sinapsis);
          n++;
        }
      }
    }
    final brillo = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final punto = Paint();
    for (var i = 0; i < nodos.length; i++) {
      final col = i % 5 == 0 ? _magenta : _cian;
      brillo.color = col.withValues(alpha: 0.8 * k);
      canvas.drawCircle(nodos[i], 4.4, brillo);
      punto.color = Colors.white.withValues(alpha: 0.95 * k);
      canvas.drawCircle(nodos[i], 1.5, punto);
    }
    // Órbitas de luz alrededor del globo, con un satélite cada una.
    void orbita(double inclinacion, double escala, Color col, double grosor, double posSat) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(inclinacion);
      final rr = Rect.fromCenter(center: Offset.zero, width: rg * 2 * escala, height: rg * 0.62 * escala);
      canvas.drawOval(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = grosor * 3
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, grosor * 2)
            ..color = col.withValues(alpha: 0.35 * k));
      canvas.drawOval(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = grosor
            ..shader = SweepGradient(colors: [
              col.withValues(alpha: 0.08 * k),
              col.withValues(alpha: 0.95 * k),
              Colors.white.withValues(alpha: 0.95 * k),
              col.withValues(alpha: 0.08 * k),
            ], stops: const [0, 0.55, 0.62, 1])
                .createShader(rr));
      final sat = Offset(rr.width / 2 * math.cos(posSat), rr.height / 2 * math.sin(posSat));
      canvas.drawCircle(
          sat,
          13,
          Paint()
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
            ..color = col.withValues(alpha: 0.85 * k));
      canvas.drawCircle(sat, 4.5, Paint()..color = Colors.white.withValues(alpha: 0.95 * k));
      canvas.restore();
    }

    orbita(-0.32, 1.22, _cian, 1.8, 0.6);
    orbita(0.42, 1.10, _magenta, 1.4, 3.6);

    // 5. Haces de luz verticales.
    for (var i = 0; i < 7; i++) {
      final x = w * (0.06 + i * 0.148) + (rnd.nextDouble() - 0.5) * w * 0.04;
      final ancho = ref * (0.015 + rnd.nextDouble() * 0.025);
      final rr = Rect.fromLTWH(x - ancho / 2, h * 0.08, ancho, h * 0.74);
      canvas.drawRect(
          rr,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [(i.isEven ? _cian : _violeta).withValues(alpha: 0.16 * k), Colors.transparent],
            ).createShader(rr));
    }

    // 6. Suelo de rejilla en perspectiva con horizonte encendido.
    final horizonte = h * 0.80;
    final suelo = Rect.fromLTRB(0, horizonte, w, h);
    canvas.drawRect(
        suelo,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_azul.withValues(alpha: 0.22 * k), const Color(0xFF020818).withValues(alpha: 0.6)],
          ).createShader(suelo));
    final rejilla = Paint()..strokeWidth = 1;
    for (var i = -18; i <= 18; i++) {
      rejilla.color = _cian.withValues(alpha: (0.22 - i.abs() * 0.008).clamp(0.04, 0.22) * k);
      canvas.drawLine(Offset(w / 2 + i * w * 0.025, horizonte), Offset(w / 2 + i * w * 0.14, h), rejilla);
    }
    for (var j = 1; j <= 10; j++) {
      final t = math.pow(j / 10, 1.9).toDouble();
      rejilla.color = _cian.withValues(alpha: (0.08 + 0.14 * t) * k);
      final y = horizonte + (h - horizonte) * t;
      canvas.drawLine(Offset(0, y), Offset(w, y), rejilla);
    }
    final linea = Rect.fromLTWH(0, horizonte - 1.5, w, 3);
    canvas.drawRect(
        linea.inflate(4),
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
          ..shader = LinearGradient(colors: [
            Colors.transparent,
            _cian.withValues(alpha: 0.7 * k),
            _magenta.withValues(alpha: 0.5 * k),
            _cian.withValues(alpha: 0.7 * k),
            Colors.transparent,
          ]).createShader(linea));
    canvas.drawRect(
        linea,
        Paint()
          ..shader = LinearGradient(colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: 0.85 * k),
            Colors.transparent,
          ]).createShader(linea));

    // 7. Marcos HUD en las esquinas.
    final hud = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = _cian.withValues(alpha: 0.45 * k);
    final l = ref * 0.07, m = ref * 0.025;
    for (final (x, y, sx, sy) in [
      (m, m, 1.0, 1.0),
      (w - m, m, -1.0, 1.0),
      (m, h - m, 1.0, -1.0),
      (w - m, h - m, -1.0, -1.0),
    ]) {
      canvas.drawPath(
          Path()
            ..moveTo(x, y + sy * l)
            ..lineTo(x, y)
            ..lineTo(x + sx * l, y),
          hud);
    }

    // 8. Bokeh (círculos desenfocados) y destellos en primer plano.
    for (var i = 0; i < 26; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final rad = ref * (0.006 + rnd.nextDouble() * 0.03);
      final col = [_cian, _magenta, _azul, _violeta][i % 4];
      canvas.drawCircle(
          p,
          rad,
          Paint()
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rad * 0.6)
            ..color = col.withValues(alpha: (0.10 + rnd.nextDouble() * 0.20) * k));
    }
    final dest = Paint()..strokeWidth = 1;
    for (var i = 0; i < 14; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final t = 3.0 + rnd.nextDouble() * 6;
      dest.color = Colors.white.withValues(alpha: 0.7 * k);
      canvas.drawLine(p - Offset(t, 0), p + Offset(t, 0), dest);
      canvas.drawLine(p - Offset(0, t), p + Offset(0, t), dest);
      canvas.drawCircle(p, 1.4, Paint()..color = Colors.white.withValues(alpha: 0.95 * k));
    }
  }

  @override
  bool shouldRepaint(covariant PintorFondoIA o) => o.intensidad != intensidad;
}

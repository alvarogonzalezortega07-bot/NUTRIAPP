import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Fondo «sala holográfica» de NUTRIAPP: noche profunda con auroras
/// iridiscentes (cian, violeta y magenta), un proyector holográfico en el
/// suelo que lanza un cono de luz, anillos flotantes, suelo de cristal con
/// rejilla en perspectiva y reflejos, columnas de datos, interfaz HUD en las
/// esquinas y bokeh de luz desenfocada.
///
/// 100 % vectorial: se dibuja a la resolución exacta de cada pantalla, así
/// que siempre se ve nítido. Determinista (misma semilla) y sin animación.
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

  static const _cian = Color(0xFF2DF4FF);
  static const _azul = Color(0xFF3A7BFF);
  static const _violeta = Color(0xFF8A4DFF);
  static const _magenta = Color(0xFFFF4FD8);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    final k = 0.45 + 0.55 * intensidad.clamp(0.0, 1.0);
    final ref = math.min(w, h);
    final rnd = math.Random(731);
    final horizonte = h * 0.70;

    // 1. Cielo: noche azul profundo con un leve tinte violeta abajo.
    canvas.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF01040F), Color(0xFF041332), Color(0xFF0A1A4A), Color(0xFF120A38), Color(0xFF050314)],
            stops: [0, 0.32, 0.62, 0.80, 1],
          ).createShader(r));

    // 2. Estrellas finas.
    final estrella = Paint();
    for (var i = 0; i < (w * h / 2600).clamp(80, 420); i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * horizonte);
      estrella.color = Colors.white.withValues(alpha: (0.15 + rnd.nextDouble() * 0.55) * k);
      canvas.drawCircle(p, 0.4 + rnd.nextDouble() * 0.8, estrella);
    }

    // 3. Auroras iridiscentes: cintas anchas muy desenfocadas.
    void aurora(double y0, double amp, double grosor, List<Color> colores, double a, double fase) {
      final p = Path()..moveTo(-w * 0.1, y0);
      for (var i = 0; i <= 24; i++) {
        final x = -w * 0.1 + w * 1.2 * i / 24;
        p.lineTo(x, y0 + math.sin(i / 24 * math.pi * 2.2 + fase) * amp + math.sin(i / 24 * math.pi * 5 + fase) * amp * 0.25);
      }
      canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = grosor
            ..strokeCap = StrokeCap.round
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, grosor * 0.45)
            ..shader = LinearGradient(colors: [for (final c in colores) c.withValues(alpha: a * k)])
                .createShader(Rect.fromLTWH(0, 0, w, h)));
    }

    aurora(h * 0.12, ref * 0.06, ref * 0.20, const [_cian, _azul, _violeta, _magenta], 0.42, 0.3);
    aurora(h * 0.22, ref * 0.08, ref * 0.12, const [_violeta, _cian, _magenta, _azul], 0.32, 2.1);
    aurora(h * 0.36, ref * 0.05, ref * 0.16, const [_azul, _magenta, _cian, _violeta], 0.16, 4.0);

    // 4. Resplandor del horizonte.
    final franja = Rect.fromLTWH(0, horizonte - ref * 0.35, w, ref * 0.5);
    canvas.drawRect(
        franja,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cian.withValues(alpha: 0), _cian.withValues(alpha: 0.22 * k), _violeta.withValues(alpha: 0)],
          ).createShader(franja));

    // 5. Columnas de datos holográficos (trazos que se desvanecen).
    final dato = Paint()..strokeCap = StrokeCap.round;
    final columnas = (w / 34).clamp(10, 60).round();
    for (var c = 0; c < columnas; c++) {
      final x = (c + rnd.nextDouble()) * w / columnas;
      final largo = horizonte * (0.25 + rnd.nextDouble() * 0.55);
      final y0 = horizonte - largo;
      final color = rnd.nextDouble() < 0.7 ? _cian : (rnd.nextBool() ? _violeta : _magenta);
      var y = y0;
      while (y < horizonte) {
        final seg = 3 + rnd.nextDouble() * 9;
        final t = (y - y0) / largo;
        dato
          ..strokeWidth = 1.1
          ..color = color.withValues(alpha: (0.04 + 0.22 * t) * k);
        canvas.drawLine(Offset(x, y), Offset(x, math.min(horizonte, y + seg)), dato);
        y += seg + 3 + rnd.nextDouble() * 10;
      }
    }

    // 6. Suelo de cristal: degradado oscuro, rejilla en perspectiva.
    final suelo = Rect.fromLTWH(0, horizonte, w, h - horizonte);
    canvas.drawRect(
        suelo,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0B1B4D), Color(0xFF07082A), Color(0xFF020210)],
          ).createShader(suelo));
    final fuga = Offset(w / 2, horizonte - (h - horizonte) * 0.9);
    final linea = Paint()..strokeWidth = 1;
    for (var i = -18; i <= 18; i++) {
      final xb = w / 2 + i * w * 0.11;
      final a = (1 - i.abs() / 19) * 0.30;
      linea.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_cian.withValues(alpha: 0), Color.lerp(_cian, _violeta, i.abs() / 18)!.withValues(alpha: a * k)],
      ).createShader(suelo);
      final t = (horizonte - fuga.dy) / (h - fuga.dy);
      canvas.drawLine(Offset(fuga.dx + (xb - fuga.dx) * t, horizonte), Offset(xb, h), linea);
    }
    linea.shader = null;
    for (var j = 1; j <= 12; j++) {
      final t = math.pow(j / 12, 2.1).toDouble();
      final y = horizonte + (h - horizonte) * t;
      linea.color = Color.lerp(_cian, _violeta, j / 12)!.withValues(alpha: (0.05 + 0.20 * t) * k);
      canvas.drawLine(Offset(0, y), Offset(w, y), linea);
    }
    // Línea del horizonte, nítida y brillante.
    canvas.drawLine(
        Offset(0, horizonte),
        Offset(w, horizonte),
        Paint()
          ..strokeWidth = 1.6
          ..shader = LinearGradient(colors: [
            _violeta.withValues(alpha: 0),
            _cian.withValues(alpha: 0.85 * k),
            _magenta.withValues(alpha: 0.6 * k),
            _violeta.withValues(alpha: 0),
          ], stops: const [0, 0.45, 0.7, 1])
              .createShader(Rect.fromLTWH(0, horizonte - 1, w, 2)));

    // 7. Proyector holográfico en el suelo: cono de luz y anillos.
    final base = Offset(w / 2, horizonte + (h - horizonte) * 0.80);
    final rx = math.min(w * 0.42, ref * 0.55);
    final cono = Path()
      ..moveTo(base.dx - rx * 0.55, base.dy)
      ..lineTo(w / 2 - w * 0.62, 0)
      ..lineTo(w / 2 + w * 0.62, 0)
      ..lineTo(base.dx + rx * 0.55, base.dy)
      ..close();
    canvas.drawPath(
        cono,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [_cian.withValues(alpha: 0.16 * k), _azul.withValues(alpha: 0.05 * k), _azul.withValues(alpha: 0)],
            stops: const [0, 0.45, 1],
          ).createShader(Rect.fromLTRB(0, 0, w, base.dy)));
    for (var i = 0; i < 5; i++) {
      final f = 1 - i * 0.17;
      final rr = Rect.fromCenter(center: base, width: rx * 2 * f, height: rx * 0.36 * f);
      canvas.drawOval(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 0 ? 2.4 : 1.2
            ..color = Color.lerp(_cian, _magenta, i / 5)!.withValues(alpha: (0.45 - i * 0.07) * k)
            ..maskFilter = i == 0 ? const MaskFilter.blur(BlurStyle.solid, 3) : null);
    }
    canvas.drawOval(
        Rect.fromCenter(center: base, width: rx * 0.9, height: rx * 0.16),
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.55 * k), _cian.withValues(alpha: 0)])
              .createShader(Rect.fromCenter(center: base, width: rx * 0.9, height: rx * 0.16)));

    // 8. Anillos holográficos flotando en el aire (en perspectiva).
    for (var i = 0; i < 3; i++) {
      final c = Offset(w / 2, h * (0.30 + i * 0.14));
      final ancho = rx * (1.7 - i * 0.25);
      final rr = Rect.fromCenter(center: c, width: ancho, height: ancho * 0.16);
      canvas.drawArc(
          rr,
          math.pi * (0.05 + i * 0.3),
          math.pi * 1.25,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = (i.isEven ? _cian : _magenta).withValues(alpha: 0.22 * k));
    }

    // 9. Interfaz HUD en las esquinas: arcos con marcas y escuadras.
    void hud(Offset c, double radio, double inicio) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _cian.withValues(alpha: 0.35 * k);
      canvas.drawArc(Rect.fromCircle(center: c, radius: radio), inicio, math.pi / 2, false, p);
      canvas.drawArc(Rect.fromCircle(center: c, radius: radio * 0.82), inicio + 0.2, math.pi / 3, false,
          p..color = _magenta.withValues(alpha: 0.28 * k));
      final marca = Paint()
        ..strokeWidth = 1
        ..color = _cian.withValues(alpha: 0.40 * k);
      for (var i = 0; i <= 18; i++) {
        final a = inicio + i * (math.pi / 2) / 18;
        final l = i % 3 == 0 ? 0.90 : 0.95;
        canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * radio * l,
            c + Offset(math.cos(a), math.sin(a)) * radio, marca);
      }
    }

    final rh = ref * 0.28;
    hud(const Offset(0, 0), rh, 0);
    hud(Offset(w, 0), rh, math.pi / 2);
    hud(Offset(0, h), rh * 0.8, -math.pi / 2);
    hud(Offset(w, h), rh * 0.8, math.pi);

    // 10. Bokeh: luces desenfocadas de varios tamaños.
    for (var i = 0; i < 26; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final rad = ref * (0.012 + rnd.nextDouble() * 0.04);
      final t = rnd.nextDouble();
      final c = t < 0.5 ? _cian : (t < 0.8 ? _violeta : _magenta);
      canvas.drawCircle(
          p,
          rad,
          Paint()
            ..color = c.withValues(alpha: (0.05 + rnd.nextDouble() * 0.10) * k)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rad * 0.5));
      canvas.drawCircle(
          p,
          rad,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = c.withValues(alpha: 0.10 * k));
    }

    // 11. Viñeta para centrar la mirada.
    canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.1),
            radius: 1.05,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
            stops: const [0.6, 1],
          ).createShader(r));
  }

  @override
  bool shouldRepaint(covariant PintorFondoIA o) => o.intensidad != intensidad;
}

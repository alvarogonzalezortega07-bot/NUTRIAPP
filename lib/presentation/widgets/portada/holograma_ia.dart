import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../estilo.dart';

/// Plataforma IA recortada del diseño del usuario.
const recursoPlataformaIa = 'assets/portada/plataforma_ia.webp';

/// Núcleo de inteligencia artificial de la portada, 100 % vectorial: base
/// holográfica elíptica con anillos de luz, haz ascendente y chip «IA» en el
/// centro. Es el nodo al que se conectan todas las carpetas. Al pulsarlo se
/// abre el análisis de cualquier alimento con la IA.
class HologramaIa extends StatelessWidget {
  const HologramaIa({super.key, required this.alPulsar});

  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, r) {
        final h = r.maxHeight;
        return Semantics(
          button: true,
          label: 'Buscar y analizar cualquier alimento con la IA',
          onTap: alPulsar,
          excludeSemantics: true,
          child: Stack(
            children: [
              // Plataforma IA EXACTA del diseño del usuario (imagen de las
              // carpetas vacías); la versión vectorial queda de respaldo.
              Positioned.fill(
                child: Image.asset(
                  recursoPlataformaIa,
                  cacheWidth: 640,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, pila) => RepaintBoundary(
                    child: CustomPaint(
                      painter: PintorNucleoIa(
                        estiloActual.resplandor ? estiloActual.intensidad : 0.3,
                      ),
                    ),
                  ),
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
              // UX-07: rótulo visible (antes solo lo sabía TalkBack). Es
              // una píldora accesible sobre la plataforma, sin mover ni
              // rediseñar la portada cerrada.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      key: const Key('rotulo_buscar_alimentos'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC06213F),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: neonCian.withValues(alpha: 0.8),
                        ),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'BUSCAR ALIMENTOS',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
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
        ..shader = RadialGradient(
          colors: [
            _cian.withValues(alpha: 0.55 * k),
            const Color(0xFF0A5D9E).withValues(alpha: 0.35 * k),
            Colors.transparent,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(
          Rect.fromCenter(center: base, width: ancho, height: alto),
        ),
    );
    for (var i = 0; i < 4; i++) {
      final f = 1 - i * 0.2;
      canvas.drawOval(
        Rect.fromCenter(center: base, width: ancho * f, height: alto * f),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 0 ? 2.2 : 1.2
          ..color = Color.lerp(
            _cian,
            Colors.white,
            i * 0.15,
          )!
              .withValues(alpha: (0.85 - i * 0.15) * k),
      );
    }
    // Pedestal metálico (como la plataforma IA inferior del diseño de
    // referencia): disco con canto de metal y filo de luz ámbar y cian.
    // El chip «IA» se apoya en el centro del disco.
    final disco = Rect.fromCenter(
      center: Offset(c.dx, c.dy + rc * 1.05),
      width: math.min(w * 0.9, rc * 4.2),
      height: rc * 1.15,
    );
    final grueso = rc * 0.32;
    final canto = Path()
      ..addArc(disco, 0, math.pi)
      ..lineTo(disco.left, disco.center.dy + grueso)
      ..arcTo(disco.shift(Offset(0, grueso)), math.pi, -math.pi, false)
      ..close();
    canvas.drawPath(
      canto,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFF1B2A44),
            Color(0xFF8FA7C4),
            Color(0xFFDDE8F5),
            Color(0xFF6E86A6),
            Color(0xFF16233A),
          ],
          stops: [0, 0.3, 0.5, 0.7, 1],
        ).createShader(disco.inflate(grueso)),
    );
    // Filo de luz en la base del canto: ámbar a los lados, cian en el centro.
    canvas.drawArc(
      disco.shift(Offset(0, grueso)),
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFFFB13B).withValues(alpha: 0.95 * k),
            _cian.withValues(alpha: 0.95 * k),
            const Color(0xFFFFB13B).withValues(alpha: 0.95 * k),
          ],
        ).createShader(disco),
    );
    // Cara superior del disco, de cristal oscuro con anillo de luz.
    canvas.drawOval(
      disco,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF2A6FB8).withValues(alpha: 0.95),
            const Color(0xFF0A1C38).withValues(alpha: 0.98),
          ],
        ).createShader(disco),
    );
    canvas.drawOval(
      disco.deflate(disco.height * 0.12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _cian.withValues(alpha: 0.9 * k),
    );
    canvas.drawOval(
      disco,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.7 * k),
    );
    // Vegetación y energía alrededor del pedestal: hojas bioluminiscentes
    // que brotan a ambos lados y chispas de energía esmeralda.
    void hojaIa(Offset base, double largo, double angulo) {
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.rotate(angulo);
      final ancho = largo * 0.28;
      final hojaP = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(ancho, -largo * 0.45, 0, -largo)
        ..quadraticBezierTo(-ancho, -largo * 0.45, 0, 0)
        ..close();
      canvas.drawPath(
        hojaP,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, ancho * 0.5)
          ..color = const Color(0xFF2BFF8E).withValues(alpha: 0.5 * k),
      );
      canvas.drawPath(
        hojaP,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xFF0B6B45), Color(0xFF7DFF9E)],
          ).createShader(Rect.fromLTWH(-ancho, -largo, ancho * 2, largo)),
      );
      canvas.drawLine(
        Offset.zero,
        Offset(0, -largo * 0.92),
        Paint()
          ..strokeWidth = math.max(0.8, largo * 0.03)
          ..color = Colors.white.withValues(alpha: 0.8 * k),
      );
      canvas.restore();
    }

    final hojaL = math.min(rc * 1.25, h * 0.45);
    for (final (dx, ang, f) in [
      (-0.50, -0.95, 1.0),
      (-0.42, -0.45, 0.8),
      (-0.56, -1.35, 0.65),
      (0.50, 0.95, 1.0),
      (0.42, 0.45, 0.8),
      (0.56, 1.35, 0.65),
    ]) {
      hojaIa(
        Offset(
          disco.center.dx + disco.width * dx,
          disco.center.dy + grueso * 0.6,
        ),
        hojaL * f,
        ang,
      );
    }
    final chispa = Paint();
    final rndIa = math.Random(7);
    for (var i = 0; i < 14; i++) {
      final a = rndIa.nextDouble() * math.pi;
      final rr = disco.width * (0.45 + rndIa.nextDouble() * 0.25);
      final p = Offset(
        disco.center.dx + math.cos(a) * rr,
        disco.center.dy - math.sin(a) * rr * 0.55,
      );
      chispa.color = const Color(0xFF9DFFB8)
          .withValues(alpha: (0.5 + rndIa.nextDouble() * 0.5) * k);
      canvas.drawCircle(p, 1 + rndIa.nextDouble() * 1.6, chispa);
    }
    // Marcas de escala en el anillo exterior.
    final marca = Paint()
      ..strokeWidth = 1.4
      ..color = _cian.withValues(alpha: 0.7 * k);
    for (var i = 0; i < 36; i++) {
      final a = i * math.pi / 18;
      final p1 =
          base + Offset(math.cos(a) * ancho * 0.5, math.sin(a) * alto * 0.5);
      final p2 =
          base + Offset(math.cos(a) * ancho * 0.46, math.sin(a) * alto * 0.46);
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
          colors: [
            _cian.withValues(alpha: 0.38 * k),
            _cian.withValues(alpha: 0.05 * k),
          ],
        ).createShader(Rect.fromPoints(Offset(0, c.dy), Offset(w, base.dy))),
    );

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
          ..color = (i.isEven ? _cian : _verde).withValues(
            alpha: (0.9 - i * 0.2) * k,
          ),
      );
    }

    // Halo y chip hexagonal.
    canvas.drawCircle(
      c,
      rc * 1.8,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _cian.withValues(alpha: 0.55 * k),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: rc * 1.8)),
    );
    // Chip «IA» cuadrado con patillas, como en el diseño de referencia.
    final lado = rc * 1.55;
    final chip = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: lado, height: lado),
      Radius.circular(lado * 0.16),
    );
    final patilla = Paint()
      ..strokeWidth = math.max(1.4, rc * 0.07)
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(_cian, Colors.white, 0.35)!;
    for (var i = 0; i < 4; i++) {
      final t = -0.3 + i * 0.2;
      final d = lado * t;
      final l = lado * 0.5, e = lado * 0.66;
      canvas.drawLine(c + Offset(d, -l), c + Offset(d, -e), patilla);
      canvas.drawLine(c + Offset(d, l), c + Offset(d, e), patilla);
      canvas.drawLine(c + Offset(-l, d), c + Offset(-e, d), patilla);
      canvas.drawLine(c + Offset(l, d), c + Offset(e, d), patilla);
    }
    canvas.drawRRect(
      chip,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A8FE8), Color(0xFF0A2F72)],
        ).createShader(chip.outerRect),
    );
    canvas.drawRRect(
      chip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, rc * 0.08)
        ..color = Color.lerp(_cian, Colors.white, 0.3)!,
    );
    canvas.drawRRect(
      chip.deflate(lado * 0.09),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _cian.withValues(alpha: 0.6 * k),
    );

    // Texto «IA».
    final tp = TextPainter(
      text: TextSpan(
        text: 'IA',
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w900,
          fontSize: rc * 0.8,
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

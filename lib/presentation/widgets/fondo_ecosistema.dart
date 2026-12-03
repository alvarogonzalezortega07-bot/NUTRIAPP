import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/ajustes/servicio_ajustes.dart';
import 'estilo.dart';

/// Recurso único del fondo del ecosistema: el laboratorio nutricional del
/// diseño de referencia (silueta anatómica, mancuernas, batido, plantas,
/// lámparas y suelo pulido) sin carpetas, marca ni pulsadores. Los bordes son
/// píxeles originales de la referencia; el centro, que tapaban las carpetas,
/// es un degradado limpio con los colores medidos (sin manchas de relleno).
const recursoFondoEcosistema = 'assets/portada/fondo_ecosistema.jpg';

/// Proporción alto/ancho del recurso (2410 × 2612).
const _proporcion = 2612 / 2410;

/// Fondo común de la portada y de todas las pantallas interiores.
///
/// Se monta una sola vez en la raíz de la app (detrás del Scaffold), así
/// continúa idéntico al navegar entre apartados, abarca la barra de estado,
/// los extremos y la barra inferior, y nunca se recarga con otra escala.
/// En los interiores ([interior]) añade un velo azul noche para que paneles,
/// campos, gráficos y textos se lean sin interferencias.
class FondoEcosistema extends StatelessWidget {
  const FondoEcosistema({super.key, this.interior = false});

  final bool interior;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, r) {
          final w = r.maxWidth, h = r.maxHeight;
          final alargada = h / w > _proporcion * 1.08;
          return Stack(fit: StackFit.expand, children: [
            if (!alargada)
              // Tabletas y pantallas apaisadas: la imagen entera cubre la
              // pantalla, con el techo luminoso y la decoración visibles.
              Image.asset(recursoFondoEcosistema,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.35),
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true)
            else ...[
              // Móviles alargados: techo y decoración superior arriba; suelo,
              // lámparas y plantas abajo; entre ambos, el mismo degradado del
              // centro de la referencia. Sin estirar ni repetir la imagen.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    Color(0xFF0A72AE),
                    Color(0xFF0E93D8),
                    Color(0xFF20A8EB),
                    Color(0xFF0E93D8),
                    Color(0xFF0A72AE),
                  ], stops: [0, 0.25, 0.5, 0.75, 1]),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: w * _proporcion * 0.50,
                child: _Fundido(
                  arriba: false,
                  child: Image.asset(recursoFondoEcosistema,
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: math.min(h * 0.62, w * _proporcion * 0.56),
                child: _Fundido(
                  arriba: true,
                  child: Image.asset(recursoFondoEcosistema,
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.bottomCenter,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true),
                ),
              ),
            ],
            // Detalles vectoriales nítidos a cualquier resolución.
            CustomPaint(painter: PintorEcosistema(estiloActual.resplandor ? estiloActual.intensidad : 0.3)),
            if (interior)
              // Velo de contraste de los interiores (el fondo sigue siendo el
              // mismo, pero no compite con los datos).
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xA6031522), Color(0x80041C30), Color(0x8C031522)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
            if (estiloActual.modo == ModoVisual.nocturno) const ColoredBox(color: Color(0x99020812)),
          ]);
        }),
      ),
    );
  }
}

/// Funde un borde de la imagen con el degradado de fondo (sin costuras).
class _Fundido extends StatelessWidget {
  const _Fundido({required this.arriba, required this.child});

  final bool arriba;
  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (b) => LinearGradient(
          begin: arriba ? Alignment.bottomCenter : Alignment.topCenter,
          end: arriba ? Alignment.topCenter : Alignment.bottomCenter,
          colors: const [Colors.white, Colors.white, Colors.transparent],
          stops: const [0, 0.80, 1],
        ).createShader(b),
        child: child,
      );
}

/// Arcos luminosos del techo, rejilla hexagonal tenue, línea de pulso y
/// partículas de luz, dibujados en vectorial (siempre nítidos).
class PintorEcosistema extends CustomPainter {
  const PintorEcosistema(this.intensidad, {this.suelo = 0.86});

  final double intensidad;

  /// Altura relativa de la línea del suelo pulido.
  final double suelo;

  @override
  void paint(Canvas canvas, Size s) {
    final k = 0.35 + 0.65 * intensidad;
    final w = s.width, h = s.height;
    final ref = math.min(w, h * 0.95);
    // Arcos del techo (túnel holográfico): halo y núcleo nítido.
    for (final (f, a) in [(0.80, 0.85), (0.98, 0.55)]) {
      final rect = Rect.fromCenter(center: Offset(w / 2, ref * 0.32), width: w * f * 1.5, height: ref * f * 0.95);
      canvas.drawArc(
          rect,
          math.pi * 1.06,
          math.pi * 0.88,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..color = const Color(0xFF3FD8FF).withValues(alpha: 0.45 * a * k)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      canvas.drawArc(
          rect,
          math.pi * 1.06,
          math.pi * 0.88,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFFD8FBFF).withValues(alpha: a * k));
    }
    // Suelo pulido: línea del horizonte y reflejos de luces (cian y ámbar),
    // como bajo las carpetas del diseño.
    final ySuelo = h * suelo;
    canvas.drawRect(
        Rect.fromLTWH(0, ySuelo - 1, w, 2),
        Paint()
          ..shader = LinearGradient(colors: [
            const Color(0x0046E4FF),
            const Color(0xFF8CF3FF).withValues(alpha: 0.55 * k),
            const Color(0x0046E4FF),
          ]).createShader(Rect.fromLTWH(0, ySuelo - 1, w, 2)));
    for (final (x, color, a) in [
      (0.06, const Color(0xFFFFB04A), 0.70),
      (0.26, const Color(0xFF3FD8FF), 0.60),
      (0.50, const Color(0xFF6FF0FF), 0.55),
      (0.74, const Color(0xFF3FD8FF), 0.60),
      (0.94, const Color(0xFFFFB04A), 0.70),
    ]) {
      final r = Rect.fromCenter(center: Offset(w * x, ySuelo + ref * 0.02), width: ref * 0.26, height: ref * 0.07);
      canvas.drawOval(
          r,
          Paint()
            ..shader = RadialGradient(colors: [color.withValues(alpha: a * k), color.withValues(alpha: 0)])
                .createShader(r));
    }
    // Rejilla hexagonal muy tenue.
    final hex = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.045 * k);
    final lado = math.max(16.0, ref * 0.045);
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
    // Línea de pulso (ECG) tenue.
    final yb = h * 0.47;
    final ecg = Path()..moveTo(0, yb);
    final paso = math.max(140.0, w * 0.32);
    for (var x = 0.0; x < w; x += paso) {
      ecg
        ..lineTo(x + paso * 0.38, yb)
        ..lineTo(x + paso * 0.45, yb - paso * 0.16)
        ..lineTo(x + paso * 0.52, yb + paso * 0.11)
        ..lineTo(x + paso * 0.58, yb)
        ..lineTo(x + paso, yb);
    }
    canvas.drawPath(
        ecg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0xFF22E6FF).withValues(alpha: 0.12 * k));
    // Partículas de luz.
    final rnd = math.Random(11);
    final p = Paint();
    for (var i = 0; i < 70; i++) {
      p.color = Colors.white.withValues(alpha: (0.10 + rnd.nextDouble() * 0.35) * k);
      canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 0.6 + rnd.nextDouble() * 1.3, p);
    }
  }

  @override
  bool shouldRepaint(covariant PintorEcosistema o) => o.intensidad != intensidad || o.suelo != suelo;
}

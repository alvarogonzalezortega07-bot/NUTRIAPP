import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Icono realista de carpeta con relieve: solapa trasera con pestaña,
/// hojas asomando, tapa delantera en perspectiva con canto inferior
/// (efecto de botón sobresaliente), brillo, sombra de color y emblema
/// grabado de la carpeta.
class IconoCarpeta extends StatelessWidget {
  const IconoCarpeta({super.key, required this.carpeta, this.tamano = 48});

  final Carpeta carpeta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final canto = tamano * 0.07;
    return SizedBox(
      width: tamano,
      height: tamano + canto,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: PintorCarpeta(carpeta, canto)),
          ),
          // Emblema grabado sobre la tapa delantera.
          Positioned(
            left: 0,
            right: 0,
            top: tamano * 0.40,
            height: tamano * 0.50,
            child: Center(
              child: Icon(
                carpeta.icono,
                size: tamano * 0.36,
                color: carpeta.textoSobreColor,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: tamano * 0.04,
                    offset: Offset(0, tamano * 0.025),
                  ),
                  Shadow(
                    color: Colors.white.withValues(alpha: 0.35),
                    blurRadius: 0,
                    offset: Offset(0, -tamano * 0.012),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PintorCarpeta extends CustomPainter {
  PintorCarpeta(this.carpeta, this.canto);

  final Carpeta carpeta;
  final double canto;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height - canto;
    final oscuro = carpeta.colorOscuro;
    final claro = carpeta.colorClaro;
    final r = w * 0.10;

    // Sombra de color bajo la carpeta.
    canvas.drawRRect(
      RRect.fromLTRBR(w * 0.06, h * 0.30 + canto, w * 0.94, h + canto * 0.9,
          Radius.circular(r)),
      Paint()
        ..color = oscuro.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.09),
    );

    // Solapa trasera con pestaña.
    final trasera = Path()
      ..moveTo(w * 0.04, h * 0.20)
      ..quadraticBezierTo(w * 0.04, h * 0.06, w * 0.14, h * 0.06)
      ..lineTo(w * 0.36, h * 0.06)
      ..quadraticBezierTo(w * 0.42, h * 0.06, w * 0.46, h * 0.12)
      ..lineTo(w * 0.50, h * 0.17)
      ..lineTo(w * 0.86, h * 0.17)
      ..quadraticBezierTo(w * 0.96, h * 0.17, w * 0.96, h * 0.27)
      ..lineTo(w * 0.96, h * 0.86)
      ..lineTo(w * 0.04, h * 0.86)
      ..close();
    canvas.drawPath(
      trasera,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(oscuro, Colors.black, 0.05)!,
            Color.lerp(oscuro, Colors.black, 0.30)!,
          ],
        ).createShader(Offset.zero & size),
    );
    // Brillo del borde de la pestaña.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.10, h * 0.075)
        ..lineTo(w * 0.36, h * 0.075),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = w * 0.015
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // Hojas asomando (dos papeles ligeramente girados).
    void hoja(double inclinacion, double dx, Color color) {
      canvas.save();
      canvas.translate(w * 0.5 + dx, h * 0.55);
      canvas.rotate(inclinacion);
      final rect = RRect.fromLTRBR(
          -w * 0.36, -h * 0.34, w * 0.36, h * 0.30, Radius.circular(w * 0.03));
      canvas.drawRRect(rect, Paint()..color = color);
      final linea = Paint()
        ..color = oscuro.withValues(alpha: 0.18)
        ..strokeWidth = w * 0.012;
      for (var i = 0; i < 3; i++) {
        final y = -h * 0.26 + i * h * 0.05;
        canvas.drawLine(Offset(-w * 0.26, y), Offset(w * 0.20 - i * w * 0.06, y),
            linea);
      }
      canvas.restore();
    }

    hoja(-0.07, -w * 0.02, const Color(0xFFEDEFF2));
    hoja(0.05, w * 0.02, Colors.white);

    // Canto inferior de la tapa (volumen de botón sobresaliente).
    Path tapa(double dy) => Path()
      ..moveTo(w * 0.06, h * 0.38 + dy)
      ..quadraticBezierTo(w * 0.07, h * 0.34 + dy, w * 0.13, h * 0.34 + dy)
      ..lineTo(w * 0.87, h * 0.34 + dy)
      ..quadraticBezierTo(w * 0.93, h * 0.34 + dy, w * 0.94, h * 0.38 + dy)
      ..lineTo(w * 0.995, h * 0.90 + dy)
      ..quadraticBezierTo(w, h + dy, w * 0.90, h + dy)
      ..lineTo(w * 0.10, h + dy)
      ..quadraticBezierTo(0, h + dy, w * 0.005, h * 0.90 + dy)
      ..close();

    canvas.drawPath(
        tapa(canto), Paint()..color = Color.lerp(oscuro, Colors.black, 0.35)!);

    // Tapa delantera con degradado.
    final frente = tapa(0);
    canvas.drawPath(
      frente,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [claro, Color.lerp(claro, oscuro, 0.55)!, oscuro],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromLTWH(0, h * 0.34, w, h * 0.66)),
    );

    // Brillo superior de la tapa.
    canvas.save();
    canvas.clipPath(frente);
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.34, w, h * 0.26),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.34, w, h * 0.26)),
    );
    // Reflejo diagonal.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.62, h * 0.34)
        ..lineTo(w * 0.78, h * 0.34)
        ..lineTo(w * 0.50, h)
        ..lineTo(w * 0.34, h)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );
    canvas.restore();

    // Filo superior iluminado.
    canvas.drawLine(
      Offset(w * 0.13, h * 0.35),
      Offset(w * 0.87, h * 0.35),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.70)
        ..strokeWidth = w * 0.018
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant PintorCarpeta old) =>
      old.carpeta != carpeta || old.canto != canto;
}

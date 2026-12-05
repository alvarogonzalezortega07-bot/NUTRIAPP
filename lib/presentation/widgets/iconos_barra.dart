import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Iconos PROPIOS de la barra inferior: vectoriales, coloridos y luminosos
/// (volumen con degradados, brillo y sombra), uno por apartado y ligado a su
/// contenido. Se dibujan con Flutter, así que se ven idénticos en cualquier
/// móvil o tableta (los emojis cambian según el fabricante) y son nítidos a
/// cualquier tamaño sin cargar imágenes.
class IconoBarraColor extends StatelessWidget {
  const IconoBarraColor({super.key, required this.carpeta, required this.tamano, this.activo = false});

  final Carpeta carpeta;
  final double tamano;
  final bool activo;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: tamano,
        child: CustomPaint(painter: PintorIconoBarra(carpeta, activo: activo)),
      );
}

class PintorIconoBarra extends CustomPainter {
  PintorIconoBarra(this.carpeta, {this.activo = false});

  final Carpeta carpeta;
  final bool activo;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * k) / 2, (size.height - 100 * k) / 2);
    canvas.scale(k);
    // Halo de color de la carpeta (más intenso si está activa).
    canvas.drawCircle(
        const Offset(50, 54),
        40,
        Paint()
          ..color = carpeta.colorClaro.withValues(alpha: activo ? 0.55 : 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    switch (carpeta) {
      case Carpeta.perfil:
        _perfil(canvas);
      case Carpeta.informes:
        _informes(canvas);
      case Carpeta.suplementacion:
        _suplementacion(canvas);
      case Carpeta.dietaActual:
        _dieta(canvas);
      case Carpeta.misDietas:
        _misDietas(canvas);
      case Carpeta.evolucion:
        _evolucion(canvas);
      case Carpeta.compra:
        _compra(canvas);
      case Carpeta.inicio:
        _inicio(canvas);
    }
    canvas.restore();
  }

  // ---------- utilidades ----------

  static Paint _grad(Rect r, List<Color> c, {Alignment desde = Alignment.topLeft, Alignment hasta = Alignment.bottomRight}) =>
      Paint()..shader = LinearGradient(begin: desde, end: hasta, colors: c).createShader(r);

  static Paint _radial(Rect r, List<Color> c) =>
      Paint()..shader = RadialGradient(center: const Alignment(-0.35, -0.4), radius: 0.9, colors: c).createShader(r);

  /// Sombra suave bajo la pieza (relieve).
  static void _sombra(Canvas c, Path p, [double dy = 3]) {
    c.drawPath(
        p.shift(Offset(0, dy)),
        Paint()
          ..color = const Color(0x88000814)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
  }

  /// Brillo de cristal en la parte superior de una pieza.
  static void _brillo(Canvas c, Rect r, {double radio = 6, double alfa = 0.55}) {
    final b = Rect.fromLTWH(r.left + r.width * 0.12, r.top + r.height * 0.06, r.width * 0.5, r.height * 0.22);
    c.drawRRect(
        RRect.fromRectAndRadius(b, Radius.circular(radio)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: alfa), Colors.white.withValues(alpha: 0)],
          ).createShader(b));
  }

  static Paint _trazo(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  // ---------- PERFIL NUTRICIONAL: silueta + datos ----------
  void _perfil(Canvas c) {
    final cabeza = Path()..addOval(Rect.fromCircle(center: const Offset(38, 28), radius: 13));
    final cuerpo = Path()
      ..moveTo(14, 86)
      ..cubicTo(14, 58, 24, 46, 38, 46)
      ..cubicTo(52, 46, 62, 58, 62, 86)
      ..close();
    _sombra(c, cuerpo);
    _sombra(c, cabeza);
    c.drawPath(cuerpo, _grad(const Rect.fromLTWH(14, 46, 48, 40), const [Color(0xFF8CF3FF), Color(0xFF1E8BFF), Color(0xFF0A3FB0)]));
    c.drawPath(cabeza, _radial(const Rect.fromLTWH(25, 15, 26, 26), const [Color(0xFFE6FDFF), Color(0xFF46D2FF), Color(0xFF0E5ED8)]));
    _brillo(c, const Rect.fromLTWH(18, 48, 40, 36), radio: 10, alfa: 0.4);
    // Barras de datos (composición): verde, ámbar y rosa.
    const barras = [(68.0, 62.0, Color(0xFF7CFF5B), Color(0xFF14A05A)), (77.0, 48.0, Color(0xFFFFE15B), Color(0xFFF08A00)), (86.0, 34.0, Color(0xFFFF8BD8), Color(0xFFD0108A))];
    for (final (x, top, a, b) in barras) {
      final r = RRect.fromRectAndRadius(Rect.fromLTRB(x, top, x + 7, 86), const Radius.circular(3));
      _sombra(c, Path()..addRRect(r), 2);
      c.drawRRect(r, _grad(r.outerRect, [a, b], desde: Alignment.topCenter, hasta: Alignment.bottomCenter));
    }
    c.drawCircle(const Offset(89.5, 26), 4.5, Paint()..color = const Color(0xFFFFFFFF));
    c.drawCircle(const Offset(89.5, 26), 2.6, Paint()..color = const Color(0xFFD0108A));
  }

  // ---------- INFORMES CLÍNICOS: carpeta clínica con cruz médica ----------
  void _informes(Canvas c) {
    final tabla = RRect.fromRectAndRadius(const Rect.fromLTWH(20, 16, 54, 72), const Radius.circular(8));
    _sombra(c, Path()..addRRect(tabla));
    c.drawRRect(tabla, _grad(tabla.outerRect, const [Color(0xFFD9B4FF), Color(0xFF8A3CF0), Color(0xFF4A12A8)]));
    final hoja = RRect.fromRectAndRadius(const Rect.fromLTWH(26, 24, 42, 58), const Radius.circular(4));
    c.drawRRect(hoja, _grad(hoja.outerRect, const [Color(0xFFFFFFFF), Color(0xFFE6ECFF)]));
    // Pinza.
    final pinza = RRect.fromRectAndRadius(const Rect.fromLTWH(36, 10, 22, 12), const Radius.circular(4));
    c.drawRRect(pinza, _grad(pinza.outerRect, const [Color(0xFFFFE9A8), Color(0xFFE0A100)]));
    // Trazo de electrocardiograma.
    final ecg = Path()
      ..moveTo(30, 52)
      ..lineTo(38, 52)
      ..lineTo(42, 42)
      ..lineTo(47, 62)
      ..lineTo(51, 48)
      ..lineTo(54, 52)
      ..lineTo(64, 52);
    c.drawPath(ecg, _trazo(const Color(0xFFFF2D6B), 3.2));
    c.drawLine(const Offset(31, 68), const Offset(60, 68), _trazo(const Color(0xFFB9A4E8), 3));
    c.drawLine(const Offset(31, 75), const Offset(52, 75), _trazo(const Color(0xFFB9A4E8), 3));
    // Insignia con cruz médica.
    final insignia = Path()..addOval(Rect.fromCircle(center: const Offset(74, 70), radius: 16));
    _sombra(c, insignia);
    c.drawPath(insignia, _radial(Rect.fromCircle(center: const Offset(74, 70), radius: 16), const [Color(0xFFFF8FA8), Color(0xFFE5143C), Color(0xFF9E0A26)]));
    final cruz = Paint()..color = Colors.white;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(74, 70), width: 18, height: 6), const Radius.circular(2)), cruz);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(74, 70), width: 6, height: 18), const Radius.circular(2)), cruz);
    _brillo(c, tabla.outerRect, radio: 8, alfa: 0.35);
  }

  // ---------- SUPLEMENTACIÓN: bote, cápsula y hoja ----------
  void _suplementacion(Canvas c) {
    final bote = RRect.fromRectAndRadius(const Rect.fromLTWH(16, 30, 38, 58), const Radius.circular(9));
    _sombra(c, Path()..addRRect(bote));
    c.drawRRect(bote, _grad(bote.outerRect, const [Color(0xFFFFD27A), Color(0xFFFF8A1E), Color(0xFFC24A00)]));
    final tapa = RRect.fromRectAndRadius(const Rect.fromLTWH(20, 16, 30, 15), const Radius.circular(4));
    c.drawRRect(tapa, _grad(tapa.outerRect, const [Color(0xFFFFFFFF), Color(0xFFC9D6E8)], desde: Alignment.topCenter, hasta: Alignment.bottomCenter));
    for (var x = 24.0; x < 48; x += 5) {
      c.drawLine(Offset(x, 19), Offset(x, 28), _trazo(const Color(0x55203A5C), 1.4));
    }
    final etiqueta = RRect.fromRectAndRadius(const Rect.fromLTWH(20, 48, 30, 22), const Radius.circular(4));
    c.drawRRect(etiqueta, Paint()..color = const Color(0xF2FFFFFF));
    c.drawLine(const Offset(25, 55), const Offset(45, 55), _trazo(const Color(0xFFFF8A1E), 3));
    c.drawLine(const Offset(25, 63), const Offset(39, 63), _trazo(const Color(0xFF7CC9A0), 3));
    _brillo(c, bote.outerRect, radio: 9, alfa: 0.45);
    // Cápsula bicolor inclinada.
    c.save();
    c.translate(72, 64);
    c.rotate(-math.pi / 4);
    final mitadA = RRect.fromRectAndCorners(const Rect.fromLTWH(-20, -8, 20, 16),
        topLeft: const Radius.circular(8), bottomLeft: const Radius.circular(8));
    final mitadB = RRect.fromRectAndCorners(const Rect.fromLTWH(0, -8, 20, 16),
        topRight: const Radius.circular(8), bottomRight: const Radius.circular(8));
    _sombra(c, Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -8, 40, 16), const Radius.circular(8))));
    c.drawRRect(mitadA, _grad(mitadA.outerRect, const [Color(0xFFFF6B5B), Color(0xFFD0201A)], desde: Alignment.topCenter, hasta: Alignment.bottomCenter));
    c.drawRRect(mitadB, _grad(mitadB.outerRect, const [Color(0xFFFFFFFF), Color(0xFFDCE6F2)], desde: Alignment.topCenter, hasta: Alignment.bottomCenter));
    c.drawLine(const Offset(-14, -4), const Offset(12, -4), _trazo(Colors.white.withValues(alpha: 0.7), 2));
    c.restore();
    // Hoja verde.
    final hoja = Path()
      ..moveTo(62, 34)
      ..cubicTo(66, 16, 84, 12, 92, 14)
      ..cubicTo(92, 26, 82, 40, 62, 34)
      ..close();
    _sombra(c, hoja, 2);
    c.drawPath(hoja, _grad(const Rect.fromLTWH(62, 12, 30, 26), const [Color(0xFFB8FF6B), Color(0xFF22B04A)]));
    c.drawLine(const Offset(64, 33), const Offset(86, 18), _trazo(const Color(0xFF0E7A30), 1.6));
  }

  // ---------- DIETA ACTUAL: plato saludable ----------
  void _dieta(Canvas c) {
    final plato = Path()..addOval(Rect.fromCircle(center: const Offset(50, 56), radius: 36));
    _sombra(c, plato, 4);
    c.drawPath(plato, _radial(Rect.fromCircle(center: const Offset(50, 56), radius: 36), const [Color(0xFFFFFFFF), Color(0xFFE3EEF8), Color(0xFFB4C8DC)]));
    c.drawCircle(const Offset(50, 56), 27, Paint()..color = const Color(0xFFF4F9FF));
    c.drawCircle(const Offset(50, 56), 27, _trazo(const Color(0xFFC8D8E8), 1.5));
    // Hojas de ensalada.
    void hoja(Offset o, double ang, Color a, Color b) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(ang);
      final p = Path()
        ..moveTo(0, 0)
        ..cubicTo(6, -12, 20, -12, 24, 0)
        ..cubicTo(20, 10, 6, 10, 0, 0)
        ..close();
      c.drawPath(p, _grad(const Rect.fromLTWH(0, -10, 24, 20), [a, b]));
      c.drawLine(const Offset(2, 0), const Offset(21, 0), _trazo(b.withValues(alpha: 0.8), 1.2));
      c.restore();
    }

    hoja(const Offset(28, 52), -0.5, const Color(0xFFC6FF6B), const Color(0xFF1E9E1A));
    hoja(const Offset(34, 66), 0.1, const Color(0xFF9BF23C), const Color(0xFF16801A));
    hoja(const Offset(46, 40), 0.4, const Color(0xFFB8FF8A), const Color(0xFF2AA84A));
    // Tomate y huevo.
    c.drawCircle(const Offset(64, 50), 9, _radial(Rect.fromCircle(center: const Offset(64, 50), radius: 9), const [Color(0xFFFFB0A0), Color(0xFFF0301E), Color(0xFFA81408)]));
    c.drawCircle(const Offset(61, 47), 2.4, Paint()..color = Colors.white.withValues(alpha: 0.7));
    c.drawOval(Rect.fromCenter(center: const Offset(62, 68), width: 20, height: 15), Paint()..color = Colors.white);
    c.drawCircle(const Offset(62, 68), 5, _radial(Rect.fromCircle(center: const Offset(62, 68), radius: 5), const [Color(0xFFFFF27A), Color(0xFFFFB000)]));
    // Rodajas de zanahoria.
    c.drawCircle(const Offset(48, 72), 4.5, Paint()..color = const Color(0xFFFF8A1E));
    c.drawCircle(const Offset(48, 72), 2, Paint()..color = const Color(0xFFFFC27A));
    // Brillo del plato.
    c.drawArc(Rect.fromCircle(center: const Offset(50, 56), radius: 33), math.pi * 1.1, math.pi * 0.5, false,
        _trazo(Colors.white.withValues(alpha: 0.9), 2.5));
  }

  // ---------- MIS DIETAS: recetario abierto con cubiertos ----------
  void _misDietas(Canvas c) {
    final libro = Path()
      ..moveTo(10, 30)
      ..quadraticBezierTo(30, 22, 50, 30)
      ..quadraticBezierTo(70, 22, 90, 30)
      ..lineTo(90, 82)
      ..quadraticBezierTo(70, 74, 50, 82)
      ..quadraticBezierTo(30, 74, 10, 82)
      ..close();
    _sombra(c, libro, 4);
    c.drawPath(libro, _grad(const Rect.fromLTWH(10, 22, 80, 60), const [Color(0xFFFF8FDA), Color(0xFFE0179A), Color(0xFF8A0A5E)]));
    final pagI = Path()
      ..moveTo(14, 32)
      ..quadraticBezierTo(31, 26, 48, 33)
      ..lineTo(48, 77)
      ..quadraticBezierTo(31, 70, 14, 76)
      ..close();
    final pagD = Path()
      ..moveTo(52, 33)
      ..quadraticBezierTo(69, 26, 86, 32)
      ..lineTo(86, 76)
      ..quadraticBezierTo(69, 70, 52, 77)
      ..close();
    final papel = _grad(const Rect.fromLTWH(14, 26, 72, 52), const [Color(0xFFFFFFFF), Color(0xFFFFE8F6)]);
    c.drawPath(pagI, papel);
    c.drawPath(pagD, papel);
    for (var i = 0; i < 4; i++) {
      final y = 42.0 + i * 8;
      c.drawLine(Offset(57, y), Offset(i.isEven ? 80 : 74, y - 1.5), _trazo(const Color(0xFFF2A6D4), 2.2));
    }
    // Tenedor y cuchara en la página izquierda.
    final metal = _trazo(const Color(0xFF14A05A), 3);
    c.drawLine(const Offset(24, 40), const Offset(24, 70), metal);
    for (final dx in [-4.0, 0.0, 4.0]) {
      c.drawLine(Offset(24 + dx, 38), Offset(24 + dx, 47), _trazo(const Color(0xFF14A05A), 2));
    }
    c.drawOval(Rect.fromCenter(center: const Offset(38, 44), width: 9, height: 12), Paint()..color = const Color(0xFFFF8A1E));
    c.drawLine(const Offset(38, 49), const Offset(38, 70), _trazo(const Color(0xFFFF8A1E), 3));
    // Destello.
    final estrella = Path();
    for (var i = 0; i < 8; i++) {
      final r = i.isEven ? 10.0 : 3.5;
      final a = i * math.pi / 4 - math.pi / 2;
      final p = Offset(82 + r * math.cos(a), 18 + r * math.sin(a));
      if (i == 0) {
        estrella.moveTo(p.dx, p.dy);
      } else {
        estrella.lineTo(p.dx, p.dy);
      }
    }
    estrella.close();
    c.drawPath(estrella, _grad(const Rect.fromLTWH(72, 8, 20, 20), const [Color(0xFFFFF7A8), Color(0xFFFFC21E)]));
  }

  // ---------- EVOLUCIÓN Y PROGRESO: gráfica con flecha ascendente ----------
  void _evolucion(Canvas c) {
    const barras = [(14.0, 66.0), (32.0, 54.0), (50.0, 42.0), (68.0, 30.0)];
    for (final (x, top) in barras) {
      final r = RRect.fromRectAndRadius(Rect.fromLTRB(x, top, x + 14, 86), const Radius.circular(4));
      _sombra(c, Path()..addRRect(r), 3);
      c.drawRRect(r, _grad(r.outerRect, const [Color(0xFF9CFFF0), Color(0xFF16C8B4), Color(0xFF07605C)], desde: Alignment.topCenter, hasta: Alignment.bottomCenter));
      _brillo(c, r.outerRect, radio: 3, alfa: 0.5);
    }
    final flecha = Path()
      ..moveTo(12, 58)
      ..lineTo(38, 38)
      ..lineTo(52, 48)
      ..lineTo(80, 20);
    c.drawPath(flecha.shift(const Offset(0, 2.5)), _trazo(const Color(0x88000814), 7));
    c.drawPath(flecha, _trazo(const Color(0xFFFFB02E), 6.5));
    c.drawPath(flecha, _trazo(const Color(0xFFFFE9A8), 2));
    final punta = Path()
      ..moveTo(88, 12)
      ..lineTo(85, 32)
      ..lineTo(68, 15)
      ..close();
    c.drawPath(punta, _grad(const Rect.fromLTWH(68, 12, 20, 20), const [Color(0xFFFFE9A8), Color(0xFFFF8A00)]));
  }

  // ---------- LISTA DE LA COMPRA: carrito con productos frescos ----------
  void _compra(Canvas c) {
    c.drawCircle(const Offset(38, 54), 12, _radial(Rect.fromCircle(center: const Offset(38, 54), radius: 12), const [Color(0xFFFFB0A0), Color(0xFFE5143C)]));
    c.drawCircle(const Offset(58, 52), 12, _radial(Rect.fromCircle(center: const Offset(58, 52), radius: 12), const [Color(0xFFD8FF8A), Color(0xFF1E9E1A)]));
    final cesta = Path()
      ..moveTo(18, 52)
      ..lineTo(84, 52)
      ..lineTo(76, 76)
      ..lineTo(26, 76)
      ..close();
    _sombra(c, cesta);
    c.drawPath(cesta, _grad(const Rect.fromLTWH(18, 52, 66, 24), const [Color(0xFF8FD0FF), Color(0xFF1E6EF0), Color(0xFF0A2E9E)]));
    for (var x = 34.0; x < 76; x += 10) {
      c.drawLine(Offset(x, 56), Offset(x - 1, 72), _trazo(Colors.white.withValues(alpha: 0.55), 2));
    }
    c.drawPath(Path()..moveTo(8, 40)..lineTo(18, 40)..lineTo(26, 76), _trazo(const Color(0xFFDCE6F2), 4));
    for (final x in [32.0, 70.0]) {
      c.drawCircle(Offset(x, 86), 6, _radial(Rect.fromCircle(center: Offset(x, 86), radius: 6), const [Color(0xFFFFFFFF), Color(0xFF7A8CA8)]));
    }
  }

  // ---------- INICIO: casa ----------
  void _inicio(Canvas c) {
    final casa = Path()
      ..moveTo(50, 14)
      ..lineTo(88, 48)
      ..lineTo(78, 48)
      ..lineTo(78, 86)
      ..lineTo(22, 86)
      ..lineTo(22, 48)
      ..lineTo(12, 48)
      ..close();
    _sombra(c, casa);
    c.drawPath(casa, _grad(const Rect.fromLTWH(12, 14, 76, 72), const [Color(0xFF9FF4FF), Color(0xFF2A8BFF), Color(0xFF0E3478)]));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(42, 60, 16, 26), const Radius.circular(3)),
        _grad(const Rect.fromLTWH(42, 60, 16, 26), const [Color(0xFFFFE9A8), Color(0xFFFFB02E)]));
  }

  @override
  bool shouldRepaint(covariant PintorIconoBarra o) => o.carpeta != carpeta || o.activo != activo;
}

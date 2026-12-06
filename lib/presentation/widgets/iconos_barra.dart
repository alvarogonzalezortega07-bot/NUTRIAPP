import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Iconos PROPIOS de la barra inferior (incluido INICIO) en estilo 2.5D
/// bio-cyberpunk de interfaz de videojuego: insignia octogonal con canto en
/// relieve, cristal oscuro del color de la carpeta, filo de neón, pistas de
/// circuito y brote bioluminiscente; el símbolo va extruido (cara superior +
/// costado) con luz de borde. Vectorial: idéntico en cualquier móvil o
/// tableta, nítido a cualquier tamaño y sin imágenes que decodificar.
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

  static const _bio = Color(0xFF7CFFB2); // verde bioluminiscente
  static const _cian = Color(0xFF3FF4FF);
  static const _magenta = Color(0xFFFF3FD8);

  Color get _claro => carpeta == Carpeta.inicio ? _cian : carpeta.colorClaro;
  Color get _oscuro => carpeta == Carpeta.inicio ? const Color(0xFF0E3478) : carpeta.colorOscuro;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * k) / 2, (size.height - 100 * k) / 2);
    canvas.scale(k);
    _insignia(canvas);
    canvas.save();
    // El símbolo flota un poco sobre la insignia (2.5D).
    canvas.translate(0, -2);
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
    canvas.restore();
  }

  // ---------------------------------------------------------------- base

  /// Octógono achaflanado (marco típico de interfaz de videojuego).
  static Path _octogono(Rect r, double ch) => Path()
    ..moveTo(r.left + ch, r.top)
    ..lineTo(r.right - ch, r.top)
    ..lineTo(r.right, r.top + ch)
    ..lineTo(r.right, r.bottom - ch)
    ..lineTo(r.right - ch, r.bottom)
    ..lineTo(r.left + ch, r.bottom)
    ..lineTo(r.left, r.bottom - ch)
    ..lineTo(r.left, r.top + ch)
    ..close();

  void _insignia(Canvas c) {
    const cara = Rect.fromLTWH(6, 4, 88, 86);
    final placa = _octogono(cara, 18);
    // Resplandor exterior (más intenso si el acceso está activo).
    c.drawPath(
        placa,
        Paint()
          ..color = _claro.withValues(alpha: activo ? 0.85 : 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, activo ? 9 : 5));
    // Canto en relieve: la placa extruida hacia abajo.
    for (var d = 7.0; d > 0; d -= 1) {
      c.drawPath(placa.shift(Offset(0, d)), Paint()..color = Color.lerp(_oscuro, Colors.black, 0.55 + d * 0.03)!);
    }
    // Cara de cristal oscuro tintado.
    c.drawPath(
        placa,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(_oscuro, const Color(0xFF02101F), 0.30)!,
              Color.lerp(_oscuro, const Color(0xFF010812), 0.78)!,
            ],
          ).createShader(cara));
    c.save();
    c.clipPath(placa);
    // Pistas de circuito bio.
    final pista = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = _bio.withValues(alpha: 0.35);
    c.drawPath(
        Path()
          ..moveTo(6, 70)
          ..lineTo(20, 70)
          ..lineTo(28, 78)
          ..lineTo(28, 92)
          ..moveTo(94, 30)
          ..lineTo(82, 30)
          ..lineTo(76, 22)
          ..lineTo(76, 4)
          ..moveTo(94, 62)
          ..lineTo(86, 62)
          ..lineTo(80, 68),
        pista);
    for (final p in const [Offset(28, 78), Offset(76, 22), Offset(80, 68), Offset(20, 70)]) {
      c.drawCircle(p, 1.8, Paint()..color = _bio.withValues(alpha: 0.8));
    }
    // Barrido de luz diagonal del cristal.
    c.drawPath(
        Path()
          ..moveTo(6, 4)
          ..lineTo(56, 4)
          ..lineTo(6, 50)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.center,
            colors: [Colors.white.withValues(alpha: 0.20), Colors.white.withValues(alpha: 0)],
          ).createShader(cara));
    c.restore();
    // Filo de neón: color de la carpeta → cian → magenta.
    c.drawPath(
        placa,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = activo ? 3.4 : 2.6
          ..shader = SweepGradient(
            colors: [_claro, _cian, _magenta.withValues(alpha: 0.9), _claro],
            stops: const [0, 0.4, 0.7, 1],
          ).createShader(cara));
    c.drawPath(
        _octogono(cara.deflate(3.5), 15.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.30));
    // Marcas HUD en las esquinas achaflanadas.
    final hud = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.85);
    c.drawLine(const Offset(9, 18), const Offset(17, 9), hud);
    c.drawLine(const Offset(83, 85), const Offset(91, 76), hud);
    // Brote bioluminiscente en la esquina inferior izquierda.
    final brote = Path()
      ..moveTo(10, 84)
      ..cubicTo(10, 72, 18, 66, 26, 66)
      ..cubicTo(24, 76, 18, 82, 10, 84)
      ..close();
    c.drawPath(
        brote,
        Paint()
          ..color = _bio.withValues(alpha: 0.7)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    c.drawPath(brote, Paint()..color = _bio);
    c.drawLine(const Offset(11, 83), const Offset(23, 69), _trazo(const Color(0xFF0E7A40), 1.2));
    // Indicador activo: led superior.
    if (activo) {
      final led = RRect.fromRectAndRadius(const Rect.fromLTWH(38, 1, 24, 5), const Radius.circular(3));
      c.drawRRect(
          led,
          Paint()
            ..color = _claro
            ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 5));
      c.drawRRect(led, Paint()..color = Colors.white);
    }
  }

  // ------------------------------------------------------------ utilidades

  static Paint _trazo(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  /// Pieza 2.5D: costado extruido [prof] unidades hacia abajo, cara con
  /// degradado, luz de borde y halo de neón.
  static void _pieza(Canvas c, Path p, List<Color> cara,
      {double prof = 4, Color? costado, Color? neon, bool brillo = true}) {
    final b = p.getBounds();
    final lado = costado ?? Color.lerp(cara.last, Colors.black, 0.55)!;
    if (neon != null) {
      c.drawPath(
          p,
          Paint()
            ..color = neon.withValues(alpha: 0.75)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
    for (var d = prof; d > 0; d -= 0.75) {
      c.drawPath(p.shift(Offset(0, d)), Paint()..color = lado);
    }
    c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cara)
              .createShader(b));
    if (brillo) {
      c.save();
      c.clipPath(p);
      c.drawRect(
          Rect.fromLTWH(b.left, b.top, b.width, b.height * 0.42),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: 0.38), Colors.white.withValues(alpha: 0)],
            ).createShader(b));
      c.restore();
    }
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = Colors.white.withValues(alpha: 0.55));
  }

  static Path _rr(double l, double t, double w, double h, double r) =>
      Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)));

  static Path _circ(double x, double y, double r) => Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  // --------------------------------------------------------------- símbolos

  /// PERFIL: busto con visor, anillo de escaneo y barras de datos.
  void _perfil(Canvas c) {
    c.drawOval(const Rect.fromLTWH(20, 64, 44, 12), _trazo(_cian.withValues(alpha: 0.8), 1.6));
    final cuerpo = Path()
      ..moveTo(22, 72)
      ..cubicTo(22, 54, 30, 46, 42, 46)
      ..cubicTo(54, 46, 62, 54, 62, 72)
      ..close();
    _pieza(c, cuerpo, const [Color(0xFF9CF6FF), Color(0xFF1E8BFF), Color(0xFF0A3FB0)], neon: _cian);
    _pieza(c, _circ(42, 32, 11), const [Color(0xFFE6FDFF), Color(0xFF46D2FF), Color(0xFF0E5ED8)], neon: _cian);
    final visor = RRect.fromRectAndRadius(const Rect.fromLTWH(33, 29, 18, 5), const Radius.circular(2.5));
    c.drawRRect(
        visor,
        Paint()
          ..color = _magenta
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 3));
    c.drawRRect(visor, Paint()..color = _magenta);
    const barras = [
      (66.0, 56.0, Color(0xFF7CFF5B), Color(0xFF14A05A)),
      (73.0, 46.0, Color(0xFFFFE15B), Color(0xFFF08A00)),
      (80.0, 36.0, Color(0xFFFF8BD8), Color(0xFFD0108A)),
    ];
    for (final (x, top, a, b) in barras) {
      _pieza(c, _rr(x, top, 5.5, 72 - top, 1.5), [a, b], prof: 3, neon: a);
    }
  }

  /// INFORMES: tablilla clínica con ECG y cruz médica.
  void _informes(Canvas c) {
    _pieza(c, _rr(24, 20, 44, 56, 6), const [Color(0xFFD9B4FF), Color(0xFF8A3CF0), Color(0xFF4A12A8)], neon: _magenta);
    _pieza(c, _rr(29, 27, 34, 44, 3), const [Color(0xFFFFFFFF), Color(0xFFDDE6FF)], prof: 1.5, brillo: false);
    _pieza(c, _rr(37, 15, 18, 10, 3), const [Color(0xFFFFE9A8), Color(0xFFE0A100)], prof: 2.5);
    final ecg = Path()
      ..moveTo(32, 48)
      ..lineTo(38, 48)
      ..lineTo(41, 39)
      ..lineTo(45, 57)
      ..lineTo(49, 44)
      ..lineTo(52, 48)
      ..lineTo(60, 48);
    c.drawPath(ecg, _trazo(const Color(0xFFFF2D6B), 4)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    c.drawPath(ecg, _trazo(const Color(0xFFFF2D6B), 2.6));
    c.drawLine(const Offset(33, 62), const Offset(55, 62), _trazo(const Color(0xFFB9A4E8), 2.4));
    final cruz = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(68, 66), width: 20, height: 7), const Radius.circular(2)))
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(68, 66), width: 7, height: 20), const Radius.circular(2)));
    _pieza(c, _circ(68, 66, 14), const [Color(0xFFFF8FA8), Color(0xFFE5143C), Color(0xFF9E0A26)],
        neon: const Color(0xFFFF2D6B));
    _pieza(c, cruz, const [Color(0xFFFFFFFF), Color(0xFFE8EEF8)], prof: 2, brillo: false);
  }

  /// SUPLEMENTACIÓN: bote, cápsula bicolor extruida y hoja bio.
  void _suplementacion(Canvas c) {
    _pieza(c, _rr(22, 34, 30, 40, 7), const [Color(0xFFFFD27A), Color(0xFFFF8A1E), Color(0xFFC24A00)],
        neon: const Color(0xFFFFB02E));
    _pieza(c, _rr(25, 22, 24, 12, 3), const [Color(0xFFFFFFFF), Color(0xFFB9C8DC)], prof: 2.5);
    _pieza(c, _rr(26, 46, 22, 14, 3), const [Color(0xFFFFFFFF), Color(0xFFEAF2FF)], prof: 0.8, brillo: false);
    c.drawLine(const Offset(30, 51), const Offset(44, 51), _trazo(const Color(0xFFFF8A1E), 2.4));
    c.drawLine(const Offset(30, 56), const Offset(40, 56), _trazo(const Color(0xFF14A05A), 2.4));
    c.save();
    c.translate(66, 60);
    c.rotate(-math.pi / 4);
    final a = Path()
      ..addRRect(RRect.fromRectAndCorners(const Rect.fromLTWH(-18, -7.5, 18, 15),
          topLeft: const Radius.circular(7.5), bottomLeft: const Radius.circular(7.5)));
    final b = Path()
      ..addRRect(RRect.fromRectAndCorners(const Rect.fromLTWH(0, -7.5, 18, 15),
          topRight: const Radius.circular(7.5), bottomRight: const Radius.circular(7.5)));
    _pieza(c, a, const [Color(0xFFFF6B5B), Color(0xFFD0201A)], prof: 3, neon: const Color(0xFFFF4F6B));
    _pieza(c, b, const [Color(0xFFFFFFFF), Color(0xFFC8D6E8)], prof: 3);
    c.restore();
    final hoja = Path()
      ..moveTo(56, 34)
      ..cubicTo(58, 18, 74, 13, 82, 15)
      ..cubicTo(82, 27, 72, 39, 56, 34)
      ..close();
    _pieza(c, hoja, const [Color(0xFFC6FF8A), Color(0xFF22B04A)], prof: 2.5, neon: _bio);
    c.drawLine(const Offset(58, 33), const Offset(77, 19), _trazo(const Color(0xFF0E7A30), 1.4));
  }

  /// DIETA ACTUAL: plato en perspectiva (elipse con canto) con ensalada.
  void _dieta(Canvas c) {
    final plato = Path()..addOval(const Rect.fromLTWH(14, 34, 72, 40));
    _pieza(c, plato, const [Color(0xFFFFFFFF), Color(0xFFCFE0F0), Color(0xFF8FA8C4)], prof: 6, neon: _bio);
    c.drawOval(const Rect.fromLTWH(24, 40, 52, 27), Paint()..color = const Color(0xFFEFF6FF));
    c.drawOval(const Rect.fromLTWH(24, 40, 52, 27), _trazo(const Color(0xFFB4C8DC), 1.2));
    void hoja(Offset o, double ang, Color a, Color b) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(ang);
      final p = Path()
        ..moveTo(0, 0)
        ..cubicTo(5, -9, 16, -9, 20, 0)
        ..cubicTo(16, 7, 5, 7, 0, 0)
        ..close();
      _pieza(c, p, [a, b], prof: 2.5, brillo: false);
      c.restore();
    }

    hoja(const Offset(28, 52), -0.4, const Color(0xFFC6FF6B), const Color(0xFF1E9E1A));
    hoja(const Offset(36, 46), 0.3, const Color(0xFF9BF23C), const Color(0xFF16801A));
    hoja(const Offset(40, 58), -0.1, const Color(0xFFB8FF8A), const Color(0xFF2AA84A));
    _pieza(c, _circ(62, 48, 7.5), const [Color(0xFFFFB0A0), Color(0xFFF0301E), Color(0xFFA81408)], prof: 3);
    _pieza(c, Path()..addOval(Rect.fromCenter(center: const Offset(62, 60), width: 17, height: 11)),
        const [Color(0xFFFFFFFF), Color(0xFFE6EEF6)], prof: 2, brillo: false);
    c.drawCircle(const Offset(62, 60), 3.6, Paint()..color = const Color(0xFFFFC21E));
    for (final (x, h) in const [(40.0, 14.0), (50.0, 20.0), (60.0, 12.0)]) {
      c.drawLine(Offset(x, 32), Offset(x, 32 - h), _trazo(_cian.withValues(alpha: 0.55), 1.6));
      c.drawCircle(Offset(x, 32 - h), 1.8, Paint()..color = _cian);
    }
  }

  /// MIS DIETAS: recetario abierto con cubiertos y destello.
  void _misDietas(Canvas c) {
    final tapa = Path()
      ..moveTo(14, 34)
      ..quadraticBezierTo(32, 26, 50, 34)
      ..quadraticBezierTo(68, 26, 86, 34)
      ..lineTo(86, 74)
      ..quadraticBezierTo(68, 66, 50, 74)
      ..quadraticBezierTo(32, 66, 14, 74)
      ..close();
    _pieza(c, tapa, const [Color(0xFFFF8FDA), Color(0xFFE0179A), Color(0xFF8A0A5E)], prof: 5, neon: _magenta);
    final izq = Path()
      ..moveTo(18, 35)
      ..quadraticBezierTo(33, 29, 48, 36)
      ..lineTo(48, 70)
      ..quadraticBezierTo(33, 64, 18, 69)
      ..close();
    final der = Path()
      ..moveTo(52, 36)
      ..quadraticBezierTo(67, 29, 82, 35)
      ..lineTo(82, 69)
      ..quadraticBezierTo(67, 64, 52, 70)
      ..close();
    _pieza(c, izq, const [Color(0xFFFFFFFF), Color(0xFFFFE3F4)], prof: 1.2, brillo: false);
    _pieza(c, der, const [Color(0xFFFFFFFF), Color(0xFFFFE3F4)], prof: 1.2, brillo: false);
    for (var i = 0; i < 3; i++) {
      final y = 44.0 + i * 8;
      c.drawLine(Offset(57, y), Offset(i.isEven ? 77 : 71, y - 1.5), _trazo(const Color(0xFFF2A6D4), 2.2));
    }
    c.drawLine(const Offset(27, 42), const Offset(27, 64), _trazo(const Color(0xFF14A05A), 2.6));
    for (final dx in [-3.5, 0.0, 3.5]) {
      c.drawLine(Offset(27 + dx, 40), Offset(27 + dx, 47), _trazo(const Color(0xFF14A05A), 1.8));
    }
    c.drawOval(Rect.fromCenter(center: const Offset(39, 45), width: 8, height: 10),
        Paint()..color = const Color(0xFFFF8A1E));
    c.drawLine(const Offset(39, 49), const Offset(39, 64), _trazo(const Color(0xFFFF8A1E), 2.6));
    final estrella = Path();
    for (var i = 0; i < 8; i++) {
      final r = i.isEven ? 9.0 : 3.0;
      final a = i * math.pi / 4 - math.pi / 2;
      final p = Offset(76 + r * math.cos(a), 20 + r * math.sin(a));
      if (i == 0) {
        estrella.moveTo(p.dx, p.dy);
      } else {
        estrella.lineTo(p.dx, p.dy);
      }
    }
    estrella.close();
    _pieza(c, estrella, const [Color(0xFFFFF7A8), Color(0xFFFFC21E)],
        prof: 1.5, neon: const Color(0xFFFFE15B), brillo: false);
  }

  /// EVOLUCIÓN: columnas isométricas crecientes y flecha de neón.
  void _evolucion(Canvas c) {
    const cols = [(20.0, 62.0), (34.0, 52.0), (48.0, 42.0), (62.0, 32.0)];
    for (final (x, top) in cols) {
      final lado = Path()
        ..moveTo(x + 10, top)
        ..lineTo(x + 14, top - 4)
        ..lineTo(x + 14, 70)
        ..lineTo(x + 10, 74)
        ..close();
      c.drawPath(lado, Paint()..color = const Color(0xFF064A46));
      final techo = Path()
        ..moveTo(x, top)
        ..lineTo(x + 4, top - 4)
        ..lineTo(x + 14, top - 4)
        ..lineTo(x + 10, top)
        ..close();
      c.drawPath(techo, Paint()..color = const Color(0xFFB8FFF4));
      _pieza(c, _rr(x, top, 10, 74 - top, 0.5), const [Color(0xFF9CFFF0), Color(0xFF16C8B4), Color(0xFF07605C)],
          prof: 0, neon: const Color(0xFF2EE6D0));
    }
    final flecha = Path()
      ..moveTo(16, 56)
      ..lineTo(36, 40)
      ..lineTo(48, 48)
      ..lineTo(72, 24);
    c.drawPath(flecha.shift(const Offset(0, 3)), _trazo(const Color(0xAA000814), 7));
    c.drawPath(flecha, _trazo(const Color(0xFFFFB02E), 7)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    c.drawPath(flecha, _trazo(const Color(0xFFFFB02E), 5.5));
    c.drawPath(flecha, _trazo(const Color(0xFFFFF0C2), 1.8));
    final punta = Path()
      ..moveTo(82, 14)
      ..lineTo(79, 33)
      ..lineTo(63, 17)
      ..close();
    _pieza(c, punta, const [Color(0xFFFFF0C2), Color(0xFFFF8A00)], prof: 2.5, neon: const Color(0xFFFFB02E));
  }

  /// LISTA DE LA COMPRA: carrito con productos frescos.
  void _compra(Canvas c) {
    _pieza(c, _circ(40, 46, 9), const [Color(0xFFFFB0A0), Color(0xFFE5143C)], prof: 2.5);
    _pieza(c, _circ(56, 44, 9), const [Color(0xFFD8FF8A), Color(0xFF1E9E1A)], prof: 2.5);
    final cesta = Path()
      ..moveTo(24, 50)
      ..lineTo(80, 50)
      ..lineTo(73, 70)
      ..lineTo(31, 70)
      ..close();
    _pieza(c, cesta, const [Color(0xFF8FD0FF), Color(0xFF1E6EF0), Color(0xFF0A2E9E)], prof: 4, neon: _cian);
    for (var x = 38.0; x < 74; x += 9) {
      c.drawLine(Offset(x, 54), Offset(x - 1, 66), _trazo(Colors.white.withValues(alpha: 0.6), 1.8));
    }
    c.drawPath(
        Path()
          ..moveTo(14, 38)
          ..lineTo(23, 38)
          ..lineTo(31, 70),
        _trazo(const Color(0xFFDCE6F2), 3.4));
    for (final x in [36.0, 68.0]) {
      _pieza(c, _circ(x, 78, 5), const [Color(0xFFFFFFFF), Color(0xFF7A8CA8)], prof: 2, neon: _cian);
    }
  }

  /// INICIO: casa-núcleo con tejado bio y puerta de energía.
  void _inicio(Canvas c) {
    final casa = Path()
      ..moveTo(50, 16)
      ..lineTo(82, 44)
      ..lineTo(74, 44)
      ..lineTo(74, 74)
      ..lineTo(26, 74)
      ..lineTo(26, 44)
      ..lineTo(18, 44)
      ..close();
    _pieza(c, casa, const [Color(0xFFB8FBFF), Color(0xFF2A8BFF), Color(0xFF0E3478)], prof: 6, neon: _cian);
    c.drawPath(
        Path()
          ..moveTo(18, 44)
          ..lineTo(50, 16)
          ..lineTo(82, 44),
        _trazo(_bio, 2.4));
    final puerta = _rr(43, 54, 14, 20, 3);
    c.drawPath(
        puerta,
        Paint()
          ..color = const Color(0xFFFFB02E)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    _pieza(c, puerta, const [Color(0xFFFFF0C2), Color(0xFFFFB02E)], prof: 0, brillo: false);
    _pieza(c, _rr(31, 50, 8, 8, 1.5), const [Color(0xFFE6FDFF), Color(0xFF3FF4FF)], prof: 1, brillo: false);
    _pieza(c, _rr(61, 50, 8, 8, 1.5), const [Color(0xFFE6FDFF), Color(0xFF3FF4FF)], prof: 1, brillo: false);
  }

  @override
  bool shouldRepaint(covariant PintorIconoBarra o) => o.carpeta != carpeta || o.activo != activo;
}

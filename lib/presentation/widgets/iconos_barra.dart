import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Iconos de la barra inferior (incluido INICIO): los de la imagen de
/// referencia del usuario (assets/barra_iconos). Debajo, la versión
/// vectorial 2.5D de respaldo con el mismo diseño, en estilo ilustrado
/// de fantasía científica bio-digital en 2.5D: cada tema (el título de su
/// carpeta) se dibuja como un objeto con volumen sobre un islote flotante de
/// musgo y cristal con raíces luminosas y esporas. SIN recuadro ni placa: el
/// color de la carpeta solo aparece al pulsar (halo de luz detrás del icono).
/// Vectorial: idéntico en cualquier móvil o tableta y sin imágenes.
class IconoBarraColor extends StatelessWidget {
  const IconoBarraColor({
    super.key,
    required this.carpeta,
    required this.tamano,
    this.activo = false,
  });

  final Carpeta carpeta;
  final double tamano;
  final bool activo;

  /// Icono de la imagen de referencia del usuario (recortado con su pedestal,
  /// 288 px WebP con fondo transparente; herramientas/referencia/recortar_barra.py).
  static String recurso3d(Carpeta c) => 'assets/barra_iconos/${c.name}.webp';

  @override
  Widget build(BuildContext context) {
    final px = (tamano * MediaQuery.devicePixelRatioOf(context)).round().clamp(
          32,
          288,
        );
    return SizedBox.square(
      dimension: tamano,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Halo del color de la carpeta solo en el acceso pulsado (sin bordes).
          if (activo) CustomPaint(painter: _PintorAura(_colorDe(carpeta))),
          Image.asset(
            recurso3d(carpeta),
            key: Key('icono3d_${carpeta.name}'),
            fit: BoxFit.contain,
            cacheWidth: px,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            // Si faltara el render, se dibuja la versión vectorial 2.5D.
            errorBuilder: (c, e, s) =>
                CustomPaint(painter: PintorIconoBarra(carpeta)),
          ),
        ],
      ),
    );
  }

  static Color _colorDe(Carpeta c) =>
      c == Carpeta.inicio ? const Color(0xFF3FD8FF) : c.colorClaro;
}

class _PintorAura extends CustomPainter {
  _PintorAura(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromCenter(
      center: s.center(Offset.zero),
      width: s.width * 1.12,
      height: s.height * 1.04,
    );
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.95),
            color.withValues(alpha: 0.45),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant _PintorAura o) => o.color != color;
}

class PintorIconoBarra extends CustomPainter {
  PintorIconoBarra(this.carpeta, {this.activo = false});

  final Carpeta carpeta;
  final bool activo;

  static const _bio = Color(0xFF7CFFB2);
  static const _cian = Color(0xFF5CF2FF);
  static const _oro = Color(0xFFFFD36B);

  Color get _color =>
      carpeta == Carpeta.inicio ? const Color(0xFF3FD8FF) : carpeta.colorClaro;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * k) / 2, (size.height - 100 * k) / 2);
    canvas.scale(k);
    if (activo) _aura(canvas);
    _islote(canvas);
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
    _esporas(canvas);
    canvas.restore();
  }

  // ------------------------------------------------------------ comunes

  /// Halo del color de la carpeta (solo en el acceso pulsado). Sin bordes.
  void _aura(Canvas c) {
    const r = Rect.fromLTWH(-6, -4, 112, 104);
    c.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _color.withValues(alpha: 0.95),
            _color.withValues(alpha: 0.45),
            _color.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(r),
    );
  }

  /// Islote flotante 2.5D: cara de musgo, canto de cristal y raíces de luz.
  void _islote(Canvas c) {
    const sup = Rect.fromLTWH(14, 76, 72, 14);
    // Sombra flotante.
    c.drawOval(
      const Rect.fromLTWH(24, 94, 52, 5),
      Paint()
        ..color = const Color(0x66000814)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    // Cuerpo de cristal/roca (cono invertido).
    final cuerpo = Path()
      ..moveTo(14, 83)
      ..quadraticBezierTo(30, 99, 50, 97)
      ..quadraticBezierTo(70, 99, 86, 83)
      ..close();
    c.drawPath(
      cuerpo,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A4B6E), Color(0xFF0A1F3A)],
        ).createShader(const Rect.fromLTWH(14, 83, 72, 16)),
    );
    // Vetas de cristal.
    c.drawLine(
      const Offset(40, 86),
      const Offset(44, 95),
      _trazo(_cian.withValues(alpha: 0.7), 1.2),
    );
    c.drawLine(
      const Offset(60, 86),
      const Offset(57, 94),
      _trazo(_cian.withValues(alpha: 0.5), 1.0),
    );
    // Raíces luminosas colgando.
    for (final (x, l) in const [(32.0, 6.0), (50.0, 9.0), (66.0, 5.0)]) {
      c.drawLine(
        Offset(x, 92),
        Offset(x + 1, 92 + l),
        _trazo(_bio.withValues(alpha: 0.8), 1.3),
      );
      c.drawCircle(Offset(x + 1, 92 + l), 1.4, Paint()..color = _bio);
    }
    // Cara superior de musgo.
    c.drawOval(
      sup,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.5),
          colors: [Color(0xFFB6FF7A), Color(0xFF2FB15A), Color(0xFF136E3A)],
        ).createShader(sup),
    );
    c.drawOval(
      sup,
      _trazo(activo ? _color : _bio.withValues(alpha: 0.7), activo ? 1.6 : 1.0),
    );
    // Briznas de hierba.
    for (final x in const [19.0, 24.0, 77.0, 82.0]) {
      c.drawLine(
        Offset(x, 83),
        Offset(x + 1.5, 78),
        _trazo(const Color(0xFF9CFF6B), 1.2),
      );
    }
  }

  /// Esporas/partículas de luz flotando.
  void _esporas(Canvas c) {
    for (final (x, y, r) in const [
      (12.0, 30.0, 1.6),
      (88.0, 22.0, 1.8),
      (90.0, 58.0, 1.3),
      (10.0, 62.0, 1.2),
    ]) {
      c.drawCircle(
        Offset(x, y),
        r * 2.2,
        Paint()
          ..color = _cian.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      c.drawCircle(Offset(x, y), r, Paint()..color = Colors.white);
    }
  }

  static Paint _trazo(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  /// Pieza ilustrada 2.5D: costado extruido, cara con degradado, brillo de
  /// volumen, contorno de tinta suave y halo luminoso opcional.
  static void _pieza(
    Canvas c,
    Path p,
    List<Color> cara, {
    double prof = 3,
    Color? neon,
    bool brillo = true,
    Color? tinta,
  }) {
    final b = p.getBounds();
    if (neon != null) {
      c.drawPath(
        p,
        Paint()
          ..color = neon.withValues(alpha: 0.7)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    final lado = Color.lerp(cara.last, const Color(0xFF020A1C), 0.5)!;
    for (var d = prof; d > 0; d -= 0.75) {
      c.drawPath(p.shift(Offset(0, d)), Paint()..color = lado);
    }
    c.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cara,
        ).createShader(b),
    );
    if (brillo) {
      c.save();
      c.clipPath(p);
      c.drawOval(
        Rect.fromLTWH(
          b.left + b.width * 0.08,
          b.top + b.height * 0.04,
          b.width * 0.55,
          b.height * 0.35,
        ),
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(b),
      );
      c.restore();
    }
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color =
            tinta ?? Color.lerp(cara.last, const Color(0xFF020A1C), 0.35)!,
    );
  }

  static Path _circ(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  static Path _rr(double l, double t, double w, double h, double r) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)),
    );

  static void _hoja(
    Canvas c,
    Offset o,
    double ang,
    double t,
    Color a,
    Color b,
  ) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(ang);
    final p = Path()
      ..moveTo(0, 0)
      ..cubicTo(t * 0.25, -t * 0.45, t * 0.8, -t * 0.45, t, 0)
      ..cubicTo(t * 0.8, t * 0.35, t * 0.25, t * 0.35, 0, 0)
      ..close();
    _pieza(c, p, [a, b], prof: 1.5, neon: _bio.withValues(alpha: 0.6));
    c.drawLine(
      Offset(t * 0.08, 0),
      Offset(t * 0.9, 0),
      _trazo(Color.lerp(b, Colors.black, 0.3)!, 0.9),
    );
    c.restore();
  }

  // ------------------------------------------------------------ temas

  /// PERFIL NUTRICIONAL: figura holográfica viva con hélice de ADN y orbes.
  void _perfil(Canvas c) {
    // Hélice de ADN detrás.
    for (var i = 0; i < 9; i++) {
      final y = 16.0 + i * 7;
      final dx = math.sin(i * 0.8) * 9;
      c.drawLine(
        Offset(66 - dx, y),
        Offset(66 + dx, y),
        _trazo(_cian.withValues(alpha: 0.6), 1.2),
      );
      c.drawCircle(
        Offset(66 - dx, y),
        2,
        Paint()..color = const Color(0xFFFF7AD9),
      );
      c.drawCircle(Offset(66 + dx, y), 2, Paint()..color = _bio);
    }
    final cuerpo = Path()
      ..moveTo(24, 80)
      ..cubicTo(24, 58, 32, 50, 42, 50)
      ..cubicTo(52, 50, 60, 58, 60, 80)
      ..close();
    _pieza(
        c,
        cuerpo,
        const [
          Color(0xFFC8FBFF),
          Color(0xFF38B8F2),
          Color(0xFF1050B8),
        ],
        neon: _cian);
    // Venas bio-digitales en el torso.
    c.drawPath(
      Path()
        ..moveTo(42, 56)
        ..lineTo(42, 76)
        ..moveTo(42, 63)
        ..lineTo(34, 70)
        ..moveTo(42, 66)
        ..lineTo(50, 72),
      _trazo(_bio, 1.4),
    );
    c.drawCircle(
      const Offset(42, 60),
      3,
      Paint()..color = const Color(0xFFFF6FA8),
    );
    _pieza(
        c,
        _circ(42, 36, 11),
        const [
          Color(0xFFF0FEFF),
          Color(0xFF6AD8FF),
          Color(0xFF1666D0),
        ],
        neon: _cian);
    // Brote en la cabeza (bio).
    _hoja(
      c,
      const Offset(43, 26),
      -1.2,
      10,
      const Color(0xFFC6FF8A),
      const Color(0xFF22B04A),
    );
    // Orbe de datos.
    _pieza(
      c,
      _circ(22, 40, 5),
      const [Color(0xFFFFF4B8), Color(0xFFFFB02E)],
      prof: 1.5,
      neon: _oro,
    );
  }

  /// INFORMES CLÍNICOS: tablilla-pergamino holográfica con latido y corazón
  /// de cristal.
  void _informes(Canvas c) {
    final pergamino = Path()
      ..moveTo(24, 22)
      ..quadraticBezierTo(44, 16, 66, 22)
      ..lineTo(66, 74)
      ..quadraticBezierTo(44, 80, 24, 74)
      ..close();
    _pieza(
        c,
        pergamino,
        const [
          Color(0xFFFFFDF2),
          Color(0xFFEDE3FF),
          Color(0xFFB9A2F0),
        ],
        neon: const Color(0xFFB98CFF));
    // Rollos superior e inferior.
    _pieza(
        c,
        _rr(20, 17, 50, 7, 3.5),
        const [
          Color(0xFFE6C8FF),
          Color(0xFF7B3CE0),
        ],
        prof: 2);
    _pieza(
        c,
        _rr(20, 72, 50, 7, 3.5),
        const [
          Color(0xFFE6C8FF),
          Color(0xFF7B3CE0),
        ],
        prof: 2);
    final ecg = Path()
      ..moveTo(28, 44)
      ..lineTo(35, 44)
      ..lineTo(38, 35)
      ..lineTo(42, 54)
      ..lineTo(46, 40)
      ..lineTo(49, 44)
      ..lineTo(62, 44);
    c.drawPath(
      ecg,
      _trazo(const Color(0xFFFF3D7F), 3.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    c.drawPath(ecg, _trazo(const Color(0xFFFF3D7F), 2.2));
    for (var i = 0; i < 2; i++) {
      c.drawLine(
        Offset(30, 58.0 + i * 6),
        Offset(i == 0 ? 58 : 50, 58.0 + i * 6),
        _trazo(const Color(0xFF9C86D8), 1.8),
      );
    }
    // Corazón de cristal flotando.
    final corazon = Path()
      ..moveTo(72, 70)
      ..cubicTo(56, 60, 60, 46, 72, 52)
      ..cubicTo(84, 46, 88, 60, 72, 70)
      ..close();
    _pieza(
        c,
        corazon,
        const [
          Color(0xFFFFC2D6),
          Color(0xFFFF3D6B),
          Color(0xFFA0103A),
        ],
        neon: const Color(0xFFFF3D7F));
  }

  /// SUPLEMENTACIÓN: matraz alquímico con elixir luminoso, cápsulas que
  /// flotan y brote en el tapón.
  void _suplementacion(Canvas c) {
    final matraz = Path()
      ..moveTo(42, 22)
      ..lineTo(58, 22)
      ..lineTo(58, 40)
      ..quadraticBezierTo(76, 52, 72, 68)
      ..quadraticBezierTo(68, 82, 50, 82)
      ..quadraticBezierTo(32, 82, 28, 68)
      ..quadraticBezierTo(24, 52, 42, 40)
      ..close();
    _pieza(
      c,
      matraz,
      const [Color(0xFFE8FBFF), Color(0xFF9ADCF0), Color(0xFF3C8CB0)],
      prof: 2.5,
      neon: _cian,
    );
    // Elixir.
    final elixir = Path()
      ..moveTo(29, 62)
      ..quadraticBezierTo(50, 56, 71, 62)
      ..quadraticBezierTo(70, 80, 50, 80)
      ..quadraticBezierTo(30, 80, 29, 62)
      ..close();
    c.drawPath(
      elixir,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE07A), Color(0xFFFF8A1E), Color(0xFFD0400A)],
        ).createShader(const Rect.fromLTWH(29, 56, 42, 24)),
    );
    for (final (x, y, r) in const [
      (40.0, 70.0, 2.4),
      (52.0, 66.0, 1.8),
      (60.0, 73.0, 2.0),
    ]) {
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.75),
      );
    }
    // Tapón de corcho y brote.
    _pieza(
        c,
        _rr(40, 15, 20, 9, 2.5),
        const [
          Color(0xFFE8B98A),
          Color(0xFF8A5530),
        ],
        prof: 2);
    _hoja(
      c,
      const Offset(50, 15),
      -1.9,
      12,
      const Color(0xFFC6FF8A),
      const Color(0xFF22B04A),
    );
    _hoja(
      c,
      const Offset(51, 15),
      -0.7,
      10,
      const Color(0xFFB8FF8A),
      const Color(0xFF2AA84A),
    );
    // Cápsulas flotando.
    void capsula(Offset o, double ang) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(ang);
      _pieza(
        c,
        Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(-8, -4, 8, 8),
              topLeft: const Radius.circular(4),
              bottomLeft: const Radius.circular(4),
            ),
          ),
        const [Color(0xFFFF8A7A), Color(0xFFD0201A)],
        prof: 1.5,
      );
      _pieza(
        c,
        Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(0, -4, 8, 8),
              topRight: const Radius.circular(4),
              bottomRight: const Radius.circular(4),
            ),
          ),
        const [Color(0xFFFFFFFF), Color(0xFFC8D6E8)],
        prof: 1.5,
      );
      c.restore();
    }

    capsula(const Offset(20, 40), -0.6);
    capsula(const Offset(82, 36), 0.7);
  }

  /// DIETA ACTUAL: cuenco de cerámica con ensalada viva y vapor de luz.
  void _dieta(Canvas c) {
    // Hojas de ensalada sobresaliendo.
    _hoja(
      c,
      const Offset(30, 52),
      -0.9,
      18,
      const Color(0xFFC6FF6B),
      const Color(0xFF1E9E1A),
    );
    _hoja(
      c,
      const Offset(46, 50),
      -1.6,
      16,
      const Color(0xFF9BF23C),
      const Color(0xFF16801A),
    );
    _hoja(
      c,
      const Offset(56, 54),
      -2.4,
      18,
      const Color(0xFFB8FF8A),
      const Color(0xFF2AA84A),
    );
    _pieza(
        c,
        _circ(62, 48, 6.5),
        const [
          Color(0xFFFFB0A0),
          Color(0xFFF0301E),
          Color(0xFFA81408),
        ],
        prof: 2);
    _pieza(
        c,
        _circ(38, 46, 5),
        const [
          Color(0xFFFFF2A8),
          Color(0xFFFFB000),
        ],
        prof: 2);
    // Cuenco.
    final cuenco = Path()
      ..moveTo(20, 56)
      ..lineTo(80, 56)
      ..quadraticBezierTo(78, 80, 50, 80)
      ..quadraticBezierTo(22, 80, 20, 56)
      ..close();
    _pieza(
        c,
        cuenco,
        const [
          Color(0xFFFFFFFF),
          Color(0xFF9FE8D8),
          Color(0xFF2A9C8A),
        ],
        neon: _bio);
    c.drawOval(
      const Rect.fromLTWH(20, 52, 60, 8),
      Paint()..color = const Color(0xFF1E7A3A),
    );
    c.drawOval(
      const Rect.fromLTWH(20, 52, 60, 8),
      _trazo(const Color(0xFFE6FFF6), 1.6),
    );
    // Grabado bio en el cuenco.
    c.drawPath(
      Path()
        ..moveTo(32, 68)
        ..quadraticBezierTo(50, 74, 68, 68),
      _trazo(_bio, 1.4),
    );
    // Vapor de luz.
    for (final x in const [40.0, 52.0, 62.0]) {
      c.drawPath(
        Path()
          ..moveTo(x, 40)
          ..quadraticBezierTo(x - 4, 32, x, 26)
          ..quadraticBezierTo(x + 4, 20, x, 14),
        _trazo(_cian.withValues(alpha: 0.6), 1.6),
      );
    }
  }

  /// MIS DIETAS: libro de recetas encantado, abierto, con runas de cubiertos.
  void _misDietas(Canvas c) {
    final tapa = Path()
      ..moveTo(14, 54)
      ..quadraticBezierTo(32, 46, 50, 54)
      ..quadraticBezierTo(68, 46, 86, 54)
      ..lineTo(86, 78)
      ..quadraticBezierTo(68, 70, 50, 80)
      ..quadraticBezierTo(32, 70, 14, 78)
      ..close();
    _pieza(
      c,
      tapa,
      const [Color(0xFFFF9EE0), Color(0xFFD0178E), Color(0xFF6E0A4C)],
      prof: 4,
      neon: const Color(0xFFFF6FD8),
    );
    final izq = Path()
      ..moveTo(17, 54)
      ..quadraticBezierTo(33, 48, 48, 55)
      ..lineTo(48, 76)
      ..quadraticBezierTo(33, 69, 17, 74)
      ..close();
    final der = Path()
      ..moveTo(52, 55)
      ..quadraticBezierTo(67, 48, 83, 54)
      ..lineTo(83, 74)
      ..quadraticBezierTo(67, 69, 52, 76)
      ..close();
    _pieza(
      c,
      izq,
      const [Color(0xFFFFFDF2), Color(0xFFFFE8F4)],
      prof: 1,
      brillo: false,
    );
    _pieza(
      c,
      der,
      const [Color(0xFFFFFDF2), Color(0xFFFFE8F4)],
      prof: 1,
      brillo: false,
    );
    for (var i = 0; i < 3; i++) {
      c.drawLine(
        Offset(56, 60.0 + i * 5),
        Offset(i.isEven ? 78 : 72, 59.0 + i * 5),
        _trazo(const Color(0xFFE79AC8), 1.6),
      );
    }
    c.drawLine(
      const Offset(24, 60),
      const Offset(42, 66),
      _trazo(const Color(0xFFE79AC8), 1.6),
    );
    // Magia saliendo del libro: tenedor y cuchara flotando con estela.
    c.drawPath(
      Path()
        ..moveTo(50, 52)
        ..quadraticBezierTo(36, 40, 34, 22)
        ..moveTo(50, 52)
        ..quadraticBezierTo(64, 40, 66, 22),
      _trazo(_oro.withValues(alpha: 0.7), 1.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    c.save();
    c.translate(34, 30);
    c.rotate(-0.35);
    _pieza(
      c,
      _rr(-1.5, -4, 3, 20, 1.5),
      const [Color(0xFFE8FFF2), Color(0xFF2AA84A)],
      prof: 1.5,
      neon: _bio,
    );
    for (final dx in [-3.5, 0.0, 3.5]) {
      _pieza(
          c,
          _rr(dx - 1, -12, 2, 9, 1),
          const [
            Color(0xFFE8FFF2),
            Color(0xFF2AA84A),
          ],
          prof: 1);
    }
    c.restore();
    c.save();
    c.translate(66, 30);
    c.rotate(0.35);
    _pieza(
      c,
      Path()
        ..addOval(
          Rect.fromCenter(center: const Offset(0, -6), width: 9, height: 12),
        ),
      const [Color(0xFFFFE6B8), Color(0xFFFF8A1E)],
      prof: 1.5,
      neon: _oro,
    );
    _pieza(
        c,
        _rr(-1.5, 0, 3, 16, 1.5),
        const [
          Color(0xFFFFE6B8),
          Color(0xFFFF8A1E),
        ],
        prof: 1.5);
    c.restore();
    // Destello.
    final estrella = Path();
    for (var i = 0; i < 8; i++) {
      final r = i.isEven ? 6.0 : 2.0;
      final a = i * math.pi / 4 - math.pi / 2;
      final p = Offset(50 + r * math.cos(a), 18 + r * math.sin(a));
      if (i == 0) {
        estrella.moveTo(p.dx, p.dy);
      } else {
        estrella.lineTo(p.dx, p.dy);
      }
    }
    estrella.close();
    c.drawPath(estrella, Paint()..color = _oro);
  }

  /// EVOLUCIÓN Y PROGRESO: cristales que crecen en escalera, enredadera que
  /// trepa y hoja-flecha que apunta hacia arriba.
  void _evolucion(Canvas c) {
    const cristales = [(22.0, 64.0), (36.0, 54.0), (50.0, 42.0), (64.0, 30.0)];
    for (final (x, top) in cristales) {
      final p = Path()
        ..moveTo(x, 80)
        ..lineTo(x, top + 6)
        ..lineTo(x + 6, top)
        ..lineTo(x + 12, top + 6)
        ..lineTo(x + 12, 80)
        ..close();
      _pieza(
        c,
        p,
        const [Color(0xFFD6FFFA), Color(0xFF2EE6D0), Color(0xFF087A70)],
        prof: 0,
        neon: const Color(0xFF2EE6D0),
      );
      c.drawLine(
        Offset(x + 6, top + 1),
        Offset(x + 6, 79),
        _trazo(Colors.white.withValues(alpha: 0.5), 1),
      );
    }
    // Enredadera que trepa por los cristales.
    final vid = Path()
      ..moveTo(18, 78)
      ..cubicTo(30, 70, 32, 60, 42, 56)
      ..cubicTo(52, 52, 54, 42, 62, 36)
      ..lineTo(76, 22);
    c.drawPath(vid, _trazo(const Color(0xFF0E5A2A), 4));
    c.drawPath(vid, _trazo(const Color(0xFF6CFF8A), 2.2));
    _hoja(
      c,
      const Offset(30, 68),
      -2.2,
      9,
      const Color(0xFFC6FF8A),
      const Color(0xFF22B04A),
    );
    _hoja(
      c,
      const Offset(50, 50),
      -0.4,
      9,
      const Color(0xFFC6FF8A),
      const Color(0xFF22B04A),
    );
    // Hoja-flecha dorada.
    final punta = Path()
      ..moveTo(84, 12)
      ..quadraticBezierTo(84, 26, 80, 32)
      ..lineTo(64, 16)
      ..quadraticBezierTo(70, 12, 84, 12)
      ..close();
    _pieza(
      c,
      punta,
      const [Color(0xFFFFF4C2), Color(0xFFFFB02E), Color(0xFFC06A00)],
      prof: 2,
      neon: _oro,
    );
  }

  /// LISTA DE LA COMPRA: cesta tejida con frutas y verduras luminosas.
  void _compra(Canvas c) {
    _pieza(
        c,
        _circ(38, 50, 9),
        const [
          Color(0xFFFFB0A0),
          Color(0xFFE5143C),
        ],
        prof: 2);
    _pieza(
        c,
        _circ(58, 48, 10),
        const [
          Color(0xFFD8FF8A),
          Color(0xFF1E9E1A),
        ],
        prof: 2);
    _hoja(
      c,
      const Offset(48, 42),
      -1.4,
      14,
      const Color(0xFFC6FF8A),
      const Color(0xFF22B04A),
    );
    final cesta = Path()
      ..moveTo(20, 56)
      ..lineTo(80, 56)
      ..lineTo(72, 80)
      ..lineTo(28, 80)
      ..close();
    _pieza(
        c,
        cesta,
        const [
          Color(0xFFFFE0A8),
          Color(0xFFD08A3A),
          Color(0xFF7A4A1A),
        ],
        neon: _oro);
    for (var y = 62.0; y < 80; y += 6) {
      c.drawLine(
        Offset(24, y),
        Offset(76, y),
        _trazo(const Color(0xFF7A4A1A), 1.2),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(26, 56)
        ..quadraticBezierTo(50, 22, 74, 56),
      _trazo(const Color(0xFF9A6A2A), 3),
    );
  }

  /// INICIO: casa-cúpula de cristal con tejado vivo y puerta de luz.
  void _inicio(Canvas c) {
    final cupula = Path()
      ..moveTo(22, 80)
      ..lineTo(22, 52)
      ..quadraticBezierTo(22, 22, 50, 20)
      ..quadraticBezierTo(78, 22, 78, 52)
      ..lineTo(78, 80)
      ..close();
    _pieza(
        c,
        cupula,
        const [
          Color(0xFFE6FCFF),
          Color(0xFF6AC8F0),
          Color(0xFF1A5AA8),
        ],
        neon: _cian);
    // Nervios geodésicos.
    c.drawPath(
      Path()
        ..moveTo(50, 20)
        ..lineTo(50, 52)
        ..moveTo(28, 38)
        ..lineTo(72, 38)
        ..moveTo(23, 54)
        ..lineTo(77, 54),
      _trazo(Colors.white.withValues(alpha: 0.55), 1.2),
    );
    // Tejado vivo: hojas sobre la cúpula.
    _hoja(
      c,
      const Offset(50, 22),
      -2.6,
      14,
      const Color(0xFFC6FF8A),
      const Color(0xFF22B04A),
    );
    _hoja(
      c,
      const Offset(50, 22),
      -0.5,
      14,
      const Color(0xFFB8FF8A),
      const Color(0xFF2AA84A),
    );
    // Puerta de luz.
    final puerta = Path()
      ..moveTo(42, 80)
      ..lineTo(42, 66)
      ..quadraticBezierTo(50, 56, 58, 66)
      ..lineTo(58, 80)
      ..close();
    c.drawPath(
      puerta,
      Paint()
        ..color = _oro
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    _pieza(
      c,
      puerta,
      const [Color(0xFFFFF6D0), Color(0xFFFFB02E)],
      prof: 0,
      brillo: false,
    );
    // Ventanas redondas.
    _pieza(
      c,
      _circ(32, 64, 4),
      const [Color(0xFFFFF6D0), Color(0xFFFFC94A)],
      prof: 0,
      brillo: false,
    );
    _pieza(
      c,
      _circ(68, 64, 4),
      const [Color(0xFFFFF6D0), Color(0xFFFFC94A)],
      prof: 0,
      brillo: false,
    );
  }

  @override
  bool shouldRepaint(covariant PintorIconoBarra o) =>
      o.carpeta != carpeta || o.activo != activo;
}

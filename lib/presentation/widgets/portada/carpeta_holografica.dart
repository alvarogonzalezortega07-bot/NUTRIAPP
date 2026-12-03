import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../tema/carpetas.dart';
import '../estilo.dart';

/// Colores de cristal y neón de cada carpeta, medidos sobre el diseño de
/// referencia (EVOLUCIÓN en coral, propio).
class ColoresCarpeta {
  const ColoresCarpeta(this.neon, this.arriba, this.abajo);
  final Color neon;
  final Color arriba;
  final Color abajo;

  static ColoresCarpeta de(Carpeta c) => switch (c) {
        Carpeta.perfil => const ColoresCarpeta(Color(0xFF3FE6FF), Color(0xFF0E6AA6), Color(0xFF032447)),
        Carpeta.informes => const ColoresCarpeta(Color(0xFFD78BFF), Color(0xFF8E36E6), Color(0xFF34087A)),
        Carpeta.suplementacion => const ColoresCarpeta(Color(0xFFFFD45A), Color(0xFFF5A51E), Color(0xFFA85200)),
        Carpeta.dietaActual => const ColoresCarpeta(Color(0xFFCBFF4D), Color(0xFF7FE021), Color(0xFF268E06)),
        Carpeta.misDietas => const ColoresCarpeta(Color(0xFFFF8FE6), Color(0xFFE8299F), Color(0xFF8E0045)),
        Carpeta.compra => const ColoresCarpeta(Color(0xFF66D4FF), Color(0xFF2283EA), Color(0xFF07399A)),
        Carpeta.evolucion => const ColoresCarpeta(Color(0xFFFF9479), Color(0xFFE44A30), Color(0xFF861A10)),
        Carpeta.inicio => const ColoresCarpeta(Color(0xFF3FE0FF), Color(0xFF1C74D8), Color(0xFF062C66)),
      };
}

/// Carpeta holográfica de la portada, dibujada con Flutter (nítida a
/// cualquier tamaño): pestaña, panel de cristal, borde de neón y
/// resplandor. Dentro, la ilustración en alta resolución (sin deformar) y el
/// rótulo como texto real.
class CarpetaHolografica extends StatelessWidget {
  const CarpetaHolografica({
    super.key,
    required this.carpeta,
    required this.alPulsar,
    required this.texto,
    required this.tamRotulo,
    this.pestanaIzquierda = false,
  });

  final Carpeta carpeta;
  final VoidCallback alPulsar;
  final bool pestanaIzquierda;

  /// Rótulo (con sus saltos de línea) y tamaño de letra: el mismo para todas
  /// las carpetas de la portada (lo calcula [tamanoComun]).
  final String texto;
  final double tamRotulo;

  static String imagenDe(Carpeta c) => 'assets/portada/ilu_${c.name}.png';

  /// Estilo único de los rótulos de la portada.
  static TextStyle estiloRotulo(double tam) => TextStyle(
        fontFamily: 'Montserrat',
        fontWeight: FontWeight.w900,
        fontSize: tam,
        height: 1.04,
        letterSpacing: 0.1,
      );

  /// Zona interior útil (dentro del panel de cristal) de una carpeta.
  static Rect interiorDe(Size s, {bool pestanaIzquierda = false}) {
    final g = _Geometria(s, pestanaIzquierda);
    final pad = math.max(4.0, math.min(s.width, g.panel.height) * 0.07);
    return g.panel.deflate(pad);
  }

  /// Mayor tamaño de letra con el que [texto] cabe en la carpeta [s] dejando
  /// al menos el 62 % del alto interior para la ilustración.
  static double tamanoQueCabe(String texto, Size s, {bool pestanaIzquierda = false}) {
    final i = interiorDe(s, pestanaIzquierda: pestanaIzquierda);
    final tp = TextPainter(
      text: TextSpan(text: texto, style: estiloRotulo(100)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final porAncho = i.width * 0.98 / (tp.width / 100);
    final porAlto = i.height * 0.38 / (tp.height / 100);
    tp.dispose();
    return math.min(porAncho, porAlto);
  }

  /// Tamaño común para todas las carpetas (el que permite que quepa el
  /// rótulo más exigente), entre 9 y 30.
  static double tamanoComun(Map<Carpeta, (String, Size, bool)> carpetas) {
    var t = 30.0;
    for (final e in carpetas.values) {
      t = math.min(t, tamanoQueCabe(e.$1, e.$2, pestanaIzquierda: e.$3));
    }
    return t.clamp(9.0, 30.0);
  }

  @override
  Widget build(BuildContext context) {
    final col = ColoresCarpeta.de(carpeta);
    return LayoutBuilder(builder: (context, r) {
      final w = r.maxWidth, h = r.maxHeight;
      final g = _Geometria(Size(w, h), pestanaIzquierda);
      final interior = interiorDe(Size(w, h), pestanaIzquierda: pestanaIzquierda);
      final lineas = texto.split('\n').length;
      final altoRotulo = math.min(tamRotulo * 1.04 * lineas + 4, interior.height * 0.40);
      return Semantics(
        button: true,
        label: carpeta.titulo,
        onTap: alPulsar,
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _PintorCarpeta(g, col, estiloActual.resplandor, estiloActual.intensidad)),
            ),
          ),
          // Ilustración completa, ajustada (contain) a todo el espacio sobre
          // el rótulo; el rótulo, centrado en la zona inferior.
          Positioned.fromRect(
            rect: interior,
            child: Column(children: [
              Expanded(child: Center(child: _ilustracion())),
              const SizedBox(height: 2),
              SizedBox(
                height: altoRotulo,
                width: interior.width,
                child: Align(alignment: Alignment.bottomCenter, child: _Rotulo(texto, col, tamRotulo)),
              ),
            ]),
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: Key('portada_${carpeta.name}'),
                onTap: alPulsar,
                customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(g.radio)),
                splashColor: col.neon.withValues(alpha: 0.30),
                highlightColor: Colors.white10,
              ),
            ),
          ),
        ]),
      );
    });
  }

  Widget _ilustracion() => Image.asset(
        imagenDe(carpeta),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        errorBuilder: (context, error, pila) => FittedBox(child: Icon(carpeta.icono, color: Colors.white)),
      );
}

/// Rótulo de la carpeta: letra Montserrat gruesa, blanca, con contorno
/// oscuro y brillo del color de la carpeta (como en el diseño).
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto, this.col, this.tam);
  final String texto;
  final ColoresCarpeta col;
  final double tam;

  @override
  Widget build(BuildContext context) {
    final estilo = CarpetaHolografica.estiloRotulo(tam);
    return MediaQuery.withNoTextScaling(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Stack(children: [
          Text(texto,
              textAlign: TextAlign.center,
              style: estilo.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = math.max(1.6, tam * 0.13)
                    ..strokeJoin = StrokeJoin.round
                    ..color = const Color(0xE6061430))),
          Text(texto,
              textAlign: TextAlign.center,
              style: estilo.copyWith(color: Colors.white, shadows: [
                Shadow(color: col.neon.withValues(alpha: 0.55), blurRadius: tam * 0.45),
                Shadow(color: const Color(0x99000814), offset: Offset(0, tam * 0.06), blurRadius: tam * 0.1),
              ])),
        ]),
      ),
    );
  }
}

/// Forma de la carpeta: parte trasera con pestaña y panel delantero.
class _Geometria {
  _Geometria(this.s, this.izquierda) {
    final w = s.width, h = s.height;
    radio = (math.min(w, h) * 0.10).clamp(7.0, 26.0);
    pestana = math.min(w * 0.085, h * 0.10).clamp(5.0, 24.0);
    final anchoPestana = w * 0.50;
    final rampa = pestana * 1.5;
    final yCuerpo = pestana;
    final p = Path();
    if (!izquierda) {
      p.moveTo(0, yCuerpo + radio);
      p.quadraticBezierTo(0, yCuerpo, radio, yCuerpo);
      p.lineTo(w - anchoPestana - rampa, yCuerpo);
      p.cubicTo(w - anchoPestana - rampa * 0.4, yCuerpo, w - anchoPestana - rampa * 0.5, 0, w - anchoPestana + rampa * 0.2, 0);
      p.lineTo(w - radio, 0);
      p.quadraticBezierTo(w, 0, w, radio);
    } else {
      p.moveTo(0, radio);
      p.quadraticBezierTo(0, 0, radio, 0);
      p.lineTo(anchoPestana - rampa * 0.2, 0);
      p.cubicTo(anchoPestana + rampa * 0.5, 0, anchoPestana + rampa * 0.4, yCuerpo, anchoPestana + rampa, yCuerpo);
      p.lineTo(w - radio, yCuerpo);
      p.quadraticBezierTo(w, yCuerpo, w, yCuerpo + radio);
    }
    p.lineTo(w, h - radio);
    p.quadraticBezierTo(w, h, w - radio, h);
    p.lineTo(radio, h);
    p.quadraticBezierTo(0, h, 0, h - radio);
    p.close();
    trasera = p;
    panel = Rect.fromLTRB(0, pestana * 1.75, w, h);
  }

  final Size s;
  final bool izquierda;
  late final double radio;
  late final double pestana;
  late final Path trasera;
  late final Rect panel;

  RRect get panelR => RRect.fromRectAndRadius(panel, Radius.circular(radio));
}

class _PintorCarpeta extends CustomPainter {
  _PintorCarpeta(this.g, this.c, this.resplandor, this.intensidad);
  final _Geometria g;
  final ColoresCarpeta c;
  final bool resplandor;
  final double intensidad;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final borde = (math.min(w, s.height) * 0.014).clamp(1.2, 3.2);
    final k = resplandor ? (0.55 + 0.45 * intensidad) : 0.25;

    // Resplandor exterior de neón.
    canvas.drawPath(
        g.trasera,
        Paint()
          ..color = c.neon.withValues(alpha: 0.75 * k)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, (w * 0.04).clamp(4.0, 16.0)));

    // Parte trasera (pestaña) más oscura.
    canvas.drawPath(
        g.trasera,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(c.arriba, Colors.white, 0.10)!, Color.lerp(c.abajo, Colors.black, 0.35)!],
          ).createShader(Offset.zero & s));
    canvas.drawPath(
        g.trasera,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde
          ..color = Color.lerp(c.neon, Colors.white, 0.25)!);

    // Panel delantero de cristal.
    final pr = g.panelR;
    final rp = g.panel;
    canvas.drawRRect(
        pr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.arriba, Color.lerp(c.arriba, c.abajo, 0.55)!, c.abajo],
            stops: const [0, 0.45, 1],
          ).createShader(rp));
    // Reflejo central del cristal.
    canvas.drawRRect(
        pr,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 0.85,
            colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)],
          ).createShader(rp));
    // Brillo interior del borde (luz atrapada en el cristal).
    canvas.save();
    canvas.clipRRect(pr);
    canvas.drawRRect(
        pr.deflate(borde),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde * 4
          ..color = c.neon.withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, borde * 3));
    // Banda de brillo superior.
    final banda = Rect.fromLTWH(rp.left, rp.top, rp.width, rp.height * 0.34);
    canvas.drawRect(
        banda,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)],
          ).createShader(banda));
    canvas.restore();
    // Bordes del panel: neón y filo blanco.
    canvas.drawRRect(
        pr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde * 1.4
          ..color = c.neon);
    canvas.drawRRect(
        pr.deflate(borde * 0.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde * 0.55
          ..color = Colors.white.withValues(alpha: 0.75));
    // Destello del filo superior.
    final yTop = rp.top + borde * 0.3;
    canvas.drawLine(
        Offset(rp.left + g.radio, yTop),
        Offset(rp.right - g.radio, yTop),
        Paint()
          ..strokeWidth = borde
          ..shader = LinearGradient(colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.95),
            Colors.white.withValues(alpha: 0),
          ]).createShader(Rect.fromLTWH(rp.left, yTop - 1, rp.width, 2)));
  }

  @override
  bool shouldRepaint(covariant _PintorCarpeta o) =>
      o.g.s != g.s || o.c != c || o.resplandor != resplandor || o.intensidad != intensidad;
}

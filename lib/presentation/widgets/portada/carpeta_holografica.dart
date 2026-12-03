import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../tema/carpetas.dart';
import '../estilo.dart';

/// Colores de cristal y neón de cada carpeta, medidos sobre el diseño de
/// referencia (bordes del panel, fuera de la ilustración): arriba el tono
/// vivo, en el centro el profundo. EVOLUCIÓN ocupa el hueco del escáner del
/// diseño y lleva su turquesa.
class ColoresCarpeta {
  const ColoresCarpeta(this.neon, this.arriba, this.abajo);
  final Color neon;
  final Color arriba;
  final Color abajo;

  static ColoresCarpeta de(Carpeta c) => switch (c) {
        Carpeta.perfil => const ColoresCarpeta(Color(0xFF55F2FF), Color(0xFF00A5F5), Color(0xFF07508E)),
        Carpeta.informes => const ColoresCarpeta(Color(0xFFE9A0FF), Color(0xFFB83DFD), Color(0xFF4F0FA0)),
        Carpeta.suplementacion => const ColoresCarpeta(Color(0xFFFFE66E), Color(0xFFFDC72A), Color(0xFFC25A02)),
        Carpeta.dietaActual => const ColoresCarpeta(Color(0xFFE4FF55), Color(0xFFBBFA06), Color(0xFF2FAE02)),
        Carpeta.misDietas => const ColoresCarpeta(Color(0xFFFF9BE6), Color(0xFFFD4FC0), Color(0xFFA0064F)),
        Carpeta.compra => const ColoresCarpeta(Color(0xFF6FDCFF), Color(0xFF0A94FD), Color(0xFF0548B5)),
        Carpeta.evolucion => const ColoresCarpeta(Color(0xFF6FFFF2), Color(0xFF01CFC2), Color(0xFF02706F)),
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
    this.unidad,
  });

  /// Medida común de la portada (lado menor de la carpeta más pequeña): con
  /// ella todas las carpetas tienen exactamente el mismo radio de esquina,
  /// la misma pestaña y el mismo grosor de borde.
  final double? unidad;

  final Carpeta carpeta;
  final VoidCallback alPulsar;
  final bool pestanaIzquierda;

  /// Rótulo (con sus saltos de línea) y tamaño de letra: el mismo para todas
  /// las carpetas de la portada (lo calcula [tamanoComun]).
  final String texto;
  final double tamRotulo;

  static String imagenDe(Carpeta c) => 'assets/portada/ilu_${c.name}.png';

  /// Estilo único de los rótulos de la portada.
  static TextStyle estiloRotulo(double tam, {bool cursiva = false}) => TextStyle(
        fontFamily: 'Montserrat',
        fontWeight: FontWeight.w900,
        fontStyle: cursiva ? FontStyle.italic : FontStyle.normal,
        fontSize: tam,
        height: 1.0,
        letterSpacing: 0.1,
      );

  /// Zona interior útil (dentro del panel de cristal) de una carpeta.
  static Rect interiorDe(Size s, {bool pestanaIzquierda = false, double? unidad}) {
    final g = _Geometria(s, pestanaIzquierda, unidad);
    final pad = math.max(4.0, math.min(s.width, g.panel.height) * 0.07);
    return g.panel.deflate(pad);
  }

  /// Mayor tamaño de letra con el que [texto] cabe en la carpeta [s] dejando
  /// al menos dos tercios del alto interior para la ilustración (como en el
  /// diseño, el rótulo se superpone a la parte baja del dibujo).
  static double tamanoQueCabe(String texto, Size s,
      {bool pestanaIzquierda = false, bool cursiva = false, double? unidad}) {
    final i = interiorDe(s, pestanaIzquierda: pestanaIzquierda, unidad: unidad);
    final tp = TextPainter(
      text: TextSpan(text: texto, style: estiloRotulo(100, cursiva: cursiva)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final porAncho = _Geometria(s, pestanaIzquierda, unidad).panel.width * 0.92 / (tp.width / 100);
    final porAlto = i.height * 0.36 / (tp.height / 100);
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
    return t.clamp(9.0, 34.0);
  }

  @override
  Widget build(BuildContext context) {
    final col = ColoresCarpeta.de(carpeta);
    return LayoutBuilder(builder: (context, r) {
      final w = r.maxWidth, h = r.maxHeight;
      final g = _Geometria(Size(w, h), pestanaIzquierda, unidad);
      final sitio =
          colocacion(Size(w, h), carpeta, texto, tamRotulo, pestanaIzquierda: pestanaIzquierda, unidad: unidad);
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
          // Ilustración COMPLETA (nunca recortada) y lo más grande posible en
          // la parte central del panel, con margen a los bordes; baja por
          // detrás del rótulo, que se lee encima gracias a su contorno.
          Positioned.fromRect(
            rect: sitio.ilustracion,
            child: IlustracionCarpeta(imagen: imagenDe(carpeta), icono: carpeta.icono),
          ),
          Positioned.fromRect(
            rect: sitio.rotulo,
            child: Align(
                alignment: Alignment.bottomCenter,
                child: _Rotulo(texto, col, tamRotulo, cursiva: carpeta == Carpeta.dietaActual)),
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

  /// Alto reservado al rótulo dentro de la carpeta.
  static double altoRotuloDe(String texto, double tamRotulo, Rect interior) =>
      math.min(tamRotulo * texto.split('\n').length + 4, interior.height * 0.40);

  /// Colocación de la ilustración y del rótulo de [carpeta] en una carpeta
  /// de tamaño [s] (la usan el dibujo y las pruebas).
  ///
  /// La ilustración se muestra ENTERA (sin recortes ni deformación) en la
  /// mayor caja con su proporción que cabe en el panel con margen a los
  /// bordes. Su parte baja queda por detrás de la mitad superior del
  /// rótulo, y el conjunto dibujo + rótulo se centra en vertical: así llena
  /// el centro de la carpeta también en las carpetas altas y estrechas.
  static ({Rect ilustracion, Rect rotulo}) colocacion(Size s, Carpeta carpeta, String texto, double tamRotulo,
      {bool pestanaIzquierda = false, double? unidad}) {
    final g = _Geometria(s, pestanaIzquierda, unidad);
    final interior = interiorDe(s, pestanaIzquierda: pestanaIzquierda, unidad: unidad);
    final altoRotulo = altoRotuloDe(texto, tamRotulo, interior);
    final proporcion = IlustracionCarpeta.proporcionDe(imagenDe(carpeta));
    final mx = math.max(4.0, g.panel.width * 0.055);
    final arriba = g.panel.top + math.max(4.0, g.panel.height * 0.045);
    final fondo = interior.bottom;
    final solape = altoRotulo * 0.55;
    final ancho = g.panel.width - 2 * mx;
    final altoMax = fondo - altoRotulo + solape - arriba;
    var iw = ancho, ih = ancho * proporcion;
    if (ih > altoMax) {
      ih = altoMax;
      iw = altoMax / proporcion;
    }
    final grupo = ih + altoRotulo - solape;
    final top = arriba + math.max(0.0, (fondo - arriba - grupo) / 2);
    return (
      ilustracion: Rect.fromLTWH(g.panel.center.dx - iw / 2, top, iw, ih),
      rotulo: Rect.fromLTWH(
          g.panel.left + g.panel.width * 0.03, top + grupo - altoRotulo, g.panel.width * 0.94, altoRotulo),
    );
  }

  /// Panel de cristal (sin la pestaña) de una carpeta de tamaño [s].
  static Rect panelDe(Size s, {bool pestanaIzquierda = false, double? unidad}) =>
      _Geometria(s, pestanaIzquierda, unidad).panel;
}

/// Ilustración de una carpeta: la imagen entera, sin deformar ni recortar.
class IlustracionCarpeta extends StatelessWidget {
  const IlustracionCarpeta({super.key, required this.imagen, required this.icono});

  final String imagen;
  final IconData icono;

  /// Tamaño en píxeles de cada ilustración (comprobado por la prueba
  /// «ilustraciones de portada»).
  static const tamanoIlustracion = <String, Size>{
    'assets/portada/ilu_compra.png': Size(537, 320),
    'assets/portada/ilu_dietaActual.png': Size(885, 492),
    'assets/portada/ilu_evolucion.png': Size(603, 461),
    'assets/portada/ilu_informes.png': Size(692, 293),
    'assets/portada/ilu_misDietas.png': Size(540, 290),
    'assets/portada/ilu_perfil.png': Size(771, 397),
    'assets/portada/ilu_suplementacion.png': Size(594, 308),
  };

  /// Alto / ancho de la ilustración.
  static double proporcionDe(String imagen) {
    final t = tamanoIlustracion[imagen] ?? const Size(16, 9);
    return t.height / t.width;
  }

  @override
  Widget build(BuildContext context) => Image.asset(
        imagen,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        errorBuilder: (context, error, pila) => FittedBox(child: Icon(icono, color: Colors.white)),
      );
}

/// Rótulo de la carpeta: letra Montserrat gruesa, blanca, con contorno
/// oscuro y brillo del color de la carpeta (como en el diseño).
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto, this.col, this.tam, {this.cursiva = false});
  final String texto;
  final ColoresCarpeta col;
  final double tam;
  final bool cursiva;

  @override
  Widget build(BuildContext context) {
    final estilo = CarpetaHolografica.estiloRotulo(tam, cursiva: cursiva);
    return MediaQuery.withNoTextScaling(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Stack(children: [
          Text(texto,
              textAlign: TextAlign.center,
              style: estilo.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = math.max(2.2, tam * 0.18)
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
  _Geometria(this.s, this.izquierda, [double? unidad]) {
    final w = s.width, h = s.height;
    // Con [unidad] común, todas las carpetas comparten radio, pestaña y
    // borde: la misma forma, solo cambia el tamaño del panel.
    u = math.min(unidad ?? math.min(w, h), math.min(w, h));
    radio = (u * 0.10).clamp(7.0, 26.0);
    pestana = (u * 0.085).clamp(5.0, 24.0);
    final anchoPestana = math.min(w * 0.50, u * 0.62);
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
  late final double u;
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
    final borde = (g.u * 0.015).clamp(1.4, 3.4);
    final k = resplandor ? (0.55 + 0.45 * intensidad) : 0.25;

    // Resplandor exterior de neón.
    canvas.drawPath(
        g.trasera,
        Paint()
          ..color = c.neon.withValues(alpha: 0.95 * k)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, (w * 0.05).clamp(5.0, 20.0)));

    // Parte trasera (pestaña) más oscura.
    canvas.drawPath(
        g.trasera,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(c.arriba, Colors.white, 0.18)!, c.abajo],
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
            // Vivo arriba, profundo en el centro y de nuevo luminoso abajo
            // (luz atrapada en el cristal), como en el diseño.
            colors: [c.arriba, Color.lerp(c.arriba, c.abajo, 0.6)!, c.abajo, Color.lerp(c.abajo, c.arriba, 0.55)!],
            stops: const [0, 0.30, 0.64, 1],
          ).createShader(rp));
    // Reflejo central del cristal.
    canvas.drawRRect(
        pr,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 0.85,
            colors: [Colors.white.withValues(alpha: 0.08), Colors.white.withValues(alpha: 0)],
          ).createShader(rp));
    // Brillo interior del borde (luz atrapada en el cristal).
    canvas.save();
    canvas.clipRRect(pr);
    canvas.drawRRect(
        pr.deflate(borde),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde * 3.5
          ..color = c.neon.withValues(alpha: 0.80)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, borde * 2.5));
    // Resplandor inferior del cristal.
    final pie = Rect.fromLTWH(rp.left, rp.bottom - rp.height * 0.20, rp.width, rp.height * 0.20);
    canvas.drawRect(
        pie,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [c.neon.withValues(alpha: 0.35), c.neon.withValues(alpha: 0)],
          ).createShader(pie));
    // Banda de brillo superior.
    final banda = Rect.fromLTWH(rp.left, rp.top, rp.width, rp.height * 0.34);
    canvas.drawRect(
        banda,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.13), Colors.white.withValues(alpha: 0)],
          ).createShader(banda));
    canvas.restore();
    // Bordes del panel: neón y filo blanco.
    canvas.drawRRect(
        pr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde * 1.9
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
      o.g.s != g.s || o.g.u != g.u || o.c != c || o.resplandor != resplandor || o.intensidad != intensidad;
}

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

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
        // Colores del diseño de referencia del usuario.
        Carpeta.perfil => const ColoresCarpeta(Color(0xFF3FD8FF), Color(0xFF1E9BEA), Color(0xFF0A3E8C)),
        Carpeta.informes => const ColoresCarpeta(Color(0xFFF07CFF), Color(0xFFA43BF2), Color(0xFF4A0C8E)),
        Carpeta.suplementacion => const ColoresCarpeta(Color(0xFFFFC24A), Color(0xFFFF9A1A), Color(0xFFB4520A)),
        Carpeta.dietaActual => const ColoresCarpeta(Color(0xFFC6FF3A), Color(0xFF6FE81C), Color(0xFF1E8F10)),
        Carpeta.misDietas => const ColoresCarpeta(Color(0xFFFF8FD8), Color(0xFFF0328F), Color(0xFF8A0A52)),
        Carpeta.compra => const ColoresCarpeta(Color(0xFF5BD0FF), Color(0xFF1E86F0), Color(0xFF0A3D9C)),
        Carpeta.evolucion => const ColoresCarpeta(Color(0xFF5CFFD8), Color(0xFF18C9A6), Color(0xFF066A6A)),
        Carpeta.inicio => const ColoresCarpeta(Color(0xFF3FE0FF), Color(0xFF1C74D8), Color(0xFF062C66)),
      };
}

/// Carpeta holográfica de la portada en 3D, a modo de pulsador, dibujada con
/// Flutter (nítida a cualquier tamaño): cuerpo con grosor y sombra, pestaña,
/// cara de cristal con bisel y borde de neón. Al pulsarla se hunde. Dentro,
/// la ilustración en alta resolución (sin deformar) y el rótulo como texto.
class CarpetaHolografica extends StatefulWidget {
  const CarpetaHolografica({
    super.key,
    required this.carpeta,
    required this.alPulsar,
    required this.texto,
    required this.tamRotulo,
    this.pestanaIzquierda = false,
    this.unidad,
    this.alMantener,
    this.resumen,
  });

  /// Pulsación larga: vista rápida de la sección.
  final VoidCallback? alMantener;

  /// Resumen rápido que se muestra en la vista interactiva (null = oculto).
  final String? resumen;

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

  static String imagenDe(Carpeta c) => 'assets/portada/esc_${c.name}.jpg';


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
  State<CarpetaHolografica> createState() => _EstadoCarpeta();

  /// Alto reservado al rótulo dentro de la carpeta.
  static double altoRotuloDe(String texto, double tamRotulo, Rect interior) =>
      math.min(tamRotulo * texto.split('\n').length + 4, interior.height * 0.40);

  /// Colocación de la imagen y del rótulo en una carpeta de tamaño [s]
  /// (la usan el dibujo y las pruebas).
  ///
  /// La imagen cubre toda la cara de la carpeta y llega casi a los bordes
  /// (un filo fino de cristal y neón queda alrededor). El rótulo va ENCIMA
  /// de la imagen, en su parte baja, sobre un sombreado oscuro que lo hace
  /// perfectamente legible.
  static ({Rect ilustracion, Rect rotulo, double radio}) colocacion(
      Size s, Carpeta carpeta, String texto, double tamRotulo,
      {bool pestanaIzquierda = false, double? unidad}) {
    final g = _Geometria(s, pestanaIzquierda, unidad);
    final interior = interiorDe(s, pestanaIzquierda: pestanaIzquierda, unidad: unidad);
    final altoRotulo = altoRotuloDe(texto, tamRotulo, interior);
    final filo = math.max(2.0, g.u * 0.035);
    final imagen = g.panel.deflate(filo);
    final margen = math.max(4.0, imagen.width * 0.04);
    final pie = math.max(4.0, imagen.height * 0.05);
    final arriba = tituloArriba(carpeta);
    final top = arriba ? imagen.top + pie : imagen.bottom - pie - altoRotulo;
    return (
      ilustracion: imagen,
      rotulo: Rect.fromLTRB(imagen.left + margen, top, imagen.right - margen, top + altoRotulo),
      radio: math.max(2.0, g.radio - filo),
    );
  }

  /// Como en el diseño de referencia: LISTA DE LA COMPRA y EVOLUCIÓN llevan
  /// el título arriba; las demás, abajo.
  static bool tituloArriba(Carpeta c) => false;

  /// Panel de cristal (sin la pestaña) de una carpeta de tamaño [s].
  static Rect panelDe(Size s, {bool pestanaIzquierda = false, double? unidad}) =>
      _Geometria(s, pestanaIzquierda, unidad).panel;
}

class _EstadoCarpeta extends State<CarpetaHolografica> {
  bool _pulsada = false;
  bool _encima = false;
  bool _foco = false;

  void _pulsar(bool v) {
    if (_pulsada != v) setState(() => _pulsada = v);
  }

  /// Con el puntero encima (ratón o lápiz) o con el foco del teclado, la
  /// carpeta se eleva, su neón se intensifica y la ilustración se anima.
  bool get _realzada => _encima || _foco;

  @override
  Widget build(BuildContext context) {
    final w0 = widget;
    final col = ColoresCarpeta.de(w0.carpeta);
    return LayoutBuilder(builder: (context, r) {
      final w = r.maxWidth, h = r.maxHeight;
      final g = _Geometria(Size(w, h), w0.pestanaIzquierda, w0.unidad);
      final sitio = CarpetaHolografica.colocacion(Size(w, h), w0.carpeta, w0.texto, w0.tamRotulo,
          pestanaIzquierda: w0.pestanaIzquierda, unidad: w0.unidad);
      return Semantics(
        button: true,
        label: w0.carpeta.titulo,
        onTap: w0.alPulsar,
        excludeSemantics: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _pulsada ? 1 : (_realzada ? -0.4 : 0)),
          duration: Duration(milliseconds: _pulsada ? 90 : 180),
          curve: Curves.easeOut,
          builder: (context, hundido, _) {
            final dy = g.prof * hundido;
            final realce = (-hundido / 0.4).clamp(0.0, 1.0);
            return Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                      painter: _PintorCarpeta(g, col, estiloActual.resplandor, estiloActual.intensidad, hundido, realce)),
                ),
              ),
              // Imagen que cubre toda la cara, con el sombreado del rótulo.
              Positioned.fromRect(
                rect: sitio.ilustracion.shift(Offset(0, dy)),
                child: IlustracionCarpeta(
                  imagen: CarpetaHolografica.imagenDe(w0.carpeta),
                  icono: w0.carpeta.icono,
                  radio: sitio.radio,
                  tituloArriba: CarpetaHolografica.tituloArriba(w0.carpeta),
                  fraccionTitulo: (sitio.rotulo.height / sitio.ilustracion.height).clamp(0.0, 0.5),
                  colores: col,
                  realce: realce,
                ),
              ),
              Positioned.fromRect(
                rect: sitio.rotulo.shift(Offset(0, dy)),
                child: Align(
                    alignment: CarpetaHolografica.tituloArriba(w0.carpeta) ? Alignment.topCenter : Alignment.bottomCenter,
                    child: _Rotulo(w0.texto, col, w0.tamRotulo)),
              ),
              // Vista interactiva: resumen rápido en una píldora de cristal.
              if (w0.resumen != null)
                Positioned(
                  left: sitio.ilustracion.left + 6,
                  width: sitio.ilustracion.width - 12,
                  top: sitio.ilustracion.top + 6 + dy,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: _Resumen(texto: w0.resumen!, color: col.neon, tam: (w0.tamRotulo * 0.62).clamp(9.0, 13.0)),
                  ),
                ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: Key('portada_${w0.carpeta.name}'),
                    onTap: w0.alPulsar,
                    onTapDown: (_) => _pulsar(true),
                    onTapUp: (_) => _pulsar(false),
                    onTapCancel: () => _pulsar(false),
                    onLongPress: w0.alMantener,
                    onHover: (v) => setState(() => _encima = v),
                    onFocusChange: (v) => setState(() => _foco = v),
                    focusColor: col.neon.withValues(alpha: 0.10),
                    hoverColor: Colors.transparent,
                    customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(g.radio)),
                    splashColor: col.neon.withValues(alpha: 0.22),
                    highlightColor: Colors.transparent,
                  ),
                ),
              ),
            ]);
          },
        ),
      );
    });
  }
}

/// Cara de una carpeta con su ilustración, como en el diseño de referencia:
/// - fondo: la propia ilustración ampliada y desenfocada, teñida con el
///   degradado de cristal del color de la carpeta (así cubre toda la cara
///   sea cual sea su forma);
/// - la ilustración ENTERA y grande, centrada en la zona libre del título
///   (que se solapa un poco con ella);
/// - sombreado suave en el lado del título para que se lea siempre;
/// - reflejo de cristal arriba y filo interior de neón.
class IlustracionCarpeta extends StatelessWidget {
  const IlustracionCarpeta({
    super.key,
    required this.imagen,
    required this.icono,
    required this.radio,
    required this.colores,
    this.tituloArriba = false,
    this.fraccionTitulo = 0.25,
    this.realce = 0,
  });

  /// 0–1: carpeta realzada (puntero encima o foco): la ilustración crece un
  /// poco y sube ligeramente.
  final double realce;

  final String imagen;
  final IconData icono;
  final double radio;
  final ColoresCarpeta colores;

  /// Tamaño en píxeles de cada ilustración (comprobado por la prueba
  /// «imágenes de las carpetas»).
  static const tamanoIlustracion = <String, Size>{
    'assets/portada/esc_perfil.jpg': Size(1200, 896),
    'assets/portada/esc_informes.jpg': Size(1224, 872),
    'assets/portada/esc_suplementacion.jpg': Size(696, 812),
    'assets/portada/esc_dietaActual.jpg': Size(896, 480),
    'assets/portada/esc_misDietas.jpg': Size(688, 800),
    'assets/portada/esc_compra.jpg': Size(1160, 1000),
    'assets/portada/esc_evolucion.jpg': Size(1152, 992),
  };
  final bool tituloArriba;
  final double fraccionTitulo;

  @override
  Widget build(BuildContext context) {
    // Banda del título que la ilustración deja libre (se solapan un 40 %).
    final libre = fraccionTitulo * 0.6 + 0.03;
    final sombra = fraccionTitulo + 0.10;
    return LayoutBuilder(builder: (context, r) {
      final h = r.maxHeight, w = r.maxWidth;
      return ClipRRect(
        borderRadius: BorderRadius.circular(radio),
        child: Stack(fit: StackFit.expand, children: [
          // Fondo de cristal del color de la carpeta.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colores.arriba, colores.abajo],
              ),
            ),
          ),
          // La ilustración ampliada y desenfocada, mezclada con el cristal.
          Opacity(
            opacity: 0.55,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14, tileMode: TileMode.mirror),
              child: Image.asset(imagen, fit: BoxFit.cover, excludeFromSemantics: true,
                  errorBuilder: (context, error, pila) => const SizedBox()),
            ),
          ),
          // Ilustración grande, con los bordes fundidos en el cristal (sin
          // recuadro): ocupa casi toda la cara y puede recortarse un poco
          // (como mucho un 35 % más que «entera») para llenarla.
          Builder(builder: (context) {
            final t = tamanoIlustracion[imagen] ?? const Size(1000, 1000);
            final contener = math.min(w / t.width, h / t.height);
            final cubrir = math.max(w / t.width, h / t.height);
            final esc = math.min(cubrir, contener * 1.35);
            final iw = t.width * esc, ih = t.height * esc;
            // Centro vertical: en la zona que deja libre el título.
            final zonaTop = tituloArriba ? h * libre : 0.0;
            final zonaBottom = tituloArriba ? h : h * (1 - libre);
            final cy = ih >= h ? h / 2 : ((zonaTop + zonaBottom) / 2).clamp(ih / 2, h - ih / 2);
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                left: (w - iw) / 2,
                top: cy - ih / 2,
                width: iw,
                height: ih,
                child: Transform.translate(
                  offset: Offset(0, -h * 0.015 * realce),
                  child: Transform.scale(
                  scale: 1 + 0.05 * realce,
                  child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => LinearGradient(
                    colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                    stops: [0, iw > w ? 0.0 : 0.10, iw > w ? 1.0 : 0.90, 1],
                  ).createShader(r),
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                      stops: [0, ih > h ? 0.0 : 0.10, ih > h ? 1.0 : 0.90, 1],
                    ).createShader(r),
                    child: Image.asset(
                      imagen,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true,
                      errorBuilder: (context, error, pila) => FittedBox(child: Icon(icono, color: Colors.white)),
                    ),
                  ),
                ),
                ),
                ),
              ),
            ]);
          }),
          // Sombreado del título.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: tituloArriba ? Alignment.bottomCenter : Alignment.topCenter,
                end: tituloArriba ? Alignment.topCenter : Alignment.bottomCenter,
                colors: const [Color(0x00020A1C), Color(0x80020A1C), Color(0xC8020A1C)],
                stops: [math.max(0.0, 1 - sombra - 0.12), 1 - sombra * 0.55, 1],
              ),
            ),
          ),
          // Reflejo de cristal y filo interior de neón.
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radio),
              border: Border.all(color: colores.neon.withValues(alpha: 0.8), width: 1.3),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment(0, -0.3),
                colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
              ),
            ),
          ),
        ]),
      );
    });
  }
}

/// Píldora de resumen rápido (vista interactiva de la portada).
class _Resumen extends StatelessWidget {
  const _Resumen({required this.texto, required this.color, required this.tam});

  final String texto;
  final Color color;
  final double tam;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: tam * 0.7, vertical: tam * 0.35),
        decoration: BoxDecoration(
          color: const Color(0xD9061428),
          borderRadius: BorderRadius.circular(tam),
          border: Border.all(color: color.withValues(alpha: 0.9), width: 1.1),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 8)],
        ),
        child: Text(
          texto,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w700,
            fontSize: tam,
            height: 1.15,
            color: Colors.white,
          ),
        ),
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
    final w = s.width;
    // Con [unidad] común, todas las carpetas comparten radio, pestaña y
    // borde: la misma forma, solo cambia el tamaño del panel.
    u = math.min(unidad ?? math.min(w, s.height), math.min(w, s.height));
    radio = (u * 0.10).clamp(7.0, 26.0);
    // Grosor del pulsador 3D: la cara ocupa el alto menos este grosor.
    prof = (u * 0.085).clamp(5.0, 16.0);
    final h = s.height - prof;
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
  late final double prof;
  late final double pestana;
  late final Path trasera;
  late final Rect panel;

  RRect get panelR => RRect.fromRectAndRadius(panel, Radius.circular(radio));
}

class _PintorCarpeta extends CustomPainter {
  _PintorCarpeta(this.g, this.c, this.resplandor, this.intensidad, [this.hundido = 0, this.realce = 0]);

  /// 0–1: realzada (puntero encima o foco): neón exterior más intenso.
  final double realce;
  final _Geometria g;
  final ColoresCarpeta c;
  final bool resplandor;
  final double intensidad;

  /// 0 = en reposo, 1 = pulsada (la cara baja todo el grosor).
  final double hundido;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final borde = (g.u * 0.015).clamp(1.4, 3.4);
    final k = resplandor ? (0.55 + 0.45 * intensidad) : 0.25;
    final prof = g.prof;
    final dy = prof * hundido;

    // Sombra proyectada sobre el fondo (se encoge al pulsar).
    canvas.drawPath(
        g.trasera.shift(Offset(0, prof * (1.6 - 0.6 * hundido))),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55 - 0.2 * hundido)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, prof * (1.6 - 0.8 * hundido)));
    // Resplandor exterior de neón.
    canvas.drawPath(
        g.trasera.shift(Offset(0, prof * 0.5)),
        Paint()
          ..color = c.neon.withValues(alpha: math.min(1.0, 0.85 * k * (1 + 0.5 * realce)))
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, (w * 0.05).clamp(5.0, 20.0) * (1 + 0.6 * realce)));
    // Cuerpo del pulsador: el grosor bajo la cara, del tono profundo al casi
    // negro, con un filo de neón en la base.
    final oscuro = Color.lerp(c.abajo, Colors.black, 0.45)!;
    final lateral = Color.lerp(c.abajo, Colors.black, 0.15)!;
    final pasos = math.max(2, (prof - dy).ceil());
    for (var i = pasos; i >= 1; i--) {
      final t = i / pasos;
      canvas.drawPath(
          g.trasera.shift(Offset(0, dy + (prof - dy) * t)), Paint()..color = Color.lerp(lateral, oscuro, t)!);
    }
    canvas.drawPath(
        g.trasera.shift(Offset(0, prof)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde
          ..color = c.neon.withValues(alpha: 0.55));

    // La cara (pestaña + cristal) baja al pulsar.
    canvas.save();
    canvas.translate(0, dy);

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
    // Bisel: luz en el filo superior izquierdo y sombra en el inferior.
    canvas.save();
    canvas.clipRRect(pr);
    canvas.drawRRect(
        pr.deflate(borde * 1.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borde * 1.4
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0),
              Colors.black.withValues(alpha: 0),
              Colors.black.withValues(alpha: 0.35),
            ],
            stops: const [0, 0.35, 0.65, 1],
          ).createShader(rp));
    // Reflejo diagonal holográfico (iridiscente) en la cara.
    final reflejo = Path()
      ..moveTo(rp.left + rp.width * 0.05, rp.top)
      ..lineTo(rp.left + rp.width * 0.38, rp.top)
      ..lineTo(rp.left + rp.width * 0.12, rp.bottom)
      ..lineTo(rp.left - rp.width * 0.20, rp.bottom)
      ..close();
    canvas.drawPath(
        reflejo,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.16),
              const Color(0xFF9EF6FF).withValues(alpha: 0.05),
              const Color(0xFFFF9BF0).withValues(alpha: 0.0),
            ],
          ).createShader(rp));
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PintorCarpeta o) =>
      o.realce != realce ||
      o.g.s != g.s ||
      o.g.u != g.u ||
      o.c != c ||
      o.resplandor != resplandor ||
      o.intensidad != intensidad ||
      o.hundido != hundido;
}

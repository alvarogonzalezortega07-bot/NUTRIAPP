import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../application/ajustes/servicio_ajustes.dart';
import '../tema/carpetas.dart';

/// Piezas visuales comunes del estilo NUTRIAPP: portada futurista (fondo azul
/// profundo con neón) e interiores «confort visual» (paneles de cristal claro
/// teñidos con el color de cada carpeta).

const Color neonCian = Color(0xFF3FE0FF);
const Color neonVerde = Color(0xFF7CFF4F);
const Color azulNoche = Color(0xFF071A3A);

/// Preferencias visuales vigentes (Ajustes → Apariencia). La app entera se
/// reconstruye al cambiarlas.
PreferenciasVisuales estiloActual = const PreferenciasVisuales();

double get _brillo => estiloActual.resplandor ? 0.35 + 0.65 * estiloActual.intensidad : 0.0;

/// Marca: hojas, «NUTRIAPP», línea de pulso con «IA» y lema opcional.
class LogoNutriapp extends StatelessWidget {
  const LogoNutriapp({super.key, this.escala = 1, this.lema = false, this.sobreOscuro = true});

  final double escala;
  final bool lema;

  /// En la portada (fondo oscuro) «NUTRI» va en blanco; en los interiores
  /// claros, en azul marino.
  final bool sobreOscuro;

  @override
  Widget build(BuildContext context) {
    final e = escala;
    final colorNutri = sobreOscuro ? Colors.white : const Color(0xFF092A43);
    return Semantics(
      label: 'NUTRIAPP IA',
      header: true,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(size: Size(46 * e, 20 * e), painter: const _Hojas()),
            FittedBox(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('NUTRI',
                      style: TextStyle(
                        fontSize: 26 * e,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: colorNutri,
                        letterSpacing: 0.5,
                        shadows: [
                          Shadow(color: neonCian.withValues(alpha: sobreOscuro ? 0.7 : 0.25), blurRadius: 10),
                        ],
                      )),
                  ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Color(0xFFC8FF4A), Color(0xFF2FD04A)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ).createShader(r),
                    child: Text('APP',
                        style: TextStyle(
                          fontSize: 26 * e,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          color: Colors.white,
                          letterSpacing: 0.5,
                          shadows: [Shadow(color: neonVerde.withValues(alpha: 0.6), blurRadius: 10)],
                        )),
                  ),
                ],
              ),
            ),
            SizedBox(height: 3 * e),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(size: Size(44 * e, 12 * e), painter: const _Pulso()),
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 4 * e),
                  padding: EdgeInsets.symmetric(horizontal: 6 * e, vertical: 1 * e),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5 * e),
                    border: Border.all(color: neonCian, width: 1.2),
                    color: azulNoche.withValues(alpha: sobreOscuro ? 0.5 : 0.85),
                  ),
                  child: Text('IA',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 10 * e,
                          letterSpacing: 0.6)),
                ),
                Transform.flip(
                    flipX: true,
                    child: CustomPaint(size: Size(44 * e, 12 * e), painter: const _Pulso())),
              ],
            ),
            if (lema) ...[
              SizedBox(height: 4 * e),
              Text('Nutrición Inteligente y Personalizada',
                  style: TextStyle(
                      color: sobreOscuro ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF28536A),
                      fontSize: 11 * e,
                      fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Hojas extends CustomPainter {
  const _Hojas();

  @override
  void paint(Canvas canvas, Size s) {
    void hoja(double cx, double ang, double l) {
      canvas.save();
      canvas.translate(cx, s.height * 0.95);
      canvas.rotate(ang);
      final p = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(l * 0.45, -l * 0.5, 0, -l)
        ..quadraticBezierTo(-l * 0.45, -l * 0.5, 0, 0);
      canvas.drawPath(
          p,
          Paint()
            ..shader = const LinearGradient(
                    colors: [Color(0xFFD4FF5A), Color(0xFF27B83A)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter)
                .createShader(Rect.fromLTWH(-l, -l, 2 * l, l)));
      canvas.restore();
    }

    hoja(s.width * 0.5, -0.75, s.height * 1.05);
    hoja(s.width * 0.5, 0.75, s.height * 1.05);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Pulso extends CustomPainter {
  const _Pulso();

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2;
    final p = Path()
      ..moveTo(0, y)
      ..lineTo(s.width * 0.45, y)
      ..lineTo(s.width * 0.55, 0)
      ..lineTo(s.width * 0.65, s.height)
      ..lineTo(s.width * 0.75, y)
      ..lineTo(s.width, y);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = neonVerde;
    canvas.drawPath(p, paint..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    canvas.drawPath(p, paint..maskFilter = null);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Fondo de la portada: azul profundo, rejilla en perspectiva y destellos.
class FondoFuturista extends StatelessWidget {
  const FondoFuturista({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: CustomPaint(
          painter: _PintorFondo(estiloActual.modo, estiloActual.intensidad), child: const SizedBox.expand()));
}

class _PintorFondo extends CustomPainter {
  const _PintorFondo(this.modo, this.intensidad);

  final ModoVisual modo;
  final double intensidad;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: switch (modo) {
              ModoVisual.futurista => const [Color(0xFF0E3A7A), Color(0xFF0A2A5E), Color(0xFF071A3A)],
              ModoVisual.confort => const [Color(0xFF3F7FC4), Color(0xFF2C639F), Color(0xFF1D4A7A)],
              ModoVisual.nocturno => const [Color(0xFF0A1530), Color(0xFF070F24), Color(0xFF040915)],
            },
            stops: const [0, 0.5, 1],
          ).createShader(r));
    final k = 0.4 + 0.6 * intensidad;
    // Halos de luz.
    void halo(Offset c, double radio, Color color) {
      canvas.drawCircle(
          c,
          radio,
          Paint()
            ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: c, radius: radio)));
    }
    if (k <= 0) return;

    halo(Offset(s.width * 0.5, s.height * 0.08), s.width * 0.55, const Color(0x5534C8FF).withValues(alpha: 0.33 * k));
    halo(Offset(s.width * 0.05, s.height * 0.45), s.width * 0.35, const Color(0x3326A6FF).withValues(alpha: 0.2 * k));
    halo(Offset(s.width * 0.95, s.height * 0.5), s.width * 0.35, const Color(0x332BFFB0).withValues(alpha: 0.2 * k));
    halo(Offset(s.width * 0.5, s.height * 0.8), s.width * 0.5, const Color(0x2A3FE0FF).withValues(alpha: 0.16 * k));
    // Rejilla en perspectiva en la mitad inferior.
    final linea = Paint()
      ..color = const Color(0x4442C8FF)
      ..strokeWidth = 1;
    final horizonte = s.height * 0.62;
    final centro = s.width / 2;
    for (var i = -10; i <= 10; i++) {
      canvas.drawLine(Offset(centro + i * s.width * 0.04, horizonte),
          Offset(centro + i * s.width * 0.22, s.height), linea);
    }
    for (var k = 1; k <= 9; k++) {
      final t = math.pow(k / 9, 1.8).toDouble();
      final y = horizonte + (s.height - horizonte) * t;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), linea);
    }
    // Decoración temática (como en el diseño): silueta holográfica, gráfica,
    // hojas y destellos, bien visibles pero sin competir con las carpetas.
    final holo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0x9942D8FF);
    final holoBrillo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0x3342D8FF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    void silueta(Offset base, double alto) {
      final u = alto / 10;
      final p = Path()
        ..addOval(Rect.fromCircle(center: base.translate(0, -9.2 * u), radius: 0.75 * u))
        ..moveTo(base.dx - 1.6 * u, base.dy - 7.8 * u)
        ..lineTo(base.dx + 1.6 * u, base.dy - 7.8 * u)
        ..lineTo(base.dx + 2.4 * u, base.dy - 4.2 * u)
        ..moveTo(base.dx + 1.3 * u, base.dy - 7.6 * u)
        ..lineTo(base.dx + 1.0 * u, base.dy - 4.6 * u)
        ..lineTo(base.dx + 1.0 * u, base.dy)
        ..moveTo(base.dx - 1.3 * u, base.dy - 7.6 * u)
        ..lineTo(base.dx - 1.0 * u, base.dy - 4.6 * u)
        ..lineTo(base.dx - 1.0 * u, base.dy)
        ..moveTo(base.dx - 1.6 * u, base.dy - 7.8 * u)
        ..lineTo(base.dx - 2.4 * u, base.dy - 4.2 * u)
        ..moveTo(base.dx, base.dy - 4.6 * u)
        ..lineTo(base.dx, base.dy);
      canvas.drawPath(p, holoBrillo);
      canvas.drawPath(p, holo);
      canvas.drawOval(Rect.fromCenter(center: base, width: 5 * u, height: 1.2 * u), holo);
    }

    silueta(Offset(s.width * 0.06, s.height * 0.42), s.height * 0.2);
    // Gráfica de barras y línea de tendencia (arriba a la izquierda).
    final barra = Paint()..color = const Color(0x5542D8FF);
    for (var i = 0; i < 5; i++) {
      final alto = s.height * (0.02 + i * 0.012);
      canvas.drawRect(
          Rect.fromLTWH(s.width * (0.03 + i * 0.022), s.height * 0.2 - alto, s.width * 0.014, alto), barra);
    }
    // Hojas verdes (derecha).
    void hoja(Offset c, double l, double ang) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ang);
      final p = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(l * 0.4, -l * 0.5, 0, -l)
        ..quadraticBezierTo(-l * 0.4, -l * 0.5, 0, 0);
      canvas.drawPath(
          p,
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xCC6CFF6A), Color(0xCC138A3A)])
                .createShader(Rect.fromLTWH(-l, -l, 2 * l, l)));
      canvas.restore();
    }

    final hx = s.width * 0.97, hy = s.height * 0.62;
    for (final (a, l) in [(-0.9, 46.0), (-0.45, 58.0), (0.0, 64.0), (0.5, 50.0), (-1.3, 36.0)]) {
      hoja(Offset(hx, hy), l, a);
    }
    final lx = s.width * 0.02, ly = s.height * 0.86;
    for (final (a, l) in [(0.6, 40.0), (0.2, 52.0), (1.0, 34.0)]) {
      hoja(Offset(lx, ly), l, a);
    }
    // Haces de luz verticales.
    for (final x in [0.18, 0.82]) {
      canvas.drawRect(
          Rect.fromLTWH(s.width * x - 1, 0, 2, s.height * 0.6),
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x0042D8FF), Color(0x6642D8FF), Color(0x0042D8FF)])
                .createShader(Rect.fromLTWH(0, 0, s.width, s.height * 0.6)));
    }
    // Puntos de luz.
    final rnd = math.Random(7);
    final punto = Paint();
    for (var i = 0; i < 40; i++) {
      punto.color = Colors.white.withValues(alpha: 0.08 + rnd.nextDouble() * 0.25);
      canvas.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height),
          0.6 + rnd.nextDouble() * 1.4, punto);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorFondo o) => o.modo != modo || o.intensidad != intensidad;
}

/// Pulsador cuadrado de cristal con borde de neón (Inicio, avisos, ajustes…).
class BotonNeon extends StatelessWidget {
  const BotonNeon({
    super.key,
    required this.etiqueta,
    required this.alPulsar,
    this.icono,
    this.color = neonCian,
    this.punto = false,
    this.tam = 48,
    this.sobreOscuro = true,
  });

  final String etiqueta;
  final VoidCallback alPulsar;
  final IconData? icono;
  final Color color;

  /// Punto rojo de aviso pendiente.
  final bool punto;
  final double tam;
  final bool sobreOscuro;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(tam * 0.3);
    return Tooltip(
      message: etiqueta,
      child: Semantics(
        button: true,
        label: etiqueta,
        child: Material(
          color: Colors.transparent,
          borderRadius: radio,
          child: InkWell(
            borderRadius: radio,
            onTap: alPulsar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: tam,
                  height: tam,
                  decoration: BoxDecoration(
                    borderRadius: radio,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: sobreOscuro
                          ? [const Color(0xCC173A6E), const Color(0xCC0A1D40)]
                          : [Colors.white, const Color(0xFFE6F1FB)],
                    ),
                    border: Border.all(color: color, width: 1.6),
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6 * _brillo), blurRadius: 10)],
                  ),
                  child: Icon(icono, color: sobreOscuro ? Colors.white : const Color(0xFF092A43), size: tam * 0.52,
                      shadows: [Shadow(color: color, blurRadius: 8)]),
                ),
                if (punto)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF2D3D),
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: const [BoxShadow(color: Color(0xAAFF2D3D), blurRadius: 6)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Carpeta de la portada con forma de carpeta (pestaña superior), cristal
/// del color del apartado, borde de neón, ilustración y nombre.
class CarpetaNeon extends StatelessWidget {
  const CarpetaNeon({
    super.key,
    required this.carpeta,
    required this.alPulsar,
    this.destacada = false,
    this.extra,
  });

  final Carpeta carpeta;
  final VoidCallback alPulsar;

  /// La carpeta central (Dieta actual) va más grande y con más brillo.
  final bool destacada;

  /// Contenido adicional bajo el nombre (p. ej. estado del plan del mes).
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final nombre = carpeta.tituloPortada;
    return Semantics(
      button: true,
      label: carpeta.titulo,
      child: GestureDetector(
        onTap: alPulsar,
        behavior: HitTestBehavior.opaque,
        child: CustomPaint(
          painter: _PintorCarpeta(carpeta.colorClaro, carpeta.colorOscuro, destacada, _brillo),
          child: Padding(
            padding: EdgeInsets.fromLTRB(8, destacada ? 24 : 20, 8, destacada ? 10 : 8),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      carpeta.imagen,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                      errorBuilder: (context, error, pila) =>
                          Icon(carpeta.icono, color: Colors.white, size: 48),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      nombre,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: destacada ? 22 : 13.5,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        fontStyle: destacada ? FontStyle.italic : FontStyle.normal,
                        shadows: const [
                          Shadow(color: Color(0xAA000000), blurRadius: 4, offset: Offset(0, 1.5)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (extra != null) ...[const SizedBox(height: 4), extra!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorCarpeta extends CustomPainter {
  _PintorCarpeta(this.claro, this.oscuro, this.destacada, this.brillo);

  final double brillo;
  final Color claro;
  final Color oscuro;
  final bool destacada;

  Path _forma(Size s) {
    final pest = destacada ? 16.0 : 13.0; // alto de la pestaña
    final r = destacada ? 20.0 : 16.0;
    final anchoPest = s.width * 0.42;
    return Path()
      ..moveTo(0, pest + r)
      ..quadraticBezierTo(0, pest, r, pest)
      ..lineTo(s.width * 0.08, pest)
      ..lineTo(s.width * 0.08, r * 0.6)
      ..quadraticBezierTo(s.width * 0.08, 0, s.width * 0.08 + r * 0.6, 0)
      ..lineTo(s.width * 0.08 + anchoPest - pest, 0)
      ..quadraticBezierTo(s.width * 0.08 + anchoPest - pest * 0.3, 0, s.width * 0.08 + anchoPest, pest)
      ..lineTo(s.width - r, pest)
      ..quadraticBezierTo(s.width, pest, s.width, pest + r)
      ..lineTo(s.width, s.height - r)
      ..quadraticBezierTo(s.width, s.height, s.width - r, s.height)
      ..lineTo(r, s.height)
      ..quadraticBezierTo(0, s.height, 0, s.height - r)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final forma = _forma(s);
    final r = Offset.zero & s;
    // Sombra proyectada bajo la carpeta: parece flotar sobre el fondo.
    canvas.drawOval(
        Rect.fromCenter(center: Offset(s.width / 2, s.height + 7), width: s.width * 0.86, height: 14),
        Paint()
          ..color = const Color(0x99000814)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawPath(
        forma.shift(const Offset(0, 8)),
        Paint()
          ..color = const Color(0x8C000814)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    // Resplandor exterior (según Ajustes → intensidad de efectos).
    if (brillo > 0) {
      canvas.drawPath(
          forma,
          Paint()
            ..color = claro.withValues(alpha: (destacada ? 0.85 : 0.65) * brillo)
            ..maskFilter = MaskFilter.blur(BlurStyle.outer, destacada ? 14 : 9));
    }
    // Cristal del color de la carpeta.
    canvas.drawPath(
        forma,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(claro, Colors.white, 0.22)!,
              claro,
              oscuro,
            ],
            stops: const [0, 0.4, 1],
          ).createShader(r));
    // Brillo superior (efecto cristal).
    canvas.save();
    canvas.clipPath(forma);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, s.width, s.height * 0.45),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.35), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, 0, s.width, s.height * 0.45)));
    canvas.restore();
    // Borde de neón.
    final borde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = destacada ? 2.8 : 2.2
      ..color = Color.lerp(claro, Colors.white, 0.55)!;
    canvas.drawPath(forma, borde..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawPath(forma, borde..maskFilter = null);
  }

  @override
  bool shouldRepaint(covariant _PintorCarpeta o) =>
      o.claro != claro || o.oscuro != oscuro || o.destacada != destacada || o.brillo != brillo;
}

/// Holograma «IA» sobre su pedestal: abre el analizador de alimentos.
class PedestalIa extends StatelessWidget {
  const PedestalIa({super.key, required this.alPulsar});

  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Buscar y analizar cualquier alimento con la IA',
      child: GestureDetector(
        onTap: alPulsar,
        behavior: HitTestBehavior.opaque,
        child: CustomPaint(
          painter: const _PintorPedestal(),
          child: Stack(children: [
            const Align(
              alignment: Alignment.bottomCenter,
              child: ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('ANALIZAR ALIMENTOS',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: neonCian, blurRadius: 6)])),
                ),
              ),
            ),
            Align(
            alignment: const Alignment(0, -0.35),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: const Color(0xCC0A2A5E),
                border: Border.all(color: neonCian, width: 1.6),
                boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.7), blurRadius: 14)],
              ),
              child: const ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.memory_rounded, color: Colors.white, size: 18),
                    SizedBox(width: 4),
                    Text('IA',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: neonCian, blurRadius: 8)])),
                  ],
                ),
              ),
            ),
          ),
          ]),
        ),
      ),
    );
  }
}

class _PintorPedestal extends CustomPainter {
  const _PintorPedestal();

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    final base = s.height * 0.78;
    // Haz de luz vertical.
    canvas.drawRect(
        Rect.fromLTRB(cx - s.width * 0.18, 0, cx + s.width * 0.18, base),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [neonCian.withValues(alpha: 0.28), neonCian.withValues(alpha: 0)],
          ).createShader(Rect.fromLTRB(0, 0, s.width, base)));
    // Disco del pedestal.
    final disco = Rect.fromCenter(center: Offset(cx, base), width: s.width * 0.82, height: s.height * 0.22);
    canvas.drawOval(
        disco.shift(const Offset(0, 6)),
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFF5A6E8C), Color(0xFFDCE8F5), Color(0xFF5A6E8C)])
              .createShader(disco));
    canvas.drawOval(disco, Paint()..color = const Color(0xFF0B2350));
    final anillo = Paint()
      ..style = PaintingStyle.stroke
      ..color = neonCian
      ..strokeWidth = 2;
    canvas.drawOval(disco, anillo..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawOval(disco, anillo..maskFilter = null);
    canvas.drawOval(
        disco.deflate(disco.height * 0.18),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = neonCian.withValues(alpha: 0.6)
          ..strokeWidth = 1.2);
    // Anillo flotante.
    final flotante = Rect.fromCenter(center: Offset(cx, s.height * 0.32), width: s.width * 0.9, height: s.height * 0.16);
    canvas.drawOval(
        flotante,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = neonCian.withValues(alpha: 0.55)
          ..strokeWidth = 1.4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Fondo de los interiores como el diseño de referencia (Perfil y Ajustes):
/// azul tecnológico luminoso con destellos, haces de luz, rejilla tenue y
/// plantas desenfocadas en los bordes. En modo nocturno, azul noche.
class FondoConfort extends StatelessWidget {
  const FondoConfort({super.key, required this.carpeta});

  final Carpeta carpeta;

  @override
  Widget build(BuildContext context) {
    final noche = estiloActual.modo == ModoVisual.nocturno;
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, r) {
        final h = r.maxHeight, w = r.maxWidth;
        final planta = math.min(w, h) * 0.30;
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _PintorConfort(carpeta.colorClaro, noche))),
          Positioned(
            left: -planta * 0.25,
            bottom: h * 0.06,
            width: planta,
            height: planta * 250 / 140,
            child: Opacity(
              opacity: noche ? 0.35 : 0.75,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
                child: Image.asset('assets/portada/d_planta_izq.png', fit: BoxFit.contain, excludeFromSemantics: true),
              ),
            ),
          ),
          Positioned(
            right: -planta * 0.15,
            top: h * 0.22,
            width: planta * 0.62,
            height: planta * 0.62 * 180 / 85,
            child: Opacity(
              opacity: noche ? 0.3 : 0.6,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Image.asset('assets/portada/d_planta_der.png', fit: BoxFit.contain, excludeFromSemantics: true),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

class _PintorConfort extends CustomPainter {
  _PintorConfort(this.color, this.noche);

  final Color color;
  final bool noche;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: noche
                ? const [Color(0xFF0B1E42), Color(0xFF0A1832), Color(0xFF060E1E)]
                // Azul noche y petróleo con zonas azul medio (medido en las
                // referencias: #0A3A53 arriba, #377497 entre paneles).
                : const [Color(0xFF061F33), Color(0xFF0A3A53), Color(0xFF1C5F86), Color(0xFF0D4462), Color(0xFF041827)],
            stops: noche ? null : const [0, 0.18, 0.5, 0.82, 1],
          ).createShader(r));
    // Destellos (bokeh) y halo luminoso superior derecho.
    final k = noche ? 0.35 : 1.0;
    for (final (x, y, rad, a) in [
      (0.85, 0.05, 0.55, 0.45),
      (0.10, 0.30, 0.30, 0.22),
      (0.70, 0.62, 0.35, 0.20),
      (0.30, 0.95, 0.40, 0.25),
    ]) {
      final c = Offset(s.width * x, s.height * y);
      final rr = s.shortestSide * rad;
      canvas.drawCircle(
          c,
          rr,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFF22E6FF).withValues(alpha: a * 0.55 * k),
              const Color(0xFF087DA5).withValues(alpha: a * 0.35 * k),
              const Color(0x00087DA5),
            ]).createShader(Rect.fromCircle(center: c, radius: rr)));
    }
    // Haces de luz diagonales suaves.
    for (final x in [0.18, 0.55, 0.82]) {
      final p = Path()
        ..moveTo(s.width * x, 0)
        ..lineTo(s.width * (x + 0.06), 0)
        ..lineTo(s.width * (x - 0.12), s.height)
        ..lineTo(s.width * (x - 0.20), s.height)
        ..close();
      canvas.drawPath(p, Paint()..color = Colors.white.withValues(alpha: 0.05 * k));
    }
    // Rejilla tecnológica tenue.
    final linea = Paint()
      ..color = Colors.white.withValues(alpha: noche ? 0.04 : 0.07)
      ..strokeWidth = 1;
    for (var x = 0.0; x < s.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), linea);
    }
    for (var y = 0.0; y < s.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), linea);
    }
    // Línea de pulso (ECG) tenue cruzando el fondo.
    final ecg = Path();
    final yb = s.height * 0.42;
    ecg.moveTo(0, yb);
    for (var x = 0.0; x < s.width; x += 160) {
      ecg
        ..lineTo(x + 60, yb)
        ..lineTo(x + 72, yb - 26)
        ..lineTo(x + 84, yb + 18)
        ..lineTo(x + 96, yb)
        ..lineTo(x + 160, yb);
    }
    canvas.drawPath(
        ecg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFF22E6FF).withValues(alpha: 0.10 * k));
    // Partículas.
    final rnd = math.Random(7);
    final pp = Paint();
    for (var i = 0; i < 60; i++) {
      pp.color = Colors.white.withValues(alpha: (0.15 + rnd.nextDouble() * 0.4) * k);
      canvas.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height), 0.6 + rnd.nextDouble() * 1.4, pp);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorConfort o) => o.color != color || o.noche != noche;
}

/// Panel de cristal claro de los interiores, con título en su color.
class PanelConfort extends StatelessWidget {
  const PanelConfort({
    super.key,
    required this.titulo,
    required this.icono,
    required this.color,
    required this.child,
    this.subtitulo,
    this.accion,
  });

  final String titulo;
  final String? subtitulo;
  final IconData icono;
  final Color color;
  final Widget child;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: decoracionPanel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2A78E4), Color(0xFF0A2F73)]),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                  boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.45), blurRadius: 8)],
                ),
                child: Icon(icono, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(titulo.toUpperCase(),
                          style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              letterSpacing: 0.2,
                              color: Color(0xFF092A43))),
                    ),
                    if (subtitulo != null)
                      Text(subtitulo!,
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF28536A))),
                  ],
                ),
              ),
              if (accion != null) accion!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Panel de cristal esmerilado del diseño: claro, con filo blanco y
/// resplandor cian alrededor.
BoxDecoration decoracionPanel({double radio = 20}) {
  final noche = estiloActual.modo == ModoVisual.nocturno;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radio),
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      // Vidrio azul hielo del diseño: #DDF8FF → #A9E3F3 → #73C9E2.
      colors: noche
          ? const [Color(0xF0142A52), Color(0xE80E2042)]
          : [
              const Color(0xFFDDF8FF).withValues(alpha: 0.96),
              const Color(0xFFBDE9F6).withValues(alpha: 0.94),
              const Color(0xFF9AD8EC).withValues(alpha: 0.93),
            ],
    ),
    border: Border.all(color: noche ? const Color(0x5529E8FF) : const Color(0xFFE9FCFF), width: 1.6),
    boxShadow: [
      BoxShadow(color: const Color(0xFF17DFFF).withValues(alpha: 0.55 * (estiloActual.resplandor ? 1 : 0.4)), blurRadius: 16),
      const BoxShadow(color: Color(0x66021422), blurRadius: 10, offset: Offset(0, 5)),
    ],
  );
}

/// Cristal claro de fichas, filas y botones dentro de los paneles (las
/// «píldoras» del diseño).
BoxDecoration decoracionCristal(Color color, {double radio = 20}) => BoxDecoration(
      borderRadius: BorderRadius.circular(radio),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: estiloActual.modo == ModoVisual.nocturno
            ? const [Color(0xFF1B3564), Color(0xFF142A52)]
            : const [Color(0xFFF4FCFF), Color(0xFFD5EEF8)],
      ),
      border: Border.all(color: const Color(0xFF8CC8DA), width: 1),
      boxShadow: const [BoxShadow(color: Color(0x140B2A5B), blurRadius: 4, offset: Offset(0, 2))],
    );

/// Píldora de valor (campo blanco con borde) como en el diseño.
BoxDecoration decoracionValor() => BoxDecoration(
      color: estiloActual.modo == ModoVisual.nocturno ? const Color(0xFF0E2042) : const Color(0xFFEFFBFF),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFF8CC8DA)),
    );

/// Ficha de dato (icono, etiqueta, valor y etiqueta de estado opcional).
class FichaDato extends StatelessWidget {
  const FichaDato({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.valor,
    required this.color,
    this.estado,
    this.colorEstado,
    this.alCompletar,
  });

  /// Texto para los datos que la app no tiene (nunca cifras inventadas).
  static const sinDatos = 'Sin datos';

  /// Acción para completar un dato ausente (p. ej. abrir Evolución).
  final VoidCallback? alCompletar;

  final IconData icono;
  final String etiqueta;
  final String valor;
  final Color color;
  final String? estado;
  final Color? colorEstado;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: decoracionCristal(color, radio: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Icon(icono, size: 18, color: color),
            const SizedBox(width: 5),
            Expanded(
              child: Text(etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF2B3F5C))),
            ),
          ]),
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: decoracionValor(),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(valor,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF092A43))),
            ),
          ),
          if (valor == sinDatos && alCompletar != null)
            TextButton.icon(
              onPressed: alCompletar,
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded),
              icon: Icon(Icons.add_circle_outline_rounded, size: 16, color: color),
              label: Text('Añadir', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
            ),
          if (estado != null) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                  color: colorEstado ?? color, borderRadius: BorderRadius.circular(20)),
              child: Text(estado!,
                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Menú de secciones de un apartado: columna lateral en tableta y fila de
/// cápsulas deslizable en el móvil (como el menú izquierdo del diseño).
class MenuApartado extends StatelessWidget {
  const MenuApartado({
    super.key,
    required this.color,
    required this.opciones,
    required this.seleccion,
    required this.alElegir,
  });

  final Color color;
  final List<(IconData, String)> opciones;
  final int seleccion;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Row(children: [
          for (var i = 0; i < opciones.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Builder(builder: (context) {
          final (icono, texto) = opciones[i];
          final activa = i == seleccion;
          return Semantics(
            button: true,
            selected: activa,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => alElegir(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: activa ? decoracionSeleccion(14) : decoracionCristal(color, radio: 14),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icono, size: 18, color: activa ? Colors.white : const Color(0xFF0E4FB8)),
                  const SizedBox(width: 6),
                  Text(texto,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: activa ? Colors.white : const Color(0xFF092A43))),
                ]),
              ),
            ),
          );
            }),
          ],
        ]),
      ),
    );
  }
}

/// Rejilla adaptable de fichas (2 columnas en el móvil, 4 en la tableta).
class RejillaFichas extends StatelessWidget {
  const RejillaFichas({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final columnas = r.maxWidth >= 560 ? 4 : 2;
      final ancho = (r.maxWidth - (columnas - 1) * 8) / columnas;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final c in children) SizedBox(width: ancho, child: c)],
      );
    });
  }
}

/// Disposición de un apartado como en el diseño: en tableta, columna
/// izquierda con la ilustración holográfica y el menú vertical, y el
/// contenido a la derecha; en el móvil, menú en fila deslizable arriba.
class DisposicionApartado extends StatelessWidget {
  const DisposicionApartado({
    super.key,
    required this.color,
    required this.opciones,
    required this.seleccion,
    required this.alElegir,
    required this.contenido,
    this.imagen,
    this.claveMenu,
  });

  final Color color;
  final List<(IconData, String)> opciones;
  final int seleccion;
  final ValueChanged<int> alElegir;
  final Widget contenido;

  /// Ilustración de la columna izquierda (solo en tableta).
  final String? imagen;
  final Key? claveMenu;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      if (r.maxWidth < 760) {
        return Column(children: [
          MenuApartado(key: claveMenu, color: color, opciones: opciones, seleccion: seleccion, alElegir: alElegir),
          Expanded(child: contenido),
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: r.maxWidth >= 1100 ? 270 : 240,
          child: SingleChildScrollView(
            key: claveMenu,
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // En móviles en horizontal (poco alto) se pliega la tarjeta
              // ilustrada para dejar sitio al menú y al contenido.
              if (imagen != null && MediaQuery.sizeOf(context).height >= 520) TarjetaHolograma(imagen: imagen!),
              for (var i = 0; i < opciones.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    button: true,
                    selected: i == seleccion,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => alElegir(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: i == seleccion ? decoracionSeleccion(16) : decoracionCristal(color, radio: 16),
                        child: Row(children: [
                          Icon(opciones[i].$1, color: i == seleccion ? Colors.white : const Color(0xFF0E4FB8), size: 26),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(opciones[i].$2,
                                style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                    color: i == seleccion ? Colors.white : const Color(0xFF092A43))),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(child: contenido),
      ]);
    });
  }
}

/// Selección del menú: azul intenso con filo y resplandor cian.
BoxDecoration decoracionSeleccion(double radio) => BoxDecoration(
      borderRadius: BorderRadius.circular(radio),
      gradient: const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E64D0), Color(0xFF0A2C70)]),
      border: Border.all(color: neonCian, width: 1.8),
      boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.55), blurRadius: 12)],
    );

/// Tarjeta oscura con la ilustración holográfica del apartado sobre una
/// plataforma de luz (columna izquierda del diseño).
class TarjetaHolograma extends StatelessWidget {
  const TarjetaHolograma({super.key, required this.imagen, this.alto = 190});
  final String imagen;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: alto,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const RadialGradient(
          center: Alignment(0, 0.4),
          radius: 0.9,
          colors: [Color(0xFF1C5FB8), Color(0xFF0A2558), Color(0xFF061736)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.5),
        boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.5), blurRadius: 14)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(alignment: Alignment.center, children: [
          // Plataforma de luz.
          Positioned(
            bottom: alto * 0.07,
            left: 22,
            right: 22,
            height: alto * 0.16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.elliptical(200, 40)),
                gradient: RadialGradient(colors: [neonCian.withValues(alpha: 0.85), neonCian.withValues(alpha: 0)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
            child: Image.asset(imagen, fit: BoxFit.contain, excludeFromSemantics: true),
          ),
        ]),
      ),
    );
  }
}

/// Marco común de los interiores (estilo del diseño de Perfil y Ajustes):
/// en tableta, columna izquierda con la tarjeta holográfica de la carpeta y
/// su descripción, y el contenido a la derecha; en el móvil, el contenido.
class MarcoApartado extends StatelessWidget {
  const MarcoApartado({super.key, required this.carpeta, required this.child});

  final Carpeta carpeta;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final panel = PanelInterior(carpeta: carpeta, child: child);
      // Móvil, o móvil en horizontal (poco alto): solo el panel de contenido.
      if (r.maxWidth < 760 || MediaQuery.sizeOf(context).height < 520) return panel;
      final c = carpeta;
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: r.maxWidth >= 1100 ? 270 : 240,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TarjetaHolograma(imagen: 'assets/portada/ilu_${c.name}.png'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: decoracionPanel(radio: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: decoracionSeleccion(14),
                    child: Row(children: [
                      Icon(c.icono, color: Colors.white, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(c.etiquetaCorta.toUpperCase(),
                            style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: Colors.white)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Text(c.descripcion, style: const TextStyle(fontSize: 13, color: Color(0xFF28536A))),
                ]),
              ),
            ]),
          ),
        ),
        Expanded(child: panel),
      ]);
    });
  }
}

/// Panel principal de cristal que agrupa el contenido de un apartado, con
/// su cabecera (icono y título), como los grupos de datos del diseño.
class PanelInterior extends StatelessWidget {
  const PanelInterior({super.key, required this.carpeta, required this.child});
  final Carpeta carpeta;
  final Widget child;

  static String tituloDe(Carpeta c) => switch (c) {
        Carpeta.informes => 'Analíticas y documentos clínicos',
        Carpeta.dietaActual => 'Plan del mes en curso',
        Carpeta.misDietas => 'Archivo mensual de planes',
        Carpeta.suplementacion => 'Evaluación de suplementos',
        Carpeta.evolucion => 'Mediciones y progreso',
        Carpeta.compra => 'Lista de la compra del plan',
        _ => c.titulo,
      };

  @override
  Widget build(BuildContext context) {
    // En el móvil, panel compacto sin cabecera (el título ya está en la
    // barra superior) para no restar espacio al contenido.
    final t = MediaQuery.sizeOf(context);
    if (t.width < 760 || t.height < 520) {
      return Container(
        margin: const EdgeInsets.fromLTRB(6, 6, 6, 4),
        decoration: decoracionPanel(radio: 20),
        child: ClipRRect(borderRadius: BorderRadius.circular(19), child: child),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: decoracionPanel(radio: 22),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(
                      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A78E4), Color(0xFF0A2F73)]),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                  boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.45), blurRadius: 8)],
                ),
                child: Icon(carpeta.icono, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(tituloDe(carpeta).toUpperCase(),
                      style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          letterSpacing: 0.2,
                          color: Color(0xFF092A43))),
                ),
              ),
            ]),
          ),
          Container(height: 1.2, color: const Color(0xFF7FD4EA)),
          Expanded(child: child),
        ]),
      ),
    );
  }
}

/// Fila de ajuste del diseño: píldora clara con icono y etiqueta a la
/// izquierda y el control (campo, desplegable o interruptor) a la derecha.
/// En pantallas estrechas el control pasa debajo de la etiqueta.
class FilaAjuste extends StatelessWidget {
  const FilaAjuste({super.key, required this.icono, required this.etiqueta, required this.control, this.nota});

  final IconData icono;
  final String etiqueta;
  final Widget control;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    final titulo = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icono, color: const Color(0xFF0E4FB8), size: 22),
      const SizedBox(width: 10),
      Flexible(
        child: Text(etiqueta,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF092A43))),
      ),
    ]);
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      constraints: const BoxConstraints(minHeight: 52),
      decoration: decoracionCristal(neonCian, radio: 14),
      child: LayoutBuilder(builder: (context, r) {
        final ancha = r.maxWidth >= 430;
        final cuerpo = ancha
            ? Row(children: [
                Expanded(flex: 4, child: titulo),
                const SizedBox(width: 8),
                Expanded(flex: 6, child: control),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.only(top: 4, bottom: 6), child: titulo),
                control,
              ]);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          cuerpo,
          if (nota != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(nota!, style: const TextStyle(fontSize: 11, color: Color(0xFF28536A))),
            ),
        ]);
      }),
    );
  }
}

/// Envuelve un interruptor u otra fila en la píldora clara del diseño.
Widget pildora(Widget hijo) => Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: decoracionCristal(neonCian, radio: 14),
      child: hijo,
    );


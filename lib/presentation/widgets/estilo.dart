import 'package:material_ui/material_ui.dart';

import '../../application/ajustes/servicio_ajustes.dart';
import '../tema/carpetas.dart';
import '../tema/tokens.dart';
import 'iconos_color.dart';

export 'iconos_color.dart';

/// Piezas visuales comunes del estilo NUTRIAPP: portada futurista (fondo azul
/// profundo con neón) e interiores «confort visual» (paneles de cristal claro
/// teñidos con el color de cada carpeta).

const Color neonCian = Color(0xFF3FE0FF);
const Color neonVerde = Color(0xFF7CFF4F);
const Color azulNoche = Color(0xFF071A3A);

/// Preferencias visuales vigentes (Ajustes → Apariencia). La app entera se
/// reconstruye al cambiarlas.
PreferenciasVisuales estiloActual = const PreferenciasVisuales();

/// UX-03: texto legible sobre paneles según modo (nocturno = claro).
Color get colorTextoPanel => estiloActual.modo == ModoVisual.nocturno
    ? const Color(0xFFEAF6FF)
    : const Color(0xFF092A43);
Color get colorTextoPanelSecundario => estiloActual.modo == ModoVisual.nocturno
    ? const Color(0xFFB9D9EE)
    : const Color(0xFF28536A);

/// RA3-UX-01: ¿estamos en nocturno? Una sola fuente para superficies.
bool get esNocturno => estiloActual.modo == ModoVisual.nocturno;

/// RA3-UX-01: superficie pastel clara del diseño diurno convertida a su
/// equivalente nocturno (mismo matiz, oscurecida hacia el azul noche).
/// El texto [colorTextoPanel] sobre el resultado supera AA (≥4,5:1);
/// antes estas superficies quedaban blancas/pastel con texto blanco.
Color fondoSuave(Color claro) =>
    esNocturno ? Color.lerp(claro, const Color(0xFF0E2042), 0.84)! : claro;

/// RA3-UX-01: superficie principal de ficha/tarjeta interior.
Color get colorSuperficieFicha =>
    esNocturno ? const Color(0xFF142A52) : Colors.white;

/// RA3-UX-01: borde de ficha interior legible en ambos modos.
Color get colorBordeFicha =>
    esNocturno ? const Color(0xFF2E5A8C) : const Color(0xFFC9DCF0);

/// RA3-UX-01: color de acento (grupo, estado) oscurecido/aclarado para
/// que como TEXTO sobre [fondoSuave]/ficha supere AA en ambos modos.
Color acentoTexto(Color acento) => esNocturno
    ? Color.lerp(acento, Colors.white, 0.45)!
    : Color.lerp(acento, Colors.black, 0.28)!;

/// RA3-UX-11: lista virtualizada de verdad: los elementos se
/// construyen solo cuando entran en pantalla (ListView.builder con
/// cierres), no todos al abrir la carpeta.
Widget listaVirtualizada({
  required List<Widget Function()> elementos,
  EdgeInsetsGeometry padding = const EdgeInsets.all(16),
}) =>
    ListView.builder(
      padding: padding,
      itemCount: elementos.length,
      itemBuilder: (context, i) => elementos[i](),
    );

double get _brillo =>
    estiloActual.resplandor ? 0.35 + 0.65 * estiloActual.intensidad : 0.0;

/// Marca: hojas, «NUTRIAPP», línea de pulso con «IA» y lema opcional.
class LogoNutriapp extends StatelessWidget {
  const LogoNutriapp({
    super.key,
    this.escala = 1,
    this.lema = false,
    this.sobreOscuro = true,
  });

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
                  Text(
                    'NUTRI',
                    style: TextStyle(
                      fontSize: 26 * e,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: colorNutri,
                      letterSpacing: 0.5,
                      shadows: [
                        Shadow(
                          color: neonCian.withValues(
                            alpha: sobreOscuro ? 0.7 : 0.25,
                          ),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                  ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Color(0xFFC8FF4A), Color(0xFF2FD04A)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ).createShader(r),
                    child: Text(
                      'APP',
                      style: TextStyle(
                        fontSize: 26 * e,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: Colors.white,
                        letterSpacing: 0.5,
                        shadows: [
                          Shadow(
                            color: neonVerde.withValues(alpha: 0.6),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 3 * e),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(
                  size: Size(44 * e, 12 * e),
                  painter: const _Pulso(),
                ),
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 4 * e),
                  padding: EdgeInsets.symmetric(
                    horizontal: 6 * e,
                    vertical: 1 * e,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5 * e),
                    border: Border.all(color: neonCian, width: 1.2),
                    color: azulNoche.withValues(
                      alpha: sobreOscuro ? 0.5 : 0.85,
                    ),
                  ),
                  child: Text(
                    'IA',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 10 * e,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Transform.flip(
                  flipX: true,
                  child: CustomPaint(
                    size: Size(44 * e, 12 * e),
                    painter: const _Pulso(),
                  ),
                ),
              ],
            ),
            if (lema) ...[
              SizedBox(height: 4 * e),
              Text(
                'Nutrición Inteligente y Personalizada',
                style: TextStyle(
                  color: sobreOscuro
                      ? Colors.white.withValues(alpha: 0.9)
                      : const Color(0xFF28536A),
                  fontSize: 11 * e,
                  fontWeight: FontWeight.w600,
                ),
              ),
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
            end: Alignment.bottomCenter,
          ).createShader(Rect.fromLTWH(-l, -l, 2 * l, l)),
      );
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
    canvas.drawPath(
      p,
      paint..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawPath(p, paint..maskFilter = null);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.6 * _brillo),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Icon(
                    icono,
                    color: sobreOscuro ? Colors.white : colorTextoPanel,
                    size: tam * 0.52,
                    shadows: [Shadow(color: color, blurRadius: 8)],
                  ),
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
                        boxShadow: const [
                          BoxShadow(color: Color(0xAAFF2D3D), blurRadius: 6),
                        ],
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
          painter: _PintorCarpeta(
            carpeta.colorClaro,
            carpeta.colorOscuro,
            destacada,
            _brillo,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              8,
              destacada ? 24 : 20,
              8,
              destacada ? 10 : 8,
            ),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      carpeta.imagen,
                      cacheWidth: 640, // tamaño de la carpeta, no 1280 px
                      fit: BoxFit.cover,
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
                        fontStyle:
                            destacada ? FontStyle.italic : FontStyle.normal,
                        shadows: const [
                          Shadow(
                            color: Color(0xAA000000),
                            blurRadius: 4,
                            offset: Offset(0, 1.5),
                          ),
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
      ..quadraticBezierTo(
        s.width * 0.08 + anchoPest - pest * 0.3,
        0,
        s.width * 0.08 + anchoPest,
        pest,
      )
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
      Rect.fromCenter(
        center: Offset(s.width / 2, s.height + 7),
        width: s.width * 0.86,
        height: 14,
      ),
      Paint()
        ..color = const Color(0x99000814)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      forma.shift(const Offset(0, 8)),
      Paint()
        ..color = const Color(0x8C000814)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Resplandor exterior (según Ajustes → intensidad de efectos).
    if (brillo > 0) {
      canvas.drawPath(
        forma,
        Paint()
          ..color = claro.withValues(alpha: (destacada ? 0.85 : 0.65) * brillo)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, destacada ? 14 : 9),
      );
    }
    // Cristal del color de la carpeta.
    canvas.drawPath(
      forma,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(claro, Colors.white, 0.22)!, claro, oscuro],
          stops: const [0, 0.4, 1],
        ).createShader(r),
    );
    // Brillo superior (efecto cristal).
    canvas.save();
    canvas.clipPath(forma);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, s.width, s.height * 0.45),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.35),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, s.width, s.height * 0.45)),
    );
    canvas.restore();
    // Borde de neón.
    final borde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = destacada ? 2.8 : 2.2
      ..color = Color.lerp(claro, Colors.white, 0.55)!;
    canvas.drawPath(
      forma,
      borde..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(forma, borde..maskFilter = null);
  }

  @override
  bool shouldRepaint(covariant _PintorCarpeta o) =>
      o.claro != claro ||
      o.oscuro != oscuro ||
      o.destacada != destacada ||
      o.brillo != brillo;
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
          child: Stack(
            children: [
              const Align(
                alignment: Alignment.bottomCenter,
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'ANALIZAR ALIMENTOS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: neonCian, blurRadius: 6)],
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, -0.35),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: const Color(0xCC0A2A5E),
                    border: Border.all(color: neonCian, width: 1.6),
                    boxShadow: [
                      BoxShadow(
                        color: neonCian.withValues(alpha: 0.7),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  child: const ExcludeSemantics(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.memory_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'IA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: neonCian, blurRadius: 8)],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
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
          colors: [
            neonCian.withValues(alpha: 0.28),
            neonCian.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTRB(0, 0, s.width, base)),
    );
    // Disco del pedestal.
    final disco = Rect.fromCenter(
      center: Offset(cx, base),
      width: s.width * 0.82,
      height: s.height * 0.22,
    );
    canvas.drawOval(
      disco.shift(const Offset(0, 6)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF5A6E8C), Color(0xFFDCE8F5), Color(0xFF5A6E8C)],
        ).createShader(disco),
    );
    canvas.drawOval(disco, Paint()..color = const Color(0xFF0B2350));
    final anillo = Paint()
      ..style = PaintingStyle.stroke
      ..color = neonCian
      ..strokeWidth = 2;
    canvas.drawOval(
      disco,
      anillo..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawOval(disco, anillo..maskFilter = null);
    canvas.drawOval(
      disco.deflate(disco.height * 0.18),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = neonCian.withValues(alpha: 0.6)
        ..strokeWidth = 1.2,
    );
    // Anillo flotante.
    final flotante = Rect.fromCenter(
      center: Offset(cx, s.height * 0.32),
      width: s.width * 0.9,
      height: s.height * 0.16,
    );
    canvas.drawOval(
      flotante,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = neonCian.withValues(alpha: 0.55)
        ..strokeWidth = 1.4
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
              IconoColor(icono, tam: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        titulo.toUpperCase(),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          letterSpacing: 0.2,
                          color: colorTextoPanel,
                        ),
                      ),
                    ),
                    if (subtitulo != null)
                      Text(
                        subtitulo!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorTextoPanelSecundario,
                        ),
                      ),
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
    border: Border.all(
      color: noche ? const Color(0x5529E8FF) : const Color(0xFFE9FCFF),
      width: 1.6,
    ),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF17DFFF)
            .withValues(alpha: 0.55 * (estiloActual.resplandor ? 1 : 0.4)),
        blurRadius: 16,
      ),
      const BoxShadow(
        color: Color(0x66021422),
        blurRadius: 10,
        offset: Offset(0, 5),
      ),
    ],
  );
}

/// Cristal claro de fichas, filas y botones dentro de los paneles (las
/// «píldoras» del diseño).
BoxDecoration decoracionCristal(Color color, {double radio = 20}) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(radio),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: estiloActual.modo == ModoVisual.nocturno
            ? const [Color(0xFF1B3564), Color(0xFF142A52)]
            : const [Color(0xFFF4FCFF), Color(0xFFD5EEF8)],
      ),
      border: Border.all(color: const Color(0xFF8CC8DA), width: 1),
      boxShadow: const [
        BoxShadow(
          color: Color(0x140B2A5B),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    );

/// Píldora de valor (campo blanco con borde) como en el diseño.
BoxDecoration decoracionValor() => BoxDecoration(
      color: estiloActual.modo == ModoVisual.nocturno
          ? const Color(0xFF0E2042)
          : const Color(0xFFEFFBFF),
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
          Row(
            children: [
              IconoTono(icono, tam: 19),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colorTextoPanelSecundario,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: decoracionValor(),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                valor,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: colorTextoPanel,
                ),
              ),
            ),
          ),
          if (valor == sinDatos && alCompletar != null)
            TextButton.icon(
              onPressed: alCompletar,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: Icon(
                Icons.add_circle_outline_rounded,
                size: 16,
                color: color,
              ),
              label: Text(
                'Añadir',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          if (estado != null) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colorEstado ?? color,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                estado!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Menú de secciones de un apartado: columna lateral en tableta y fila de
/// cápsulas deslizable en el móvil (como el menú izquierdo del diseño).
class MenuApartado extends StatefulWidget {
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

  /// Alto de la fila de pestañas (pastillas de 54 dp con su margen).
  static const alto = 76.0;

  @override
  State<MenuApartado> createState() => _MenuApartadoState();
}

/// Pestañas superiores como botones tecnológicos completos: icono de color
/// en placa, etiqueta entera, área táctil de toda la pastilla, estado activo
/// azul intenso con doble filo cian y halo, y fundido en el borde derecho
/// que indica que hay más pestañas al deslizar.
class _MenuApartadoState extends State<MenuApartado> {
  final _claves = <int, GlobalKey<State<StatefulWidget>>>{};
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(MenuApartado old) {
    super.didUpdateWidget(old);
    if (old.seleccion != widget.seleccion) _mostrarActiva();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _mostrarActiva(animar: false),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _mostrarActiva({bool animar = true}) {
    final c = _claves[widget.seleccion]?.currentContext;
    if (c == null || !mounted) return;
    Scrollable.ensureVisible(
      c,
      alignment: 0.3,
      duration: animar ? const Duration(milliseconds: 300) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MenuApartado.alto,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (b) => const LinearGradient(
          colors: [Colors.white, Colors.white, Color(0x33FFFFFF)],
          stops: [0, 0.90, 1],
        ).createShader(b),
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 11, 28, 11),
          child: Row(
            children: [
              for (var i = 0; i < widget.opciones.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                KeyedSubtree(
                  key: _claves.putIfAbsent(i, () => GlobalKey()),
                  child: _Pestana(
                    icono: widget.opciones[i].$1,
                    texto: widget.opciones[i].$2,
                    activa: i == widget.seleccion,
                    alPulsar: () => widget.alElegir(i),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Pestana extends StatelessWidget {
  const _Pestana({
    required this.icono,
    required this.texto,
    required this.activa,
    required this.alPulsar,
  });

  final IconData icono;
  final String texto;
  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(27);
    return Semantics(
      button: true,
      selected: activa,
      label: texto,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          height: 54,
          decoration: activa
              ? BoxDecoration(
                  borderRadius: radio,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF2370E0), Color(0xFF0A2C70)],
                  ),
                  border: Border.all(color: neonCian, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: neonCian.withValues(alpha: 0.6),
                      blurRadius: 14,
                    ),
                    const BoxShadow(
                      color: Color(0xFF8CF3FF),
                      spreadRadius: 1.2,
                    ),
                  ],
                )
              : BoxDecoration(
                  borderRadius: radio,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFF4FCFF), Color(0xFFCDEFFA)],
                  ),
                  border: Border.all(
                    color: const Color(0xFF7FD6EE),
                    width: 1.3,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33031522),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
          child: InkWell(
            borderRadius: radio,
            onTap: alPulsar,
            splashColor: neonCian.withValues(alpha: 0.35),
            highlightColor: neonCian.withValues(alpha: 0.18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 20, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconoColor(icono, tam: 38),
                  const SizedBox(width: 12),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Text(
                      texto,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                        color: activa ? Colors.white : colorTextoPanel,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
    return LayoutBuilder(
      builder: (context, r) {
        final columnas = r.maxWidth >= 560 ? 4 : 2;
        final ancho = (r.maxWidth - (columnas - 1) * 8) / columnas;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in children) SizedBox(width: ancho, child: c),
          ],
        );
      },
    );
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
    return LayoutBuilder(
      builder: (context, r) {
        if (r.maxWidth < Tokens.anchoTableta) {
          return Column(
            children: [
              MenuApartado(
                key: claveMenu,
                color: color,
                opciones: opciones,
                seleccion: seleccion,
                alElegir: alElegir,
              ),
              Expanded(child: contenido),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: r.maxWidth >= Tokens.anchoAncho ? 240 : 210,
              child: SingleChildScrollView(
                key: claveMenu,
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // En móviles en horizontal (poco alto) se pliega la tarjeta
                    // ilustrada para dejar sitio al menú y al contenido.
                    if (imagen != null &&
                        MediaQuery.sizeOf(context).height >= 520)
                      TarjetaHolograma(imagen: imagen!),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: i == seleccion
                                  ? decoracionSeleccion(16)
                                  : decoracionCristal(color, radio: 16),
                              child: Row(
                                children: [
                                  IconoColor(opciones[i].$1, tam: 36),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      opciones[i].$2,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                        color: i == seleccion
                                            ? Colors.white
                                            : colorTextoPanel,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: contenido),
          ],
        );
      },
    );
  }
}

/// Selección del menú: azul intenso con filo y resplandor cian.
BoxDecoration decoracionSeleccion(double radio) => BoxDecoration(
      borderRadius: BorderRadius.circular(radio),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1E64D0), Color(0xFF0A2C70)],
      ),
      border: Border.all(color: neonCian, width: 1.8),
      boxShadow: [
        BoxShadow(color: neonCian.withValues(alpha: 0.55), blurRadius: 12),
      ],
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
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(color: neonCian.withValues(alpha: 0.5), blurRadius: 14),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Plataforma de luz.
            Positioned(
              bottom: alto * 0.07,
              left: 22,
              right: 22,
              height: alto * 0.16,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(
                    Radius.elliptical(200, 40),
                  ),
                  gradient: RadialGradient(
                    colors: [
                      neonCian.withValues(alpha: 0.85),
                      neonCian.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            // Imagen IA de la carpeta a toda la tarjeta.
            Positioned.fill(
              child: Image.asset(
                imagen,
                cacheWidth: 900,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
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
    return LayoutBuilder(
      builder: (context, r) {
        final esTableta = r.maxWidth >= Tokens.anchoTableta &&
            MediaQuery.sizeOf(context).height >= 520;
        final anchoLateral =
            esTableta ? (r.maxWidth >= Tokens.anchoAncho ? 240.0 : 210.0) : 0.0;
        // UX-18: contenido con ancho máximo legible (sin estirarse a
        // toda la tableta), alineado arriba con altura completa.
        final anchoPanel =
            (r.maxWidth - anchoLateral).clamp(0.0, Tokens.anchoMaximoContenido);
        final panel = Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: anchoPanel,
            height: r.maxHeight,
            child: PanelInterior(carpeta: carpeta, child: child),
          ),
        );
        // Móvil, o móvil en horizontal (poco alto): solo el panel de contenido.
        if (!esTableta || r.maxWidth < 760) return panel;
        final c = carpeta;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: anchoLateral, // UX-18: menos decoración, más contenido
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TarjetaHolograma(
                      imagen: 'assets/portada/esc_${c.name}.jpg',
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: decoracionPanel(radio: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: decoracionCristal(neonCian,
                                radio: 14), // UX-18: rótulo, no botón
                            child: Row(
                              children: [
                                Icon(c.icono, color: Colors.white, size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    c.etiquetaCorta.toUpperCase(),
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            c.descripcion,
                            style: TextStyle(
                              fontSize: 13,
                              color: colorTextoPanelSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: panel),
          ],
        );
      },
    );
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF2A78E4), Color(0xFF0A2F73)],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.85),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: neonCian.withValues(alpha: 0.45),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Icon(carpeta.icono, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        tituloDe(carpeta).toUpperCase(),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          letterSpacing: 0.2,
                          color: colorTextoPanel,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(height: 1.2, color: const Color(0xFF7FD4EA)),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Fila de ajuste del diseño: píldora clara con icono y etiqueta a la
/// izquierda y el control (campo, desplegable o interruptor) a la derecha.
/// En pantallas estrechas el control pasa debajo de la etiqueta.
class FilaAjuste extends StatelessWidget {
  const FilaAjuste({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.control,
    this.nota,
  });

  final IconData icono;
  final String etiqueta;
  final Widget control;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    final titulo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconoTono(icono, tam: 24),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            etiqueta,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: colorTextoPanel,
            ),
          ),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      constraints: const BoxConstraints(minHeight: 52),
      decoration: decoracionCristal(neonCian, radio: 14),
      child: LayoutBuilder(
        builder: (context, r) {
          final ancha = r.maxWidth >= 430;
          final cuerpo = ancha
              ? Row(
                  children: [
                    Expanded(flex: 4, child: titulo),
                    const SizedBox(width: 8),
                    Expanded(flex: 6, child: control),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 6),
                      child: titulo,
                    ),
                    control,
                  ],
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cuerpo,
              if (nota != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    nota!,
                    style: TextStyle(
                      fontSize: 11,
                      color: colorTextoPanelSecundario,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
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

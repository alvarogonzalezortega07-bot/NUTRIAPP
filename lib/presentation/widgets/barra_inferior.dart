import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'estilo.dart';
import 'iconos_barra.dart';

/// Barra inferior de cristal con los siete apartados de la portada y el
/// botón INICIO central (casa de neón), igual en la portada y en los
/// interiores, como en el diseño de referencia.
class BarraInferior extends StatelessWidget {
  const BarraInferior({
    super.key,
    required this.activa,
    required this.alSeleccionar,
  });

  final Carpeta activa;
  final ValueChanged<Carpeta> alSeleccionar;

  /// Alto de la barra según la pantalla: más compacta en móviles en
  /// horizontal y mayor en tabletas.
  static double altoPara(Size s) =>
      s.height < 520 ? 56 : (s.shortestSide * 0.17).clamp(66.0, 92.0);

  @override
  Widget build(BuildContext context) {
    final alto = altoPara(MediaQuery.sizeOf(context));
    final portada = activa == Carpeta.inicio;
    Widget elemento(Carpeta c) => Expanded(
          flex: 10,
          child: _Elemento(
            key: Key('barra_${c.name}'),
            carpeta: c,
            alto: alto,
            activa: c == activa || (c == Carpeta.perfil && activa == Carpeta.evolucion),
            alPulsar: () => alSeleccionar(c),
          ),
        );
    return DecoratedBox(
      // La barra flota sobre el fondo común del ecosistema (también en los
      // interiores), con una base oscura que la separa del contenido.
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00040E24), Color(0xCC040E24)],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(6, alto * 0.10, 6, 6),
          child: SizedBox(
            height: alto,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: CustomPaint(painter: _PintorBarra(alto))),
              Row(
                children: [
                  for (final c in Carpeta.barraIzquierda) elemento(c),
                  Expanded(
                    flex: 11,
                    child: _BotonInicio(
                        alto: alto,
                        activa: portada,
                        alPulsar: () => alSeleccionar(Carpeta.inicio)),
                  ),
                  for (final c in Carpeta.barraDerecha) elemento(c),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Cristal de la barra con borde de neón en degradado (naranja, cian y
/// verde) y resplandor, como la barra holográfica del diseño.
class _PintorBarra extends CustomPainter {
  _PintorBarra(this.alto);
  final double alto;

  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(alto * 0.36));
    // Como el diseño: filo cian luminoso con resplandor ámbar en los extremos.
    const neon = LinearGradient(
      colors: [
        Color(0xFFFFB347),
        Color(0xFF3FE6FF),
        Color(0xFF8CF3FF),
        Color(0xFF3FE6FF),
        Color(0xFFFFB347),
      ],
      stops: [0.0, 0.16, 0.5, 0.84, 1.0],
    );
    final rect = Offset.zero & s;
    canvas.drawRRect(
        r,
        Paint()
          ..shader = neon.createShader(rect)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, alto * 0.18));
    canvas.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xE6145A9E), Color(0xF00A2D5E), Color(0xF5061B3B)],
          ).createShader(rect));
    // Brillo superior del cristal.
    canvas.save();
    canvas.clipRRect(r);
    final banda = Rect.fromLTWH(0, 0, s.width, s.height * 0.42);
    canvas.drawRect(
        banda,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.18), Colors.white.withValues(alpha: 0)],
          ).createShader(banda));
    canvas.restore();
    canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..shader = neon.createShader(rect));
    canvas.drawRRect(
        r.deflate(2.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(covariant _PintorBarra o) => o.alto != alto;
}

/// Icono Material de referencia de cada carpeta (accesibilidad y pruebas);
/// la barra dibuja la versión colorida de [IconoBarraColor].
IconData iconoBarra(Carpeta c) => switch (c) {
      Carpeta.perfil => Icons.accessibility_new_rounded, // cuerpo / composición
      Carpeta.informes => Icons.monitor_heart_rounded, // informes clínicos
      Carpeta.suplementacion => Icons.medication_liquid_rounded, // suplementos
      Carpeta.dietaActual => Icons.restaurant_rounded, // plato: cubiertos 🥗
      Carpeta.misDietas => Icons.menu_book_rounded, // recetario
      Carpeta.evolucion => Icons.trending_up_rounded, // progreso
      Carpeta.compra => Icons.shopping_basket_rounded,
      Carpeta.inicio => Icons.home_rounded,
    };

class _Elemento extends StatelessWidget {
  const _Elemento({
    super.key,
    required this.carpeta,
    required this.alto,
    required this.activa,
    required this.alPulsar,
  });

  final Carpeta carpeta;
  final double alto;
  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final c = carpeta;
    return Semantics(
      button: true,
      selected: activa,
      label: c.etiquetaCorta,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: alPulsar,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: activa
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: c.colorClaro.withValues(alpha: 0.18),
                  border: Border.all(color: c.colorClaro, width: 1.4),
                  boxShadow: [BoxShadow(color: c.colorClaro.withValues(alpha: 0.55), blurRadius: 10)],
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icono propio, colorido y luminoso, ligado al contenido de la
              // carpeta, sobre una tesela de cristal oscuro de su color (los
              // colores del icono resaltan). Vectorial: sin imágenes que
              // decodificar y nítido a cualquier tamaño.
              Container(
                key: Key('icono_barra_${c.name}'),
                height: alto * 0.46,
                width: alto * 0.46 * 1.22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(alto * 0.12),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(c.colorOscuro, const Color(0xFF020A1C), 0.35)!,
                      Color.lerp(c.colorOscuro, const Color(0xFF020A1C), 0.72)!,
                    ],
                  ),
                  border: Border.all(
                      color: activa ? Color.lerp(c.colorClaro, Colors.white, 0.35)! : c.colorClaro.withValues(alpha: 0.75),
                      width: activa ? 1.8 : 1.1),
                ),
                padding: EdgeInsets.all(alto * 0.025),
                alignment: Alignment.center,
                child: IconoBarraColor(carpeta: c, tamano: alto * 0.41, activo: activa),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  alto < 60 ? c.etiquetaCorta : c.etiquetaBarra,
                  textAlign: TextAlign.center,
                  maxLines: alto < 60 ? 1 : 2,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: (alto * 0.118).clamp(8.0, 11.5),
                    height: 1.05,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 3)],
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

/// Botón INICIO central: casa de neón en un pulsador de cristal que
/// sobresale de la barra.
class _BotonInicio extends StatelessWidget {
  const _BotonInicio({required this.alto, required this.activa, required this.alPulsar});

  final double alto;
  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activa,
      label: 'Inicio',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('barra_inicio'),
        behavior: HitTestBehavior.opaque,
        onTap: alPulsar,
        child: OverflowBox(
          maxHeight: alto * 1.32,
          alignment: Alignment.bottomCenter,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            scale: activa ? 1.06 : 1.0,
            child: Container(
              width: alto * 1.08,
              height: alto * 1.22,
              margin: EdgeInsets.only(bottom: alto * 0.04),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(alto * 0.26),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF2A6FD0), Color(0xFF0E3478)],
                ),
                border: Border.all(color: const Color(0xFF9FF4FF), width: 2.2),
                boxShadow: [
                  BoxShadow(color: neonCian.withValues(alpha: activa ? 0.9 : 0.55), blurRadius: activa ? 22 : 14),
                  BoxShadow(color: neonCian.withValues(alpha: 0.35), blurRadius: 3, spreadRadius: 1),
                ],
              ),
              padding: EdgeInsets.all(alto * 0.08),
              child: FittedBox(
                child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/barra/inicio.png',
                      height: 38,
                      filterQuality: FilterQuality.medium,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                      errorBuilder: (context, error, pila) => const Icon(Icons.home_outlined,
                          color: Colors.white, size: 34, shadows: [Shadow(color: neonCian, blurRadius: 10)])),
                  const Text('INICIO',
                      style: TextStyle(
                          fontFamily: 'Montserrat',
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: neonCian, blurRadius: 6)])),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

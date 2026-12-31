import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'iconos_barra.dart';

/// Barra inferior de cristal con los siete apartados de la portada y el
/// botón INICIO central (casa de neón), igual en la portada y en los
/// interiores, como en el diseño de referencia.
/// Color de los títulos de la barra: el azul marino de la referencia.
const tituloBarra = Color(0xFF071060);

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
    final tamano = MediaQuery.sizeOf(context);
    // RA3-UX-07: la barra crece con la escala de texto para que las
    // etiquetas no se truncen (a escala 1, alto idéntico al diseño).
    final escala = MediaQuery.textScalerOf(context).scale(1);
    final alto = altoPara(tamano) * escala.clamp(1.0, 1.8);
    final portada = activa == Carpeta.inicio;
    Widget elemento(Carpeta c, double ancho) => SizedBox(
          width: ancho,
          child: _Elemento(
            key: Key('barra_${c.name}'),
            carpeta: c,
            alto: alto,
            // UX-06: cada apartado marca solo el suyo (evolución ya no
            // marca perfil como activa).
            activa: c == activa,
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
          // UX-06: ocho destinos; margen mínimo para que cada objetivo
          // alcance 48 dp en pantallas de 390 dp.
          padding: EdgeInsets.fromLTRB(2, alto * 0.10, 2, 6),
          child: SizedBox(
            height: alto,
            child: LayoutBuilder(
              builder: (context, r) {
                // RA3-UX-07: ocho destinos a ≥48 dp. Si la pantalla no
                // da para 8×48, la barra se desplaza en horizontal en
                // vez de encoger los objetivos por debajo de 48 dp.
                final ancho = (r.maxWidth / 8).clamp(48.0, double.infinity);
                final fila = SizedBox(
                  width: ancho * 8,
                  height: alto,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: _PintorBarra(alto)),
                      ),
                      Row(
                        children: [
                          for (final c in Carpeta.barraIzquierda)
                            elemento(c, ancho),
                          SizedBox(
                            width: ancho,
                            child: _BotonInicio(
                              alto: alto,
                              activa: portada,
                              alPulsar: () => alSeleccionar(Carpeta.inicio),
                            ),
                          ),
                          for (final c in Carpeta.barraDerecha)
                            elemento(c, ancho),
                        ],
                      ),
                    ],
                  ),
                );
                if (ancho * 8 <= r.maxWidth + 0.5) return fila;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: fila,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Cristal claro de la barra con filo blanco luminoso, como la referencia.
class _PintorBarra extends CustomPainter {
  _PintorBarra(this.alto);
  final double alto;

  @override
  void paint(Canvas canvas, Size s) {
    // Como la referencia del usuario: cristal azul cielo muy claro, filo
    // blanco luminoso y resplandor suave alrededor.
    final r = RRect.fromRectAndRadius(
      Offset.zero & s,
      Radius.circular(alto * 0.30),
    );
    final rect = Offset.zero & s;
    canvas.drawRRect(
      r,
      Paint()
        ..color = const Color(0xCCE8FBFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.outer, alto * 0.16),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD6F2FE), Color(0xFFC8EEFD), Color(0xFFBCE9FB)],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRRect(r);
    final banda = Rect.fromLTWH(0, 0, s.width, s.height * 0.45);
    canvas.drawRect(
      banda,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(banda),
    );
    canvas.restore();
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xF2FFFFFF),
    );
    canvas.drawRRect(
      r.deflate(2.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x6688D8F5),
    );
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
      // Sin recuadro: al pulsar solo aparece el color de la carpeta como halo
      // de luz detrás del icono (y en el título); la onda táctil es circular.
      child: InkWell(
        customBorder: const CircleBorder(),
        splashColor: c.colorClaro.withValues(alpha: 0.30),
        highlightColor: Colors.transparent,
        onTap: alPulsar,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          scale: activa ? 1.08 : 1.0,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icono de la referencia del usuario, con su pedestal.
              SizedBox(
                key: Key('icono_barra_${c.name}'),
                height: alto * 0.66,
                width: alto * 0.66,
                child: IconoBarraColor(
                  carpeta: c,
                  tamano: alto * 0.66,
                  activo: activa,
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Text(
                  alto < 60 ? c.etiquetaCorta : c.etiquetaBarra,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  maxLines: alto < 60 ? 1 : 2,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: (alto * 0.118).clamp(11.5, 12.5),
                    height: 1.05,
                    color: tituloBarra,
                    fontWeight: FontWeight.w900,
                    shadows: [
                      const Shadow(color: Color(0xB3FFFFFF), blurRadius: 3),
                      if (activa) Shadow(color: c.colorClaro, blurRadius: 9),
                    ],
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
  const _BotonInicio({
    required this.alto,
    required this.activa,
    required this.alPulsar,
  });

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
      // UX2-09: InkWell da foco de teclado y activación con Enter/Espacio.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('barra_inicio'),
          customBorder: const CircleBorder(),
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
                padding: EdgeInsets.all(alto * 0.02),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Expanded(
                      child: IconoBarraColor(
                        key: const Key('icono_barra_inicio'),
                        carpeta: Carpeta.inicio,
                        tamano: alto * 0.98,
                        activo: activa,
                      ),
                    ),
                    // Rótulo en píldora verde luminosa, como la referencia.
                    Container(
                      key: const Key('pildora_inicio'),
                      padding: EdgeInsets.symmetric(
                        horizontal: alto * 0.10,
                        vertical: alto * 0.025,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(alto),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF0C7F39),
                            Color(0xFF076B2C)
                          ], // UX2-07 AA
                        ),
                        border: Border.all(
                          color: const Color(0xFFD9FFE6),
                          width: 1.6,
                        ),
                        boxShadow: const [
                          BoxShadow(color: Color(0x9928E06A), blurRadius: 8),
                        ],
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'INICIO',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            color: Colors.white,
                            fontSize: (alto * 0.14).clamp(11.0, 13.5),
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            shadows: const [
                              Shadow(color: Color(0x80006A2A), blurRadius: 2),
                            ],
                          ),
                        ),
                      ),
                    ),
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

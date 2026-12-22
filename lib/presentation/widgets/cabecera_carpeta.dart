import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Pictogramas decorativos acordes con el tema de cada carpeta.
extension DecoracionCarpeta on Carpeta {
  List<IconData> get decoracion => switch (this) {
        Carpeta.inicio => const [Icons.eco_rounded, Icons.spa_rounded],
        Carpeta.perfil => const [
            Icons.favorite_rounded,
            Icons.eco_rounded,
            Icons.monitor_weight_rounded,
            Icons.spa_rounded,
          ],
        Carpeta.informes => const [
            Icons.science_rounded,
            Icons.bloodtype_rounded,
            Icons.description_rounded,
            Icons.biotech_rounded,
          ],
        Carpeta.dietaActual => const [
            Icons.restaurant_rounded,
            Icons.lunch_dining_rounded,
            Icons.set_meal_rounded,
            Icons.local_dining_rounded,
          ],
        Carpeta.misDietas => const [
            Icons.calendar_month_rounded,
            Icons.picture_as_pdf_rounded,
            Icons.history_edu_rounded,
            Icons.bookmark_rounded,
          ],
        Carpeta.suplementacion => const [
            Icons.medication_liquid_rounded,
            Icons.vaccines_rounded,
            Icons.health_and_safety_rounded,
            Icons.science_rounded,
          ],
        Carpeta.evolucion => const [
            Icons.show_chart_rounded,
            Icons.straighten_rounded,
            Icons.monitor_weight_rounded,
            Icons.timeline_rounded,
          ],
        Carpeta.compra => const [
            Icons.shopping_cart_rounded,
            Icons.local_grocery_store_rounded,
            Icons.storefront_rounded,
            Icons.egg_rounded,
          ],
      };
}

/// Panel de estado del interior de cada apartado. El título y el icono 3D
/// están en la cabecera fija superior (con Inicio y Atrás), así que aquí no
/// se repiten: solo el estado actual del apartado y sus chips, con el
/// degradado del tema y pictogramas animados.
class CabeceraCarpeta extends StatelessWidget {
  const CabeceraCarpeta({
    super.key,
    required this.carpeta,
    this.titulo,
    this.subtitulo,
    this.pie,
  });

  final Carpeta carpeta;

  /// Titular opcional del estado (no el nombre del apartado).
  final String? titulo;
  final String? subtitulo;

  /// Contenido opcional bajo el texto (chips de estado, botones…).
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final texto = carpeta.textoSobreColor;
    final linea = titulo ?? subtitulo;
    if (linea == null && pie == null) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return Container(
          key: Key('estado_${carpeta.name}'),
          clipBehavior: Clip.antiAlias,
          // Cristal del color del apartado con borde de neón (estilo
          // futurista de los pulsadores, sobre el fondo «confort visual»).
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(carpeta.colorOscuro, const Color(0xFF071A3A), 0.30)!,
                carpeta.colorOscuro,
                Color.lerp(carpeta.colorOscuro, carpeta.colorClaro, 0.45)!,
              ],
            ),
            border: Border.all(color: carpeta.colorClaro, width: 1.6),
            boxShadow: [
              BoxShadow(
                color: carpeta.colorClaro.withValues(alpha: 0.40),
                blurRadius: 14,
              ),
              BoxShadow(
                color: carpeta.colorOscuro.withValues(alpha: 0.20),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              for (var i = 0; i < 2 && i < carpeta.decoracion.length; i++)
                Positioned(
                  right: 6.0 + i * 54 + (1 - t) * 30,
                  top: -8.0 + i * 18,
                  child: Transform.rotate(
                    angle: (i.isEven ? -1 : 1) * math.pi / 12,
                    child: Icon(
                      carpeta.decoracion[
                          i + 2 < carpeta.decoracion.length ? i + 2 : i],
                      size: 46,
                      color: texto.withValues(alpha: 0.13 * t),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Opacity(
                  opacity: t,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (linea != null)
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: texto,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                linea,
                                style: TextStyle(
                                  color: texto,
                                  fontSize: 15,
                                  height: 1.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (titulo != null && subtitulo != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitulo!,
                          style: TextStyle(
                            color: texto.withValues(alpha: 0.88),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (pie != null) ...[
                        SizedBox(height: linea == null ? 0 : 12),
                        pie!,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Aparición escalonada (desliza y funde) de los bloques de una carpeta.
class Aparicion extends StatelessWidget {
  const Aparicion({super.key, required this.orden, required this.child});

  final int orden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + 70 * orden.clamp(0, 8)),
      curve: Curves.easeOutCubic,
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 22 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

/// Chip de estado translúcido para usar sobre la cabecera.
class ChipCabecera extends StatelessWidget {
  const ChipCabecera({
    super.key,
    required this.icono,
    required this.texto,
    required this.carpeta,
  });

  final IconData icono;
  final String texto;
  final Carpeta carpeta;

  @override
  Widget build(BuildContext context) {
    final c = carpeta.textoSobreColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: c),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              style: TextStyle(
                color: c,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

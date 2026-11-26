import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'icono_carpeta.dart';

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
        Carpeta.escaner => const [
            Icons.qr_code_2_rounded,
            Icons.qr_code_scanner_rounded,
            Icons.local_grocery_store_rounded,
            Icons.fact_check_rounded,
          ],
        Carpeta.compra => const [
            Icons.shopping_cart_rounded,
            Icons.local_grocery_store_rounded,
            Icons.storefront_rounded,
            Icons.egg_rounded,
          ],
      };
}

/// Cabecera animada del interior de cada carpeta: degradado del tema,
/// icono 3D grande que entra con rebote, pictogramas temáticos y texto.
class CabeceraCarpeta extends StatelessWidget {
  const CabeceraCarpeta({
    super.key,
    required this.carpeta,
    this.titulo,
    this.subtitulo,
    this.pie,
  });

  final Carpeta carpeta;
  final String? titulo;
  final String? subtitulo;

  /// Contenido opcional bajo el texto (chips de estado, botones…).
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final texto = carpeta.textoSobreColor;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return Container(
          key: Key('cabecera_${carpeta.name}'),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: carpeta.degradadoVivo,
            boxShadow: [
              BoxShadow(
                  color: carpeta.colorOscuro.withValues(alpha: 0.35),
                  blurRadius: 22,
                  offset: const Offset(0, 10)),
            ],
          ),
          child: Stack(
            children: [
              // Pictogramas temáticos que se deslizan al entrar.
              for (var i = 0; i < carpeta.decoracion.length; i++)
                Positioned(
                  right: 8.0 + (i % 2) * 62 + (1 - t) * 30,
                  top: -6.0 + (i ~/ 2) * 58 + (i.isOdd ? 22 : 0),
                  child: Transform.rotate(
                    angle: (i.isEven ? -1 : 1) * math.pi / 12,
                    child: Icon(carpeta.decoracion[i],
                        size: 52,
                        color: texto.withValues(alpha: 0.13 * t)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Transform.scale(
                          scale: Curves.elasticOut.transform(t.clamp(0, 1)) * 0.35 + 0.65,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: IconoCarpeta(carpeta: carpeta, tamano: 64),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Opacity(
                            opacity: t,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(titulo ?? carpeta.titulo,
                                    style: TextStyle(
                                        color: texto,
                                        fontSize: 19,
                                        height: 1.15,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 4),
                                Text(subtitulo ?? carpeta.descripcion,
                                    style: TextStyle(
                                        color: texto.withValues(alpha: 0.88),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (pie != null) ...[
                      const SizedBox(height: 14),
                      Opacity(opacity: t, child: pie),
                    ],
                  ],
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
  const ChipCabecera(
      {super.key, required this.icono, required this.texto, required this.carpeta});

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
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icono, size: 16, color: c),
        const SizedBox(width: 6),
        Flexible(
          child: Text(texto,
              style: TextStyle(
                  color: c, fontWeight: FontWeight.w800, fontSize: 12.5)),
        ),
      ]),
    );
  }
}

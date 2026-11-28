import 'package:material_ui/material_ui.dart';

import '../../application/ajustes/servicio_ajustes.dart';

const cianNutriapp = Color(0xFF75EFFF);
const azulNutriapp = Color(0xFF051B31);

class AmbienteVisual extends InheritedWidget {
  const AmbienteVisual({
    super.key,
    required this.aspecto,
    required super.child,
  });

  final AspectoVisual aspecto;

  static AspectoVisual de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmbienteVisual>()?.aspecto ??
      aspectoInicial;

  @override
  bool updateShouldNotify(AmbienteVisual oldWidget) =>
      aspecto != oldWidget.aspecto;
}

double intensidadLuminosidad(AspectoVisual visual) {
  if (!visual.resplandor || visual.altoContraste) return 0;
  return visual.intensidad *
      switch (visual.modo) {
        ModoVisual.futurista => 1,
        ModoVisual.confort => .28,
        ModoVisual.nocturno => .5,
      };
}

Duration duracionVisual(BuildContext contexto, int ms) =>
    MediaQuery.disableAnimationsOf(contexto)
        ? Duration.zero
        : Duration(milliseconds: ms);

BoxDecoration marcoLuminoso({
  required BuildContext context,
  Color acento = cianNutriapp,
  double radio = 18,
  bool claro = false,
}) {
  final aspecto = AmbienteVisual.de(context);
  final brillo = intensidadLuminosidad(aspecto);
  final tonos = aspecto.altoContraste
      ? (claro
          ? const [Colors.white, Colors.white]
          : const [Colors.black, Colors.black])
      : claro
          ? switch (aspecto.modo) {
              ModoVisual.futurista => const [
                  Color(0xFFF0FAFF),
                  Color(0xFFC7EAF8),
                  Color(0xFFEBF8FF)
                ],
              ModoVisual.confort => const [Colors.white, Color(0xFFE4EBF0)],
              ModoVisual.nocturno => const [
                  Color(0xFFC9D7EB),
                  Color(0xFFAABDD8)
                ],
            }
          : switch (aspecto.modo) {
              ModoVisual.futurista => const [
                  Color(0xFF195575),
                  Color(0xFF061B34),
                  Color(0xFF103E5B)
                ],
              ModoVisual.confort => const [
                  Color(0xFF356177),
                  Color(0xFF254356)
                ],
              ModoVisual.nocturno => const [
                  Color(0xFF272E59),
                  Color(0xFF11152A),
                  Color(0xFF192440)
                ],
            };
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radio),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: tonos,
    ),
    border: Border.all(
      color: aspecto.altoContraste
          ? (claro ? Colors.black : Colors.white)
          : claro
              ? Colors.white
              : acento.withValues(alpha: .45 + brillo * .5),
      width: 1.4,
    ),
    boxShadow: [
      if (brillo > 0)
        BoxShadow(
            color: acento.withValues(alpha: brillo * (claro ? .45 : .7)),
            blurRadius: 14),
      const BoxShadow(
        color: Color(0x45001329),
        blurRadius: 8,
        offset: Offset(0, 4),
      ),
    ],
  );
}

class MarcaNutriapp extends StatelessWidget {
  const MarcaNutriapp({super.key, this.grande = false});
  final bool grande;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: Icon(Icons.eco_rounded, color: Color(0xFFB9FA67), size: 19),
          ),
          Semantics(
            header: true,
            child: Text.rich(
              const TextSpan(
                text: 'NUTRI',
                children: [
                  TextSpan(
                    text: 'APP',
                    style: TextStyle(color: Color(0xFFB9FA67)),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: grande ? 34 : 23,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                height: 1,
                letterSpacing: .8,
                shadows: const [Shadow(color: cianNutriapp, blurRadius: 12)],
              ),
            ),
          ),
          const SizedBox(height: 4),
          const ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.monitor_heart_outlined,
                    size: 16, color: cianNutriapp),
                SizedBox(width: 4),
                Text('IA',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 10)),
                SizedBox(width: 4),
                Icon(Icons.monitor_heart_outlined,
                    size: 16, color: cianNutriapp),
              ],
            ),
          ),
        ],
      );
}

class FondoNutriapp extends StatelessWidget {
  const FondoNutriapp({super.key, required this.child, this.textura = false});
  final Widget child;
  final bool textura;

  @override
  Widget build(BuildContext context) {
    final aspecto = AmbienteVisual.de(context);
    if (aspecto.altoContraste) {
      return ColoredBox(color: Colors.black, child: child);
    }
    final modo = aspecto.modo;
    final fondo = switch (modo) {
      ModoVisual.futurista => const [
          Color(0xFF227C9D),
          Color(0xFF0A4264),
          azulNutriapp
        ],
      ModoVisual.confort => const [
          Color(0xFF537789),
          Color(0xFF355467),
          Color(0xFF203645)
        ],
      ModoVisual.nocturno => const [
          Color(0xFF273554),
          Color(0xFF161E39),
          Color(0xFF090D1B)
        ],
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        image: textura && modo == ModoVisual.futurista
            ? const DecorationImage(
                image: AssetImage('assets/disenio/portada.webp'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
                colorFilter:
                    ColorFilter.mode(Color(0x9A06192F), BlendMode.srcATop),
              )
            : null,
        gradient: RadialGradient(
            center: const Alignment(0, -.4), radius: 1.08, colors: fondo),
      ),
      child: modo == ModoVisual.futurista
          ? CustomPaint(painter: const _LineasLuz(), child: child)
          : child,
    );
  }
}

class _LineasLuz extends CustomPainter {
  const _LineasLuz();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 150) return;
    final linea = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x2458E5FF);
    for (var i = 0; i < 6; i++) {
      final margen = i * 26.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * .5, size.height * 1.07),
          width: size.width * 1.3 + margen,
          height: size.height * .38 + margen,
        ),
        linea,
      );
    }
    for (var i = -4; i <= 4; i++) {
      canvas.drawLine(
        Offset(size.width * .5 + i * 26, size.height * .71),
        Offset(size.width * .5 + i * size.width * .33, size.height),
        linea,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LineasLuz oldDelegate) => false;
}

class PanelClaro extends StatelessWidget {
  const PanelClaro({
    super.key,
    required this.titulo,
    this.icono,
    required this.child,
  });

  final String titulo;
  final IconData? icono;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: marcoLuminoso(context: context, claro: true),
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icono != null) ...[
                  Icon(icono, color: const Color(0xFF075982), size: 20),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      titulo,
                      style: const TextStyle(
                        color: azulNutriapp,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: .55,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class RejillaAdaptable extends StatelessWidget {
  const RejillaAdaptable({
    super.key,
    required this.children,
    this.minimoPorColumna = 320,
  });

  final List<Widget> children;
  final double minimoPorColumna;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, limites) {
          const hueco = 12.0;
          final columnas =
              limites.maxWidth >= minimoPorColumna * 2 + hueco ? 2 : 1;
          final ancho = (limites.maxWidth - hueco * (columnas - 1)) / columnas;
          return Wrap(
            spacing: hueco,
            runSpacing: hueco,
            children: [
              for (final hijo in children) SizedBox(width: ancho, child: hijo)
            ],
          );
        },
      );
}

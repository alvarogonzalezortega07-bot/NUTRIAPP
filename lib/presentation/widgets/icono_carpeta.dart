import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';

/// Pulsador cuadrado de cada apartado (el mismo en la portada, la barra
/// inferior y las cabeceras): escena 3D realista de estilo holográfico
/// (objeto sobre plataforma de cristal con neón, circuitos y partículas,
/// renderizada con Blender), aro de neón y efecto de hundirse al pulsar.
class IconoCarpeta extends StatefulWidget {
  const IconoCarpeta({super.key, required this.carpeta, this.tamano = 48});

  final Carpeta carpeta;
  final double tamano;

  @override
  State<IconoCarpeta> createState() => _IconoCarpetaState();
}

class _IconoCarpetaState extends State<IconoCarpeta> {
  bool _pulsado = false;

  void _pulsar(bool v) {
    if (_pulsado != v) setState(() => _pulsado = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.carpeta;
    final t = widget.tamano;
    final hundido = _pulsado ? t * 0.05 : 0.0;
    // Listener no consume el toque: el recuadro que lo contiene sigue
    // recibiendo la pulsación.
    return Listener(
      onPointerDown: (_) => _pulsar(true),
      onPointerUp: (_) => _pulsar(false),
      onPointerCancel: (_) => _pulsar(false),
      child: SizedBox(
        width: t,
        height: t * 1.08,
        child: Stack(
          children: [
            // Base y sombra de color (se reduce al hundirse).
            Positioned(
              left: 0,
              right: 0,
              top: t * 0.08,
              height: t,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 110),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(t * 0.28),
                  color: Color.lerp(c.colorClaro, c.colorOscuro, 0.45),
                  boxShadow: [
                    BoxShadow(
                      color: c.colorClaro.withValues(
                        alpha: _pulsado ? 0.30 : 0.55,
                      ),
                      blurRadius: t * 0.22,
                      spreadRadius: -t * 0.04,
                    ),
                    BoxShadow(
                      color: c.colorOscuro.withValues(
                        alpha: _pulsado ? 0.25 : 0.50,
                      ),
                      blurRadius: t * (_pulsado ? 0.10 : 0.26),
                      offset: Offset(0, t * (_pulsado ? 0.03 : 0.12)),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 110),
              left: 0,
              right: 0,
              top: hundido,
              height: t,
              child: _Cupula(carpeta: c, tamano: t),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cupula extends StatelessWidget {
  const _Cupula({required this.carpeta, required this.tamano});

  final Carpeta carpeta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final t = tamano;
    final radio = t * 0.26;
    final borde = (t * 0.045).clamp(1.5, 4.0);
    final claro = carpeta.colorClaro;
    return Container(
      width: t,
      height: t,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radio),
        // Aro de neón: cian tecnológico + color del apartado.
        gradient: SweepGradient(
          colors: [
            const Color(0xFF22E6FF),
            Color.lerp(claro, Colors.white, 0.3)!,
            const Color(0xFFFF8A2A),
            claro,
            const Color(0xFF22E6FF),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF22E6FF).withValues(alpha: 0.45),
            blurRadius: t * 0.16,
          ),
        ],
      ),
      padding: EdgeInsets.all(borde),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radio - borde),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // La misma ilustración que la carpeta de la portada, sobre azul
            // profundo (identidad visual entre portada e interior).
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Color(0xFF1C5F86), Color(0xFF061F33)],
                ),
              ),
            ),
            Image.asset(
              'assets/portada/esc_${carpeta.name}.jpg',
              cacheWidth: 360, // decodificada al tamaño del icono, no a 1280 px
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              semanticLabel: carpeta.etiquetaCorta,
              errorBuilder: (context, error, pila) => ColoredBox(
                color: const Color(0xFF050C22),
                child: Icon(carpeta.icono, size: t * 0.5, color: claro),
              ),
            ),
            // Reflejo de cristal.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.center,
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

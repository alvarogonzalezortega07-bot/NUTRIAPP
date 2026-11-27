import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'icono_carpeta.dart';

/// Barra inferior con los mismos iconos 3D de la portada: Perfil, Informes,
/// INICIO (botón central destacado con la casa), Dieta y Mis dietas. El resto
/// de apartados (Suplementos, Evolución, Escáner, Compra) se abre desde la
/// portada.
class BarraInferior extends StatelessWidget {
  const BarraInferior({
    super.key,
    required this.activa,
    required this.alSeleccionar,
  });

  final Carpeta activa;
  final ValueChanged<Carpeta> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 16,
      shadowColor: const Color(0x33000000),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 78,
          child: Row(
            children: [
              for (final c in Carpeta.barraIzquierda)
                Expanded(
                  child: _Elemento(
                    key: Key('barra_${c.name}'),
                    etiqueta: c.etiquetaCorta,
                    carpeta: c,
                    color: c.colorOscuro,
                    activa: c == activa,
                    alPulsar: () => alSeleccionar(c),
                  ),
                ),
              Expanded(
                child: _BotonInicio(
                  activa: activa == Carpeta.inicio,
                  alPulsar: () => alSeleccionar(Carpeta.inicio),
                ),
              ),
              for (final c in Carpeta.barraDerecha)
                Expanded(
                  child: _Elemento(
                    key: Key('barra_${c.name}'),
                    etiqueta: c.etiquetaCorta,
                    carpeta: c,
                    color: c.colorOscuro,
                    activa: c == activa,
                    alPulsar: () => alSeleccionar(c),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Elemento extends StatelessWidget {
  const _Elemento({
    super.key,
    required this.etiqueta,
    required this.carpeta,
    required this.color,
    required this.activa,
    required this.alPulsar,
  });

  final String etiqueta;

  final Carpeta carpeta;
  final Color color;
  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final c = carpeta;
    return Semantics(
      button: true,
      selected: activa,
      label: etiqueta,
      excludeSemantics: true,
      child: InkWell(
        onTap: alPulsar,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: activa ? color.withValues(alpha: 0.14) : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: activa ? 1.12 : 1.0,
                child: IconoCarpeta(carpeta: c, tamano: 32),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: activa ? FontWeight.w800 : FontWeight.w500,
                color: activa ? color : ColoresApp.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón INICIO central: casa 3D realista sobre un pulsador cuadrado con
/// aro arcoíris que reúne los colores de todos los apartados, brillo de
/// cristal y halo. Sobresale de la barra y late suavemente al estar activo.
class _BotonInicio extends StatelessWidget {
  const _BotonInicio({required this.activa, required this.alPulsar});

  final bool activa;
  final VoidCallback alPulsar;

  static final _arcoiris = SweepGradient(colors: [
    Carpeta.perfil.colorClaro,
    Carpeta.informes.colorClaro,
    Carpeta.suplementacion.colorClaro,
    Carpeta.escaner.colorClaro,
    Carpeta.dietaActual.colorClaro,
    Carpeta.compra.colorClaro,
    Carpeta.evolucion.colorClaro,
    Carpeta.perfil.colorClaro,
  ]);

  @override
  Widget build(BuildContext context) {
    const t = 54.0;
    return Semantics(
      button: true,
      selected: activa,
      label: 'Inicio',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('barra_inicio'),
        behavior: HitTestBehavior.opaque,
        onTap: alPulsar,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Transform.translate(
              offset: const Offset(0, -6),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                scale: activa ? 1.08 : 1.0,
                child: Container(
                  width: t,
                  height: t,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    gradient: _arcoiris,
                    borderRadius: BorderRadius.circular(t * 0.30),
                    boxShadow: [
                      BoxShadow(
                          color: Carpeta.informes.colorClaro.withValues(alpha: activa ? 0.55 : 0.35),
                          blurRadius: activa ? 18 : 12,
                          offset: const Offset(-3, 4)),
                      BoxShadow(
                          color: Carpeta.dietaActual.colorClaro.withValues(alpha: activa ? 0.55 : 0.35),
                          blurRadius: activa ? 18 : 12,
                          offset: const Offset(3, 4)),
                    ],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(t * 0.26),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFFFFF), Color(0xFFF4F1EA), Color(0xFFE6EEFF)],
                      ),
                    ),
                    child: Stack(alignment: Alignment.center, children: [
                      Positioned(
                        top: 4,
                        left: 6,
                        child: Container(
                          width: t * 0.42,
                          height: t * 0.16,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: LinearGradient(colors: [
                              Colors.white.withValues(alpha: 0.95),
                              Colors.white.withValues(alpha: 0.0),
                            ]),
                          ),
                        ),
                      ),
                      Image.asset(
                        Carpeta.inicio.imagen,
                        width: t * 0.62,
                        height: t * 0.62,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (context, error, pila) =>
                            Icon(Icons.home_rounded, size: t * 0.5, color: Carpeta.inicio.colorOscuro),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            ShaderMask(
              shaderCallback: (r) => LinearGradient(colors: [
                Carpeta.perfil.colorOscuro,
                Carpeta.informes.colorOscuro,
                Carpeta.dietaActual.colorOscuro,
              ]).createShader(r),
              child: Text('Inicio',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.white,
                      fontWeight: activa ? FontWeight.w900 : FontWeight.w800)),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

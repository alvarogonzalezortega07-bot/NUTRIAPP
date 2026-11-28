import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'icono_carpeta.dart';
import 'superficies.dart';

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
    final amplia = MediaQuery.sizeOf(context).width >= 700;
    final antes = [
      ...Carpeta.barraIzquierda,
      if (amplia) Carpeta.suplementacion
    ];
    final despues = [
      ...Carpeta.barraDerecha,
      if (amplia) ...[Carpeta.compra, Carpeta.escaner]
    ];
    Widget acceso(Carpeta c) => Expanded(
          child: _Elemento(
            key: Key('barra_${c.name}'),
            etiqueta: c.etiquetaCorta,
            carpeta: c,
            color: c.colorClaro,
            activa: c == activa,
            alPulsar: () => alSeleccionar(c),
          ),
        );
    return ColoredBox(
      color: azulNutriapp,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(8, 3, 8, 5),
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            height: 68 + MediaQuery.textScalerOf(context).scale(18),
            decoration: marcoLuminoso(context: context, radio: 28),
            child: Row(
              children: [
                Expanded(child: Row(children: antes.map(acceso).toList())),
                SizedBox(
                  width: amplia ? 82 : 64,
                  child: _BotonInicio(
                    activa: activa == Carpeta.inicio,
                    alPulsar: () => alSeleccionar(Carpeta.inicio),
                  ),
                ),
                Expanded(child: Row(children: despues.map(acceso).toList())),
              ],
            ),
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
      onTap: alPulsar,
      excludeSemantics: true,
      child: InkWell(
        onTap: alPulsar,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              decoration: BoxDecoration(
                color: activa ? color.withValues(alpha: 0.14) : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedScale(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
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
                color: activa ? const Color(0xFF75EFFF) : Colors.white,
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
      onTap: alPulsar,
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('barra_inicio'),
        behavior: HitTestBehavior.opaque,
        onTap: alPulsar,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Transform.translate(
                  offset: const Offset(0, -6),
                  child: AnimatedScale(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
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
                              color: Carpeta.informes.colorClaro
                                  .withValues(alpha: activa ? 0.55 : 0.35),
                              blurRadius: activa ? 18 : 12,
                              offset: const Offset(-3, 4)),
                          BoxShadow(
                              color: Carpeta.dietaActual.colorClaro
                                  .withValues(alpha: activa ? 0.55 : 0.35),
                              blurRadius: activa ? 18 : 12,
                              offset: const Offset(3, 4)),
                        ],
                      ),
                      // Casa 3D realista sobre plataforma holográfica (mismo estilo
                      // que los iconos de los apartados), a sangre en el botón.
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(t * 0.26),
                        child: Image.asset(
                          Carpeta.inicio.imagen,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
                          errorBuilder: (context, error, pila) => Icon(
                              Icons.home_rounded,
                              size: t * 0.5,
                              color: Carpeta.inicio.colorOscuro),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ShaderMask(
              shaderCallback: (r) => const LinearGradient(colors: [
                Color(0xFF75EFFF),
                Colors.white,
                Color(0xFFA9FF48),
              ]).createShader(r),
              child: Text('Inicio',
                  style: TextStyle(
                      height: 1.15,
                      fontSize: 11.5,
                      color: Colors.white,
                      fontWeight: activa ? FontWeight.w900 : FontWeight.w800)),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

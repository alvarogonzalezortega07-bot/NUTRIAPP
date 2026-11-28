import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'estilo.dart';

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

  @override
  Widget build(BuildContext context) {
    Widget elemento(Carpeta c) => Expanded(
          flex: 10,
          child: _Elemento(
            key: Key('barra_${c.name}'),
            carpeta: c,
            activa: c == activa || (c == Carpeta.perfil && activa == Carpeta.evolucion),
            alPulsar: () => alSeleccionar(c),
          ),
        );
    return Container(
      color: azulNoche,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
          child: Container(
            height: 76,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1B4F9A), Color(0xFF0C2A5C), Color(0xFF0A1F45)],
              ),
              border: Border.all(color: neonCian.withValues(alpha: 0.85), width: 1.4),
              boxShadow: [
                BoxShadow(color: neonCian.withValues(alpha: 0.35), blurRadius: 14),
                const BoxShadow(color: Color(0x55FF9A2E), blurRadius: 10, offset: Offset(-30, 6)),
              ],
            ),
            child: Row(
              children: [
                for (final c in Carpeta.barraIzquierda) elemento(c),
                Expanded(
                  flex: 14,
                  child: _BotonInicio(
                      activa: activa == Carpeta.inicio,
                      alPulsar: () => alSeleccionar(Carpeta.inicio)),
                ),
                for (final c in Carpeta.barraDerecha) elemento(c),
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
    required this.carpeta,
    required this.activa,
    required this.alPulsar,
  });

  final Carpeta carpeta;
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
          margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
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
              SizedBox(
                height: 30,
                child: Image.asset(c.imagen,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, pila) => Icon(c.icono, color: Colors.white, size: 24)),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  c.etiquetaBarra,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1.05,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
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
  const _BotonInicio({required this.activa, required this.alPulsar});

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
        child: Center(
          child: AnimatedScale(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            scale: activa ? 1.06 : 1.0,
            child: Container(
              width: 64,
              height: 70,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF2A6FD0), Color(0xFF0E3478)],
                ),
                border: Border.all(color: neonCian, width: 2),
                boxShadow: [BoxShadow(color: neonCian.withValues(alpha: activa ? 0.8 : 0.5), blurRadius: activa ? 18 : 12)],
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.home_outlined,
                      color: Colors.white, size: 34, shadows: [Shadow(color: neonCian, blurRadius: 10)]),
                  Text('INICIO',
                      style: TextStyle(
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
    );
  }
}

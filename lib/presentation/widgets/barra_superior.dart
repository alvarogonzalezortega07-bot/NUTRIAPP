import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import '../tema/version.dart';
import 'cabecera_carpeta.dart';
import 'icono_carpeta.dart';

/// Barra superior. En Inicio: marca y Ajustes. En cualquier carpeta: la
/// cabecera animada del apartado (único título, con su color e icono 3D) con
/// los botones Inicio y Atrás integrados, fija en la parte superior.
class BarraSuperior extends StatelessWidget {
  const BarraSuperior({
    super.key,
    required this.carpeta,
    required this.alInicio,
    required this.alAtras,
    required this.alAjustes,
    this.insignia,
  });

  final Carpeta carpeta;
  final VoidCallback alInicio;
  final VoidCallback alAtras;
  final VoidCallback alAjustes;

  /// Indicador mínimo en la esquina superior derecha (p. ej. estado de la IA).
  final Widget? insignia;

  @override
  Widget build(BuildContext context) {
    final enInicio = carpeta == Carpeta.inicio;
    if (!enInicio) {
      return _CabeceraFija(
          key: ValueKey('cabecera_fija_${carpeta.name}'),
          carpeta: carpeta,
          alInicio: alInicio,
          alAtras: alAtras,
          insignia: insignia);
    }
    final colorTexto = enInicio ? Colors.white : carpeta.textoSobreColor;
    return Container(
      decoration: BoxDecoration(
        gradient: enInicio ? null : carpeta.degradado,
        color: enInicio ? const Color(0xFF082E50) : null,
        borderRadius: enInicio
            ? null
            : const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
          child: Row(
            children: [
              _BotonRedondo(
                key: const Key('boton_inicio'),
                icono: Icons.home_rounded,
                etiqueta: 'Inicio',
                color: colorTexto,
                fondo: enInicio
                    ? Carpeta.inicio.colorOscuro.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.22),
                alPulsar: alInicio,
              ),
              if (!enInicio) ...[
                const SizedBox(width: 6),
                _BotonRedondo(
                  key: const Key('boton_atras'),
                  icono: Icons.arrow_back_rounded,
                  etiqueta: 'Atrás',
                  color: colorTexto,
                  fondo: Colors.white.withValues(alpha: 0.22),
                  alPulsar: alAtras,
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        enInicio ? 'NUTRIAPP' : carpeta.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorTexto,
                          fontSize: enInicio ? 22 : 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: enInicio ? 0.6 : 0.2,
                        ),
                      ),
                    ),
                    // Versión instalada, en pequeño (p. ej. «v66»).
                    Text(
                      versionCorta,
                      key: const Key('version_portada'),
                      maxLines: 1,
                      style: TextStyle(
                          color: colorTexto.withValues(alpha: 0.6),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4),
                    ),
                  ],
                ),
              ),
              if (enInicio)
                Tooltip(
                  message: 'Ajustes',
                  child: Material(
                    key: const Key('boton_ajustes'),
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: alAjustes,
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF22E6FF), width: 1.6),
                          boxShadow: [
                            BoxShadow(color: const Color(0xFF22E6FF).withValues(alpha: 0.45), blurRadius: 10),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset('assets/iconos/ajustes.png',
                              fit: BoxFit.cover,
                              semanticLabel: 'Ajustes',
                              errorBuilder: (context, error, pila) =>
                                  const Icon(Icons.settings_rounded, color: ColoresApp.texto)),
                        ),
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

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.color,
    required this.fondo,
    required this.alPulsar,
  });

  final IconData icono;
  final String etiqueta;
  final Color color;
  final Color fondo;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: etiqueta,
      child: Material(
        color: fondo,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: alPulsar,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icono, color: color, semanticLabel: etiqueta),
          ),
        ),
      ),
    );
  }
}

/// Cabecera fija de cada apartado: degradado vivo del tema, pictogramas que
/// entran deslizándose, icono 3D con rebote, título destacado y los botones
/// Inicio y Atrás integrados en el propio recuadro.
class _CabeceraFija extends StatelessWidget {
  const _CabeceraFija({
    super.key,
    required this.carpeta,
    required this.alInicio,
    required this.alAtras,
    this.insignia,
  });

  final Carpeta carpeta;
  final VoidCallback alInicio;
  final VoidCallback alAtras;
  final Widget? insignia;

  @override
  Widget build(BuildContext context) {
    final texto = carpeta.textoSobreColor;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => Container(
        key: Key('cabecera_${carpeta.name}'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: carpeta.degradadoVivo,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
                color: carpeta.colorOscuro.withValues(alpha: 0.38),
                blurRadius: 20,
                offset: const Offset(0, 8)),
          ],
        ),
        child: Stack(
          children: [
            for (var i = 0; i < carpeta.decoracion.length; i++)
              Positioned(
                right: 10.0 + (i % 2) * 58 + (1 - t) * 34,
                bottom: -10.0 + (i ~/ 2) * 50 + (i.isOdd ? 14 : 0),
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: (i.isEven ? -1 : 1) * math.pi / 12,
                    child: Icon(carpeta.decoracion[i],
                        size: 50, color: texto.withValues(alpha: 0.14 * t)),
                  ),
                ),
              ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(children: [
                      _BotonCabecera(
                          key: const Key('boton_inicio'),
                          icono: Icons.home_rounded,
                          etiqueta: 'Inicio',
                          carpeta: carpeta,
                          alPulsar: alInicio),
                      const SizedBox(width: 8),
                      _BotonCabecera(
                          key: const Key('boton_atras'),
                          icono: Icons.arrow_back_rounded,
                          etiqueta: 'Atrás',
                          carpeta: carpeta,
                          alPulsar: alAtras),
                      if (insignia != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(alignment: Alignment.centerRight, child: insignia),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Transform.scale(
                        scale: Curves.elasticOut.transform(t.clamp(0, 1)) * 0.35 + 0.65,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: IconoCarpeta(carpeta: carpeta, tamano: 56),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Opacity(
                          opacity: t,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(carpeta.titulo,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: texto,
                                        fontSize: 21,
                                        height: 1.1,
                                        letterSpacing: 0.3,
                                        fontWeight: FontWeight.w900,
                                        shadows: [
                                          Shadow(
                                              color: Colors.black.withValues(alpha: 0.22),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2)),
                                        ])),
                              ),
                              const SizedBox(height: 3),
                              Text(carpeta.descripcion,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: texto.withValues(alpha: 0.9),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón de cristal con icono y texto, integrado en la cabecera (48 dp).
class _BotonCabecera extends StatelessWidget {
  const _BotonCabecera({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.carpeta,
    required this.alPulsar,
  });

  final IconData icono;
  final String etiqueta;
  final Carpeta carpeta;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: etiqueta,
      child: Material(
        color: Colors.white.withValues(alpha: 0.92),
        elevation: 3,
        shadowColor: carpeta.colorOscuro.withValues(alpha: 0.5),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: alPulsar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icono, color: carpeta.colorOscuro, size: 22, semanticLabel: etiqueta),
                const SizedBox(width: 6),
                Text(etiqueta,
                    style: TextStyle(
                        color: carpeta.colorOscuro,
                        fontWeight: FontWeight.w900,
                        fontSize: 14)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

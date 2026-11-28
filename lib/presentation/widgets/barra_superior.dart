import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import '../tema/version.dart';
import 'estilo.dart';

/// Barra superior.
/// - Portada: Inicio a la izquierda, marca NUTRIAPP IA en el centro, avisos
///   y Ajustes a la derecha (sobre el fondo futurista).
/// - Interiores: Atrás, cápsula con el icono y el nombre del apartado, marca
///   (si cabe), avisos, Ajustes e Inicio, sobre cristal claro.
class BarraSuperior extends StatelessWidget {
  const BarraSuperior({
    super.key,
    required this.carpeta,
    required this.alInicio,
    required this.alAtras,
    required this.alAjustes,
    this.alAvisos,
    this.hayAvisos = false,
    this.insignia,
  });

  final Carpeta carpeta;
  final VoidCallback alInicio;
  final VoidCallback alAtras;
  final VoidCallback alAjustes;
  final VoidCallback? alAvisos;

  /// Punto rojo en la campana cuando hay algo pendiente.
  final bool hayAvisos;

  /// Indicador mínimo (p. ej. estado de la IA en Informes).
  final Widget? insignia;

  @override
  Widget build(BuildContext context) {
    if (carpeta != Carpeta.inicio) {
      return _CabeceraInterior(
        key: ValueKey('cabecera_fija_${carpeta.name}'),
        carpeta: carpeta,
        alInicio: alInicio,
        alAtras: alAtras,
        alAjustes: alAjustes,
        alAvisos: alAvisos,
        hayAvisos: hayAvisos,
        insignia: insignia,
      );
    }
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BotonNeon(
              key: const Key('boton_inicio'),
              etiqueta: 'Inicio',
              icono: Icons.home_outlined,
              color: neonVerde,
              alPulsar: alInicio,
            ),
            Expanded(
              child: Column(
                children: [
                  const LogoNutriapp(escala: 1.05, lema: true),
                  Text(versionCorta,
                      key: const Key('version_portada'),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            BotonNeon(
              key: const Key('boton_avisos'),
              etiqueta: 'Avisos',
              icono: Icons.notifications_none_rounded,
              punto: hayAvisos,
              alPulsar: alAvisos ?? () {},
            ),
            const SizedBox(width: 8),
            BotonNeon(
              key: const Key('boton_ajustes'),
              etiqueta: 'Ajustes',
              icono: Icons.settings_rounded,
              alPulsar: alAjustes,
            ),
          ],
        ),
      ),
    );
  }
}

class _CabeceraInterior extends StatelessWidget {
  const _CabeceraInterior({
    super.key,
    required this.carpeta,
    required this.alInicio,
    required this.alAtras,
    required this.alAjustes,
    this.alAvisos,
    this.hayAvisos = false,
    this.insignia,
  });

  final Carpeta carpeta;
  final VoidCallback alInicio;
  final VoidCallback alAtras;
  final VoidCallback alAjustes;
  final VoidCallback? alAvisos;
  final bool hayAvisos;
  final Widget? insignia;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final conMarca = ancho >= 640;
    final c = carpeta;
    return Container(
      key: Key('cabecera_${c.name}'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(const Color(0xFFE9F3FF), c.colorClaro, 0.22)!, const Color(0xFFF2F8FF)],
        ),
        border: Border(bottom: BorderSide(color: c.colorClaro.withValues(alpha: 0.5))),
        boxShadow: [BoxShadow(color: c.colorOscuro.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  BotonNeon(
                    key: const Key('boton_atras'),
                    etiqueta: 'Atrás',
                    icono: Icons.chevron_left_rounded,
                    color: c.colorClaro,
                    tam: 48,
                    sobreOscuro: false,
                    alPulsar: alAtras,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.fromLTRB(4, 3, 12, 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(23),
                        gradient: LinearGradient(colors: [
                          Color.lerp(c.colorOscuro, azulNoche, 0.35)!,
                          Color.lerp(c.colorOscuro, c.colorClaro, 0.3)!,
                        ]),
                        border: Border.all(color: c.colorClaro, width: 1.6),
                        boxShadow: [BoxShadow(color: c.colorClaro.withValues(alpha: 0.5), blurRadius: 10)],
                      ),
                      child: Row(children: [
                        ClipOval(
                          child: Image.asset(c.imagen,
                              width: 38,
                              height: 38,
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                              errorBuilder: (context, error, pila) => Icon(c.icono, color: Colors.white)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(c.titulo,
                                  maxLines: 1,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                      letterSpacing: 0.3,
                                      shadows: [Shadow(color: Color(0x88000000), blurRadius: 4)])),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  if (conMarca) ...[
                    const SizedBox(width: 10),
                    const Expanded(flex: 3, child: LogoNutriapp(escala: 0.8, sobreOscuro: false)),
                  ],
                  const SizedBox(width: 8),
                  BotonNeon(
                    key: const Key('boton_avisos'),
                    etiqueta: 'Avisos',
                    icono: Icons.notifications_none_rounded,
                    color: const Color(0xFFFFB627),
                    punto: hayAvisos,
                    tam: 48,
                    sobreOscuro: false,
                    alPulsar: alAvisos ?? () {},
                  ),
                  const SizedBox(width: 6),
                  BotonNeon(
                    key: const Key('boton_ajustes'),
                    etiqueta: 'Ajustes',
                    icono: Icons.settings_rounded,
                    tam: 48,
                    sobreOscuro: false,
                    alPulsar: alAjustes,
                  ),
                  const SizedBox(width: 6),
                  BotonNeon(
                    key: const Key('boton_inicio'),
                    etiqueta: 'Inicio',
                    icono: Icons.home_outlined,
                    color: const Color(0xFF2FD04A),
                    tam: 48,
                    sobreOscuro: false,
                    alPulsar: alInicio,
                  ),
                ],
              ),
              if (insignia != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(alignment: Alignment.centerRight, child: insignia),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

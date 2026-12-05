import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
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
    // En la portada, la cabecera (marca, Inicio, avisos y Ajustes) forma
    // parte del propio diseño, que se dibuja también bajo la barra de estado.
    return const SizedBox.shrink();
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
      // Cabecera del diseño: franja azul oscuro translúcida sobre el fondo
      // tecnológico, pulsadores de cristal oscuro con filo de neón.
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF2082A63), Color(0xD90E3F86)],
        ),
        border: Border(bottom: BorderSide(color: neonCian.withValues(alpha: 0.55))),
        boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          // Más compacta en móviles en horizontal (poco alto).
          padding: MediaQuery.sizeOf(context).height < 520
              ? const EdgeInsets.fromLTRB(10, 2, 10, 3)
              : const EdgeInsets.fromLTRB(10, 6, 10, 8),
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
                    sobreOscuro: true,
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
                        gradient: const LinearGradient(colors: [Color(0xFF0E3478), Color(0xFF1252C4)]),
                        border: Border.all(color: neonCian, width: 1.6),
                        boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.5), blurRadius: 10)],
                      ),
                      child: Row(children: [
                        // La misma ilustración que la carpeta de la portada
                        // (identidad visual entre exterior e interior).
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                          width: 44,
                          height: 38,
                          child: Image.asset('assets/portada/esc_${c.name}.jpg',
                              // Decodificada al tamaño del icono (no a 1280 px).
                              cacheWidth: 176,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              excludeFromSemantics: true,
                              errorBuilder: (context, error, pila) => Icon(c.icono, color: Colors.white)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            header: true,
                            // Título que se reparte en dos o tres líneas
                            // cuando no cabe en una (como «PERFIL /
                            // NUTRICIONAL» en la referencia), sin encogerse.
                            child: LayoutBuilder(builder: (context, r) {
                              // Tamaño para que ninguna palabra se parta y el
                              // título quepa en el alto de la placa.
                              final palabras = c.titulo.split(' ');
                              final larga = palabras.fold<int>(0, (m, p) => p.length > m ? p.length : m);
                              final lineas = r.maxWidth >= c.titulo.length * 8.6 ? 1 : (palabras.length >= 3 ? 3 : 2);
                              final tam = [15.0, r.maxWidth / (larga * 0.74), (r.maxHeight - 2) / (lineas * 1.04)]
                                  .reduce((a, b) => a < b ? a : b)
                                  .clamp(8.0, 15.0);
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: MediaQuery.withNoTextScaling(
                                  child: Text(c.titulo,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: tam,
                                          height: 1.02,
                                          letterSpacing: 0.2,
                                          shadows: const [Shadow(color: Color(0x88000000), blurRadius: 4)])),
                                ),
                              );
                            }),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  if (conMarca) ...[
                    const SizedBox(width: 10),
                    const Expanded(flex: 3, child: LogoNutriapp(escala: 0.8)),
                  ],
                  const SizedBox(width: 8),
                  BotonNeon(
                    key: const Key('boton_avisos'),
                    etiqueta: 'Avisos',
                    icono: Icons.notifications_none_rounded,
                    color: const Color(0xFFFFB627),
                    punto: hayAvisos,
                    tam: 48,
                    sobreOscuro: true,
                    alPulsar: alAvisos ?? () {},
                  ),
                  const SizedBox(width: 6),
                  BotonNeon(
                    key: const Key('boton_ajustes'),
                    etiqueta: 'Ajustes',
                    icono: Icons.settings_rounded,
                    tam: 48,
                    sobreOscuro: true,
                    alPulsar: alAjustes,
                  ),
                  const SizedBox(width: 6),
                  BotonNeon(
                    key: const Key('boton_inicio'),
                    etiqueta: 'Inicio',
                    icono: Icons.home_outlined,
                    color: const Color(0xFF2FD04A),
                    tam: 48,
                    sobreOscuro: true,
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

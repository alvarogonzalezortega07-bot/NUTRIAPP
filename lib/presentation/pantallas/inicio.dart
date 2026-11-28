import 'dart:math' as math;

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/estilo.dart';

const _meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

/// Título del plan del mes local vigente, p. ej. «DIETA - NOVIEMBRE 2026».
String tituloDietaDelMes(DateTime fecha) =>
    'DIETA - ${_meses[fecha.month - 1]} ${fecha.year}';

/// Zonas del diseño de referencia (1205 px de ancho): cabecera (marca y
/// pulsadores), tablero con las carpetas y el holograma IA, y suelo con
/// EVOLUCIÓN Y PROGRESO. Las imágenes son las del propio diseño; la app pone
/// encima las zonas táctiles, el estado del plan y el aviso de la campana.
const double _anchoDiseno = 1205;
const double _altoCabecera = 190;
const double _altoTablero = 872;
const double _altoEvolucion = 275;
const double _yEvolucion = 892; // dentro del tablero + suelo
const double _altoTotal = _altoCabecera + _yEvolucion + _altoEvolucion + 30;

/// Portada: igual que el diseño de referencia, con las ocho carpetas.
class PantallaInicio extends StatelessWidget {
  const PantallaInicio({
    super.key,
    required this.alAbrir,
    required this.fecha,
    required this.alBuscarAlimentos,
    this.planDelMes,
    this.alAjustes,
    this.alAvisos,
    this.hayAvisos = false,
    this.version = '',
  });

  final ValueChanged<Carpeta> alAbrir;
  final DateTime fecha;
  final VoidCallback alBuscarAlimentos;
  final VoidCallback? alAjustes;
  final VoidCallback? alAvisos;
  final bool hayAvisos;
  final String version;

  /// Plan vigente del mes (para mostrar su estado real bajo el holograma).
  final Future<PlanMensual?>? planDelMes;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      // Escala: todo el diseño cabe en pantalla, sin deformarse.
      final f = math.min(r.maxWidth / _anchoDiseno, r.maxHeight / _altoTotal);
      final ancho = _anchoDiseno * f;
      final alto = math.max(r.maxHeight, _altoTotal * f);
      // EVOLUCIÓN Y PROGRESO, centrada en el suelo que queda libre (en
      // pantallas altas el suelo es mayor que en el diseño).
      final finTablero = _altoCabecera + _altoTablero;
      final libre = alto / f - finTablero;
      final escalaEvo = math.min(1.25, math.max(1.0, libre / (_altoEvolucion + 160)));
      final anchoEvo = 390 * escalaEvo, altoEvo = _altoEvolucion * escalaEvo;
      final yEvo = math.max(_altoCabecera + _yEvolucion, finTablero + (libre - altoEvo) / 2);
      Widget zona(Key clave, String etiqueta, double x0, double y0, double x1, double y1, VoidCallback al,
              {double min = 48}) {
        final w = math.max((x1 - x0) * f, min), h = math.max((y1 - y0) * f, min);
        final cx = (x0 + x1) / 2 * f, cy = (y0 + y1) / 2 * f;
        return Positioned(
          left: cx - w / 2,
          top: cy - h / 2,
          width: w,
          height: h,
          child: Semantics(
            button: true,
            label: etiqueta,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: clave,
                onTap: al,
                borderRadius: BorderRadius.circular(18 * f + 6),
                splashColor: Colors.white24,
                highlightColor: Colors.white10,
              ),
            ),
          ),
        );
      }

      Widget carpeta(Carpeta c, double x0, double y0, double x1, double y1) => zona(
          Key('portada_${c.name}'), c.titulo, x0, _altoCabecera + y0, x1, _altoCabecera + y1, () => alAbrir(c));

      return Stack(children: [
        // Fondo a los lados (tableta): el propio tablero difuminado.
        Positioned.fill(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Image.asset('assets/portada/tablero.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
          ),
        ),
        Positioned.fill(child: Container(color: const Color(0x66071A3A))),
        ListView(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          children: [
            Center(
              child: SizedBox(
                width: ancho,
                height: alto,
                child: Stack(children: [
                  // Imágenes del diseño.
                  Positioned(
                      left: 0,
                      top: 0,
                      width: ancho,
                      height: _altoCabecera * f,
                      child: Image.asset('assets/portada/cabecera.jpg', fit: BoxFit.fill, excludeFromSemantics: true)),
                  Positioned(
                      left: 0,
                      top: (_altoCabecera + _altoTablero - 1) * f,
                      width: ancho,
                      bottom: 0,
                      child: Image.asset('assets/portada/suelo.jpg',
                          fit: BoxFit.fill, alignment: Alignment.topCenter, excludeFromSemantics: true)),
                  Positioned(
                      left: 0,
                      top: _altoCabecera * f,
                      width: ancho,
                      height: _altoTablero * f,
                      child: Image.asset('assets/portada/tablero.jpg', fit: BoxFit.fill, excludeFromSemantics: true)),
                  Positioned(
                      left: (_anchoDiseno - anchoEvo) / 2 * f,
                      top: yEvo * f,
                      width: anchoEvo * f,
                      height: altoEvo * f,
                      child: Image.asset('assets/portada/evolucion_carpeta.png',
                          fit: BoxFit.fill, excludeFromSemantics: true)),
                  // Marca (accesible) y versión instalada.
                  Positioned(
                    left: 365 * f,
                    top: 0,
                    width: 470 * f,
                    height: _altoCabecera * f,
                    child: Semantics(container: true, label: 'NUTRIAPP IA', header: true, child: const SizedBox.expand()),
                  ),
                  Positioned(
                    right: 40 * f,
                    top: 158 * f,
                    child: Text(version,
                        key: const Key('version_portada'),
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: math.max(8, 22 * f),
                            fontWeight: FontWeight.w700)),
                  ),
                  if (hayAvisos)
                    Positioned(
                      left: (1004 - 13) * f,
                      top: (66 - 13) * f,
                      width: 26 * f,
                      height: 26 * f,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [Color(0xFFFF6B6B), Color(0xFFD10A12)]),
                          boxShadow: [BoxShadow(color: Color(0x99FF2D3D), blurRadius: 6)],
                        ),
                      ),
                    ),
                  // Estado del plan del mes, bajo el holograma IA.
                  Positioned(
                    left: 330 * f,
                    width: 545 * f,
                    top: (_altoCabecera + 850) * f,
                    height: 44 * f + 18,
                    child: _EstadoPlan(plan: planDelMes, titulo: tituloDietaDelMes(fecha), escala: f),
                  ),
                  // Zonas táctiles sobre el diseño.
                  zona(const Key('boton_inicio'), 'Inicio', 48, 38, 172, 148, () {}),
                  zona(const Key('boton_avisos'), 'Avisos', 918, 38, 1032, 148, alAvisos ?? () {}),
                  zona(const Key('boton_ajustes'), 'Ajustes', 1043, 38, 1160, 148, alAjustes ?? () {}),
                  carpeta(Carpeta.perfil, 185, 10, 565, 275),
                  carpeta(Carpeta.informes, 632, 10, 1010, 278),
                  carpeta(Carpeta.suplementacion, 48, 298, 356, 530),
                  carpeta(Carpeta.dietaActual, 388, 293, 808, 665),
                  carpeta(Carpeta.misDietas, 838, 298, 1152, 530),
                  carpeta(Carpeta.compra, 58, 560, 368, 810),
                  carpeta(Carpeta.escaner, 832, 560, 1146, 810),
                  zona(const Key('boton_buscar_alimentos'), 'Buscar y analizar cualquier alimento con la IA', 430,
                      _altoCabecera + 680, 770, _altoCabecera + 840, alBuscarAlimentos),
                  zona(const Key('portada_evolucion'), Carpeta.evolucion.titulo, (_anchoDiseno - anchoEvo) / 2, yEvo,
                      (_anchoDiseno + anchoEvo) / 2, yEvo + altoEvo, () => alAbrir(Carpeta.evolucion)),
                ]),
              ),
            ),
          ],
        ),
      ]);
    });
  }
}

/// Estado real del plan del mes (con el mes vigente) bajo el holograma IA.
class _EstadoPlan extends StatelessWidget {
  const _EstadoPlan({this.plan, required this.titulo, required this.escala});

  final Future<PlanMensual?>? plan;
  final String titulo;
  final double escala;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PlanMensual?>(
      future: plan,
      builder: (context, snap) {
        final p = snap.data;
        final estado = p == null ? 'Pendiente de generar' : '${p.kcalObjetivo} kcal · ${p.comidas.length} comidas';
        return Center(
          child: Container(
            key: Key(p == null ? 'estado_dieta_pendiente' : 'estado_dieta_vigente'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xAA06213F),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: neonCian.withValues(alpha: 0.8)),
              boxShadow: [BoxShadow(color: neonCian.withValues(alpha: 0.35), blurRadius: 8)],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(titulo,
                    key: const Key('titulo_mes_portada'),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
                const SizedBox(width: 8),
                Icon(p == null ? Icons.schedule_rounded : Icons.event_available_rounded,
                    color: p == null ? const Color(0xFFFFC94D) : const Color(0xFF7CFF4F), size: 14),
                const SizedBox(width: 4),
                Text(estado,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        );
      },
    );
  }
}

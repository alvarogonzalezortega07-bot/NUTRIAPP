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
/// pulsadores), tablero en dos tramos (fila de Perfil e Informes; resto de
/// carpetas y holograma IA) y suelo pulido. Son las imágenes del propio
/// diseño; la app pone encima las zonas táctiles, el estado del plan y el
/// aviso de la campana. En pantallas más altas que el diseño, el espacio
/// sobrante se reparte entre la cabecera, las filas y el suelo, sin deformar.
const double _anchoDiseno = 1205;
const double _altoCabecera = 190;
const double _altoA = 287; // y 190–477 del diseño
const double _altoB = 585; // y 477–1062 del diseño
const double _altoDiseno = _altoCabecera + _altoA + _altoB + 70;

/// Portada: igual que el diseño de referencia (EVOLUCIÓN Y PROGRESO ocupa el
/// lugar del antiguo escáner).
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
      // En el móvil se recortan los 30 px decorativos de cada lado del
      // diseño (las carpetas quedan enteras) para que todo se vea más grande.
      final f = math.min(r.maxWidth / (_anchoDiseno - 60), r.maxHeight / _altoDiseno);
      final ancho = _anchoDiseno * f;
      final alto = math.max(r.maxHeight, _altoDiseno * f);
      // El diseño queda entero y compacto, como en la imagen; lo que sobra de
      // alto en pantallas alargadas es suelo pulido bajo el holograma.
      const g1 = 0.0, g2 = 0.0;
      final yA = _altoCabecera + g1;
      final yB = yA + _altoA + g2;
      final yS = yB + _altoB;

      Widget imagen(String a, double y, double h) => Positioned(
          left: 0,
          top: y * f,
          width: ancho,
          height: h * f + 0.5,
          child: Image.asset('assets/portada/$a', fit: BoxFit.fill, excludeFromSemantics: true));

      Widget zona(Key clave, String etiqueta, double x0, double y0, double x1, double y1, VoidCallback al) {
        final w = math.max((x1 - x0) * f, 48.0), h = math.max((y1 - y0) * f, 48.0);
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

      // Coordenadas del diseño: fila superior (tramo A) y resto (tramo B).
      Widget carpetaA(Carpeta c, double x0, double y0, double x1, double y1) =>
          zona(Key('portada_${c.name}'), c.titulo, x0, yA + y0 - 190, x1, yA + y1 - 190, () => alAbrir(c));
      Widget carpetaB(Carpeta c, double x0, double y0, double x1, double y1) =>
          zona(Key('portada_${c.name}'), c.titulo, x0, yB + y0 - 477, x1, yB + y1 - 477, () => alAbrir(c));

      return Stack(children: [
        // Fondo a los lados (tableta): el propio diseño difuminado.
        Positioned.fill(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Image.asset('assets/portada/tablero_b.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
          ),
        ),
        Positioned.fill(child: Container(color: const Color(0x66071A3A))),
        ListView(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          children: [
            SizedBox(
              width: r.maxWidth,
              height: alto,
              child: ClipRect(
                child: OverflowBox(
                  minWidth: ancho,
                  maxWidth: ancho,
                  child: SizedBox(
                width: ancho,
                height: alto,
                child: Stack(children: [
                  imagen('cabecera.jpg', 0, _altoCabecera),
                  imagen('tablero_a.jpg', yA, _altoA),
                  Positioned(
                      left: 0,
                      top: yS * f - 0.5,
                      width: ancho,
                      bottom: 0,
                      child: Image.asset('assets/portada/suelo.jpg', fit: BoxFit.fill, excludeFromSemantics: true)),
                  imagen('tablero_b.jpg', yB, _altoB),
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
                  // Mes vigente y estado del plan, bajo el holograma IA.
                  Positioned(
                    left: 300 * f,
                    width: 605 * f,
                    top: (yS + 4) * f,
                    height: 40 * f + 18,
                    child: _EstadoPlan(plan: planDelMes, titulo: tituloDietaDelMes(fecha), escala: f),
                  ),
                  // Zonas táctiles sobre el diseño.
                  zona(const Key('boton_inicio'), 'Inicio', 48, 38, 172, 148, () {}),
                  zona(const Key('boton_avisos'), 'Avisos', 918, 38, 1032, 148, alAvisos ?? () {}),
                  zona(const Key('boton_ajustes'), 'Ajustes', 1043, 38, 1160, 148, alAjustes ?? () {}),
                  carpetaA(Carpeta.perfil, 185, 200, 565, 465),
                  carpetaA(Carpeta.informes, 632, 200, 1010, 468),
                  carpetaB(Carpeta.suplementacion, 48, 488, 356, 720),
                  carpetaB(Carpeta.dietaActual, 388, 483, 808, 855),
                  carpetaB(Carpeta.misDietas, 838, 488, 1152, 720),
                  carpetaB(Carpeta.compra, 58, 750, 368, 1000),
                  carpetaB(Carpeta.evolucion, 832, 750, 1146, 1000),
                  zona(const Key('boton_buscar_alimentos'), 'Buscar y analizar cualquier alimento con la IA', 430,
                      yB + 870 - 477, 770, yB + 1030 - 477, alBuscarAlimentos),
                ]),
                  ),
                ),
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

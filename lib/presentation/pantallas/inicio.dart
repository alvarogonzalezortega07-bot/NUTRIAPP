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

/// Portada hecha con las piezas del diseño de referencia (1205 px de ancho):
/// fondo (con la marca y los pulsadores), cada carpeta y el holograma IA
/// recortados de la imagen. Las carpetas mantienen su tamaño y proporción, y
/// el espacio que sobra en pantallas altas se reparte entre las filas, de
/// modo que no queda ningún hueco grande entre las carpetas y la barra.
const double _anchoDiseno = 1205;
const double _altoArriba = 230; // marca, pulsadores y lema
const double _altoDiseno = 1100; // hasta el estado del plan bajo el holograma

class _Pieza {
  const _Pieza(this.nombre, this.x0, this.y0, this.x1, this.y1, this.fila);
  final String nombre;
  final double x0, y0, x1, y1;
  final int fila; // 1, 2, 3 o 4 (holograma)
}

const _piezas = [
  _Pieza('perfil', 180, 195, 570, 470, 1),
  _Pieza('informes', 627, 195, 1015, 473, 1),
  _Pieza('suplementacion', 43, 483, 361, 725, 2),
  _Pieza('dietaActual', 383, 478, 813, 860, 2),
  _Pieza('misDietas', 833, 483, 1157, 725, 2),
  _Pieza('compra', 53, 745, 373, 1005, 3),
  _Pieza('evolucion', 827, 745, 1151, 1005, 3),
  _Pieza('pedestal', 390, 855, 810, 1045, 4),
];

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
      // En el móvil se recortan 30 px decorativos de cada lado (las carpetas
      // quedan enteras) para que todo se vea más grande.
      final f = math.min(r.maxWidth / (_anchoDiseno - 60), r.maxHeight / _altoDiseno);
      final ancho = _anchoDiseno * f;
      final alto = math.max(r.maxHeight, _altoDiseno * f);
      // Alto sobrante repartido entre las filas (en unidades del diseño).
      final sobra = math.max(0.0, alto / f - _altoDiseno);
      double desplazamiento(int fila) => switch (fila) {
            1 => sobra * 0.16,
            2 => sobra * 0.42,
            3 => sobra * 0.64,
            _ => sobra * 0.72,
          };
      final yEstado = 1050 + desplazamiento(4);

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

      // Pieza del diseño con su resplandor de neón.
      Widget pieza(_Pieza p) {
        final dy = desplazamiento(p.fila);
        final img = Image.asset('assets/portada/p_${p.nombre}.png', fit: BoxFit.fill, excludeFromSemantics: true);
        return Positioned(
          left: p.x0 * f,
          top: (p.y0 + dy) * f,
          width: (p.x1 - p.x0) * f,
          height: (p.y1 - p.y0) * f,
          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
            if (estiloActual.resplandor)
              Opacity(
                opacity: 0.55 + 0.4 * estiloActual.intensidad,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 14 * f + 3, sigmaY: 14 * f + 3),
                  child: Transform.scale(scale: 1.04, child: img),
                ),
              ),
            img,
          ]),
        );
      }

      Widget carpeta(Carpeta c) {
        final p = _piezas.firstWhere((x) => x.nombre == c.name);
        final dy = desplazamiento(p.fila);
        return zona(Key('portada_${c.name}'), c.titulo, p.x0, p.y0 + dy, p.x1, p.y1 + dy, () => alAbrir(c));
      }

      final ped = _piezas.last;
      final dyPed = desplazamiento(ped.fila);

      return Stack(children: [
        // Fondo a los lados (tableta): el propio fondo del diseño difuminado.
        Positioned.fill(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Image.asset('assets/portada/fondo_resto.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
          ),
        ),
        Positioned.fill(child: Container(color: const Color(0x55071A3A))),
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
                      // Fondo: la parte de arriba (marca y pulsadores) a escala;
                      // el resto se extiende hasta la barra inferior.
                      Positioned(
                          left: 0,
                          top: 0,
                          width: ancho,
                          height: _altoArriba * f + 0.5,
                          child: Image.asset('assets/portada/fondo_arriba.jpg',
                              fit: BoxFit.fill, excludeFromSemantics: true)),
                      Positioned(
                          left: 0,
                          top: _altoArriba * f,
                          width: ancho,
                          bottom: 0,
                          child: Image.asset('assets/portada/fondo_resto.jpg',
                              fit: BoxFit.fill, excludeFromSemantics: true)),
                      for (final p in _piezas) pieza(p),
                      // Marca (accesible) y versión instalada.
                      Positioned(
                        left: 365 * f,
                        top: 0,
                        width: 470 * f,
                        height: 215 * f,
                        child: Semantics(
                            container: true, label: 'NUTRIAPP IA', header: true, child: const SizedBox.expand()),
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
                        top: yEstado * f,
                        height: 40 * f + 18,
                        child: _EstadoPlan(plan: planDelMes, titulo: tituloDietaDelMes(fecha), escala: f),
                      ),
                      // Zonas táctiles.
                      zona(const Key('boton_inicio'), 'Inicio', 48, 38, 172, 148, () {}),
                      zona(const Key('boton_avisos'), 'Avisos', 918, 38, 1032, 148, alAvisos ?? () {}),
                      zona(const Key('boton_ajustes'), 'Ajustes', 1043, 38, 1160, 148, alAjustes ?? () {}),
                      for (final c in [
                        Carpeta.perfil,
                        Carpeta.informes,
                        Carpeta.suplementacion,
                        Carpeta.dietaActual,
                        Carpeta.misDietas,
                        Carpeta.compra,
                        Carpeta.evolucion,
                      ])
                        carpeta(c),
                      zona(const Key('boton_buscar_alimentos'), 'Buscar y analizar cualquier alimento con la IA',
                          ped.x0 + 40, ped.y0 + dyPed, ped.x1 - 40, ped.y1 + dyPed, alBuscarAlimentos),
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

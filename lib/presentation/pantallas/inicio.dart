import 'dart:math' as math;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/estilo.dart';
import '../widgets/fondo_ecosistema.dart';
import '../widgets/portada/carpeta_holografica.dart';
import '../widgets/portada/distribucion_portada.dart';
import '../widgets/portada/holograma_ia.dart';

const _meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

/// Título del plan del mes local vigente, p. ej. «DIETA - NOVIEMBRE 2026».
String tituloDietaDelMes(DateTime fecha) =>
    'DIETA - ${_meses[fecha.month - 1]} ${fecha.year}';

/// Recursos gráficos de la portada (para precargarlos en pruebas y capturas).
const recursosPortada = [
  recursoFondoEcosistema,
  'assets/portada/m_logo.png',
  'assets/portada/boton_inicio.png',
  'assets/portada/boton_avisos.png',
  'assets/portada/boton_ajustes.png',
  'assets/portada/c2_perfil.png',
  'assets/portada/c2_informes.png',
  'assets/portada/c2_suplementacion.png',
  'assets/portada/c2_dietaActual.png',
  'assets/portada/c2_misDietas.png',
  'assets/portada/c2_compra.png',
  'assets/portada/c2_evolucion.png',
  'assets/portada/c2_plataforma.png',
  'assets/portada/ilu_perfil.png',
  'assets/portada/ilu_informes.png',
  'assets/portada/ilu_suplementacion.png',
  'assets/portada/ilu_dietaActual.png',
  'assets/portada/ilu_misDietas.png',
  'assets/portada/ilu_compra.png',
  'assets/portada/ilu_evolucion.png',
];

/// Portada de NUTRIAPP según el diseño de referencia, montada con piezas
/// separadas: fondo y decoración, carpetas dibujadas con Flutter,
/// ilustraciones en alta resolución, rótulos de texto real, marca, pulsadores
/// y holograma IA. La distribución se calcula para cada pantalla
/// ([DistribucionPortada]): vertical u horizontal, respetando las áreas
/// seguras y sin carpetas cortadas ni deformadas.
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
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: LayoutBuilder(builder: (context, r) {
        final d = DistribucionPortada.calcular(
          Size(r.maxWidth, r.maxHeight),
          arriba: pad.top,
          abajo: pad.bottom,
          izquierdaSegura: pad.left,
          derechaSegura: pad.right,
        );
        final w = r.maxWidth;
        return Stack(children: [
          ListView(
            padding: EdgeInsets.zero,
            physics: d.alto > r.maxHeight + 1 ? const ClampingScrollPhysics() : const NeverScrollableScrollPhysics(),
            children: [
              SizedBox(
                width: w,
                height: d.alto,
                child: Stack(clipBehavior: Clip.none, children: [
                  // Fondo del diseño alineado con las carpetas, exactamente
                  // como en el diseño matriz. Es opaco y cubre el fondo
                  // común (sin decoración repetida); arriba y abajo continúa
                  // con los colores de los bordes de la propia imagen.
                  if (d.lienzo != null) ...[
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF02345A), Color(0xFF0A6FA8), Color(0xFF0A6FA8), Color(0xFF00284B)],
                              stops: [0, 0.3, 0.7, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: d.lienzo!,
                      child: IgnorePointer(
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (b) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                            stops: [0, 0.07, 0.92, 1],
                          ).createShader(b),
                          child: Image.asset(recursoFondoEcosistema,
                              fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
                        ),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: d.lienzo!,
                      child: IgnorePointer(child: CustomPaint(painter: PintorEcosistema(estiloActual.intensidad, suelo: 0.80))),
                    ),
                  ],
                  ..._cabecera(d, w),
                  Positioned.fromRect(rect: d.holograma, child: HologramaIa(alPulsar: alBuscarAlimentos)),
                  for (final e in d.carpetas.entries)
                    Positioned.fromRect(
                      rect: e.value,
                      child: CarpetaDiseno(
                        carpeta: e.key,
                        unaLinea: d.modo == ModoPortada.horizontal && e.key != Carpeta.dietaActual,
                        alPulsar: () => alAbrir(e.key),
                      ),
                    ),
                  Positioned.fromRect(
                    rect: d.estado,
                    child: _EstadoPlan(plan: planDelMes, titulo: tituloDietaDelMes(fecha)),
                  ),
                ]),
              ),
            ],
          ),
        ]);
      }),
    );
  }

  List<Widget> _cabecera(DistribucionPortada d, double ancho) {
    final c = d.cabecera;
    final der = ancho - c.right;
    final b = d.boton;
    final m = d.margenBotones;
    final y = c.top + math.min(c.height * 0.10, 14);
    return [
      // Marca del diseño matriz (hojas, NUTRIAPP, pulso con «IA» y lema),
      // recortada de la referencia.
      Positioned.fromRect(
        rect: Rect.fromLTRB(d.logo.left, d.logo.top, d.logo.right, math.max(d.logo.bottom, d.lema.bottom)),
        child: Semantics(
          container: true,
          header: true,
          label: 'NUTRIAPP IA',
          excludeSemantics: true,
          child: Image.asset('assets/portada/m_logo.png',
              fit: BoxFit.contain, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        ),
      ),
      Positioned(
        left: c.left + m,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_inicio'),
          imagen: 'assets/portada/boton_inicio.png',
          etiqueta: 'Inicio',
          icono: Icons.home_outlined,
          neon: const Color(0xFF4DFF7A),
          alPulsar: () => alAbrir(Carpeta.inicio),
        ),
      ),
      Positioned(
        right: der + m + b + b * 0.18,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_avisos'),
          imagen: 'assets/portada/boton_avisos.png',
          etiqueta: hayAvisos ? 'Avisos pendientes' : 'Avisos',
          icono: Icons.notifications_none_rounded,
          neon: const Color(0xFFFFB347),
          punto: hayAvisos,
          alPulsar: alAvisos,
        ),
      ),
      Positioned(
        right: der + m,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_ajustes'),
          imagen: 'assets/portada/boton_ajustes.png',
          etiqueta: 'Ajustes',
          icono: Icons.settings_rounded,
          neon: const Color(0xFFFFC857),
          alPulsar: alAjustes,
        ),
      ),
      if (version.isNotEmpty)
        Positioned(
          right: der + m,
          top: y + b + 3,
          child: Text(version,
              key: const Key('version_portada'),
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 3)])),
        ),
    ];
  }
}

/// Rótulos de la portada: texto real, en mayúsculas y con saltos de línea
/// intencionados (nunca palabras partidas con guion). Cada rótulo se ajusta
/// al tamaño de su carpeta (como en el diseño), sin pasar de 1,4 veces el
/// menor de su grupo (superiores o laterales) para que el conjunto quede
/// armónico; DIETA ACTUAL, la protagonista, va mayor y en cursiva.
({Map<Carpeta, String> textos, Map<Carpeta, double> tam}) rotulosPortada(DistribucionPortada d) {
  final textos = {
    for (final c in d.carpetas.keys)
      c: d.modo == ModoPortada.horizontal && c != Carpeta.dietaActual
          ? c.tituloPortada.replaceAll('\n', ' ')
          : c.tituloPortada,
  };
  final superiores = d.modo == ModoPortada.vertical ? {Carpeta.perfil, Carpeta.informes} : <Carpeta>{};
  final cabe = {
    for (final e in d.carpetas.entries)
      e.key: CarpetaHolografica.tamanoQueCabe(textos[e.key]!, e.value.size,
              pestanaIzquierda: e.key == Carpeta.perfil, cursiva: e.key == Carpeta.dietaActual)
          .clamp(9.0, 40.0)
          .toDouble(),
  };
  double minimo(bool Function(Carpeta) en) => cabe.entries
      .where((e) => e.key != Carpeta.dietaActual && en(e.key))
      .fold(double.infinity, (m, e) => math.min(m, e.value));
  final minLat = minimo((c) => !superiores.contains(c));
  final minSup = superiores.isEmpty ? minLat : minimo(superiores.contains);
  final tam = <Carpeta, double>{};
  for (final c in d.carpetas.keys) {
    if (c == Carpeta.dietaActual) {
      tam[c] = math.min(cabe[c]!, math.max(minLat, minSup) * 1.7);
    } else {
      final base = superiores.contains(c) ? minSup : minLat;
      tam[c] = math.min(cabe[c]!, base * 1.4);
    }
  }
  return (textos: textos, tam: tam);
}

/// Pulsador cuadrado de cristal con borde de neón (cabecera).
class _BotonCabecera extends StatelessWidget {
  const _BotonCabecera({
    required this.clave,
    required this.etiqueta,
    required this.icono,
    required this.neon,
    required this.alPulsar,
    this.punto = false,
    this.imagen,
  });

  final Key clave;
  final String etiqueta;
  final IconData icono;
  final Color neon;
  final VoidCallback? alPulsar;
  final bool punto;

  /// Pulsador recortado del diseño matriz (cristal, borde y resplandor
  /// idénticos); el punto rojo solo aparece si hay avisos pendientes.
  final String? imagen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final s = r.maxWidth;
      final radio = BorderRadius.circular(s * 0.24);
      return Semantics(
        button: true,
        label: etiqueta,
        onTap: alPulsar,
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          if (imagen != null)
            // La imagen incluye el resplandor: el cristal visible (125 × 108
            // del diseño) ocupa el ancho del pulsador.
            Positioned(
              left: -s * 0.088,
              width: s * 1.152,
              top: s * 0.5 - s * 1.152 * 134 / 144 / 2,
              height: s * 1.152 * 134 / 144,
              child: Image.asset(imagen!, fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
            )
          else
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radio,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCC17457E), Color(0xE6061A3A)],
                ),
                border: Border.all(color: Color.lerp(neon, Colors.white, 0.25)!, width: math.max(1.4, s * 0.035)),
                boxShadow: [
                  BoxShadow(color: neon.withValues(alpha: 0.65), blurRadius: s * 0.28),
                  BoxShadow(color: neon.withValues(alpha: 0.25), blurRadius: s * 0.05, spreadRadius: s * 0.02),
                ],
              ),
              child: Center(
                child: Icon(icono, size: s * 0.56, color: Colors.white, shadows: [Shadow(color: neon, blurRadius: s * 0.18)]),
              ),
            ),
          ),
          if (punto)
            Positioned(
              right: s * 0.14,
              top: s * 0.12,
              child: Container(
                width: s * 0.2,
                height: s * 0.2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFF2D3A),
                  border: Border.all(color: Colors.white, width: 1),
                  boxShadow: const [BoxShadow(color: Color(0xAAFF2D3A), blurRadius: 6)],
                ),
              ),
            ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(key: clave, onTap: alPulsar, borderRadius: radio, splashColor: neon.withValues(alpha: 0.3)),
            ),
          ),
        ]),
      );
    });
  }
}






class _EstadoPlan extends StatelessWidget {
  const _EstadoPlan({this.plan, required this.titulo});

  final Future<PlanMensual?>? plan;
  final String titulo;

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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xCC06213F),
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
                        fontFamily: 'Montserrat',
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6)),
                const SizedBox(width: 8),
                Icon(p == null ? Icons.schedule_rounded : Icons.event_available_rounded,
                    color: p == null ? const Color(0xFFFFC94D) : const Color(0xFF7CFF4F), size: 15),
                const SizedBox(width: 4),
                Text(estado,
                    style: const TextStyle(
                        fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        );
      },
    );
  }
}

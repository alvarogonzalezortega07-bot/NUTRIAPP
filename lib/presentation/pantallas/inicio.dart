import 'dart:math' as math;

import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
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
const double _altoArriba = 480; // marca, pulsadores, lema y decoración superior
const double _altoDiseno = 1100; // hasta el estado del plan bajo el holograma

/// Carpeta del diseño: posición horizontal en la imagen, tamaño original y
/// cortes del marco (parte superior, centro estirable y base) y del contenido
/// (ilustración y rótulo, que nunca se deforman).
class _Pieza {
  const _Pieza(this.nombre, this.x0, this.w, this.h, this.corteSup, this.corteInf, this.cx, this.cw, this.ch);
  final String nombre;
  final double x0, w, h, corteSup, corteInf, cx, cw, ch;
}

const _perfil = _Pieza('perfil', 180, 390, 275, 82, 231, 10, 371, 221);
const _informes = _Pieza('informes', 627, 388, 278, 82, 233, 11, 368, 222);
const _suplementacion = _Pieza('suplementacion', 43, 318, 242, 74, 203, 10, 298, 191);
const _dieta = _Pieza('dietaActual', 383, 430, 382, 92, 320, 10, 410, 329);
const _misDietas = _Pieza('misDietas', 833, 324, 242, 73, 203, 11, 304, 192);
const _compra = _Pieza('compra', 53, 320, 260, 73, 218, 10, 300, 212);
const _evolucion = _Pieza('evolucion', 827, 324, 260, 74, 218, 10, 305, 211);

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
    // La portada se dibuja también bajo la barra de estado (hora y batería).
    final arriba = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(builder: (context, r) {
      // En el móvil se recortan 30 px decorativos de cada lado (las carpetas
      // quedan enteras) para que todo se vea más grande.
      final f = math.min(r.maxWidth / (_anchoDiseno - 60), (r.maxHeight - arriba) / _altoDiseno);
      final ancho = _anchoDiseno * f;
      final alto = math.max(r.maxHeight, _altoDiseno * f + arriba);
      final y0 = arriba / f; // inicio del diseño (bajo la barra de estado)
      final total = alto / f; // alto de la pantalla en unidades del diseño
      // Las carpetas se alargan en vertical (marco y cristal; la ilustración y
      // el rótulo conservan su proporción) para llenar la pantalla: las de
      // arriba y las de los lados por igual, y DIETA ACTUAL, la principal, es
      // la más alta. En la tableta conservan el tamaño de la imagen.
      const sep = 28.0;
      final inicioFilas = y0 + 222;
      final disponible = math.max(0.0, total - 20 - 58 - inicioFilas);
      final k = ((disponible - 2 * sep) / (275 + 502)).clamp(1.0, 2.6);
      final kd = math.max(1.0, (502 * k + sep - 200) / 382);
      final yFila1 = inicioFilas;
      final yBloque = yFila1 + 278 * k + sep;
      final ySup2 = yBloque + 242 * k + sep;
      final yDieta = yBloque - 4;
      final yPedestal = yDieta + 382 * kd + 10;
      final yFin = math.max(ySup2 + 260 * k, yPedestal + 190);
      final yEstado = yFin + 8;

      final cajas = <_Pieza, Rect>{
        _perfil: Rect.fromLTWH(_perfil.x0, yFila1, _perfil.w, _perfil.h * k),
        _informes: Rect.fromLTWH(_informes.x0, yFila1, _informes.w, _informes.h * k),
        _suplementacion: Rect.fromLTWH(_suplementacion.x0, yBloque, _suplementacion.w, _suplementacion.h * k),
        _misDietas: Rect.fromLTWH(_misDietas.x0, yBloque, _misDietas.w, _misDietas.h * k),
        _dieta: Rect.fromLTWH(_dieta.x0, yDieta, _dieta.w, _dieta.h * kd),
        _compra: Rect.fromLTWH(_compra.x0, ySup2, _compra.w, _compra.h * k),
        _evolucion: Rect.fromLTWH(_evolucion.x0, ySup2, _evolucion.w, _evolucion.h * k),
      };
      final ped = Rect.fromLTWH(390, yPedestal, 420, 190);

      Widget capa(String a, double x, double y, double w, double h, {BoxFit fit = BoxFit.fill}) => Positioned(
          left: x * f,
          top: y * f,
          width: w * f,
          height: h * f + 0.5,
          child: Image.asset('assets/portada/$a', fit: fit, excludeFromSemantics: true));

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

      // Carpeta alargada: marco en tres partes (la central se estira) con su
      // resplandor de neón y el contenido centrado sin deformar.
      Widget carpetaAlta(_Pieza p) {
        final r = cajas[p]!;
        final hSup = p.corteSup, hInf = p.h - p.corteInf;
        final hMed = r.height - hSup - hInf;
        Widget marco() => Column(children: [
              SizedBox(
                  height: hSup * f,
                  child: Image.asset('assets/portada/m_${p.nombre}_sup.png',
                      fit: BoxFit.fill, width: double.infinity, excludeFromSemantics: true)),
              SizedBox(
                  height: hMed * f,
                  child: Image.asset('assets/portada/m_${p.nombre}_med.png',
                      fit: BoxFit.fill, width: double.infinity, excludeFromSemantics: true)),
              SizedBox(
                  height: hInf * f,
                  child: Image.asset('assets/portada/m_${p.nombre}_inf.png',
                      fit: BoxFit.fill, width: double.infinity, excludeFromSemantics: true)),
            ]);
        final yContenido = (r.height - p.ch) / 2 + 6;
        return Positioned(
          left: r.left * f,
          top: r.top * f,
          width: r.width * f,
          height: r.height * f,
          child: Stack(clipBehavior: Clip.none, children: [
            if (estiloActual.resplandor)
              Positioned.fill(
                child: Opacity(
                  opacity: 0.55 + 0.4 * estiloActual.intensidad,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 14 * f + 3, sigmaY: 14 * f + 3),
                    child: marco(),
                  ),
                ),
              ),
            Positioned.fill(child: marco()),
            Positioned(
              left: p.cx * f,
              top: yContenido * f,
              width: p.cw * f,
              height: p.ch * f,
              child: Image.asset('assets/portada/c_${p.nombre}.png', fit: BoxFit.fill, excludeFromSemantics: true),
            ),
          ]),
        );
      }

      Widget carpeta(Carpeta c) {
        final p = cajas.keys.firstWhere((x) => x.nombre == c.name);
        final r = cajas[p]!;
        return zona(Key('portada_${c.name}'), c.titulo, r.left, r.top, r.right, r.bottom, () => alAbrir(c));
      }

      final ySuelo = math.max(yFin - 100, total - 180);

      return AnnotatedRegion<SystemUiOverlayStyle>(
        // Hora y batería en blanco sobre el fondo del diseño.
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
        // Fondo nítido a los lados (tableta): la misma textura futurista.
        Positioned.fill(
          child: Image.asset('assets/portada/fondo_lados.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
        ),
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
                      // Fondo del diseño en toda la pantalla, sin estirar su
                      // decoración: neblina central, suelo pulido con luces,
                      // cabecera con la silueta, el batido y las mancuernas.
                      Positioned(
                        left: 0,
                        top: (y0 + 300) * f,
                        width: ancho,
                        height: (ySuelo - y0 - 260) * f,
                        child: _bordes(
                            ancho > r.maxWidth + 2,
                            Image.asset('assets/portada/fondo_medio.jpg',
                                fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true)),
                      ),
                      Positioned(
                        left: 0,
                        top: ySuelo * f,
                        width: ancho,
                        bottom: 0,
                        child: _fundido(
                            arriba: true,
                            abajo: false,
                            child: _bordes(
                                ancho > r.maxWidth + 2,
                                Image.asset('assets/portada/fondo_suelo.jpg',
                                    fit: BoxFit.fill, excludeFromSemantics: true))),
                      ),
                      // Continuación bajo la barra de estado (reflejo del cielo).
                      if (y0 > 0)
                        Positioned(
                          left: 0,
                          top: 0,
                          width: ancho,
                          height: arriba + 1,
                          child: Transform.flip(
                            flipY: true,
                            child: Image.asset('assets/portada/fondo_arriba.jpg',
                                fit: BoxFit.fitWidth, alignment: Alignment.topCenter, excludeFromSemantics: true),
                          ),
                        ),
                      Positioned(
                        left: 0,
                        top: y0 * f,
                        width: ancho,
                        height: _altoArriba * f,
                        child: _fundido(
                            arriba: false,
                            abajo: true,
                            child: _bordes(
                                ancho > r.maxWidth + 2,
                                Image.asset('assets/portada/fondo_arriba.jpg',
                                    fit: BoxFit.fill, excludeFromSemantics: true),
                                borde: 0.03)),
                      ),
                      // Detalle futurista nítido sobre la neblina: haces de luz,
                      // partículas y rejilla del suelo en perspectiva.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                              painter: _Ambiente(escala: f, horizonte: (yFin - 60) * f, inicio: (y0 + 380) * f)),
                        ),
                      ),
                      // Decoración de los lados, a su escala.
                      if (ancho > r.maxWidth + 2) capa('d_planta_izq.png', 0, y0 + 340, 140, 250),
                      if (ancho > r.maxWidth + 2) capa('d_planta_der.png', 1120, yBloque + 120, 85, 180),
                      if (ancho > r.maxWidth + 2) capa('d_lampara_izq.png', 0, ySup2 + 40, 70, 280),
                      if (ancho > r.maxWidth + 2) capa('d_lampara_der.png', 1140, ySup2 + 120, 65, 170),
                      for (final p in cajas.keys) carpetaAlta(p),
                      capa('p_pedestal.png', ped.left, ped.top, ped.width, ped.height),
                      // Marca (accesible) y versión instalada.
                      Positioned(
                        left: 365 * f,
                        top: arriba,
                        width: 470 * f,
                        height: 215 * f,
                        child: Semantics(
                            container: true, label: 'NUTRIAPP IA', header: true, child: const SizedBox.expand()),
                      ),
                      Positioned(
                        right: 40 * f,
                        top: arriba + 158 * f,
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
                          top: arriba + (66 - 13) * f,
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
                      zona(const Key('boton_inicio'), 'Inicio', 48, y0 + 38, 172, y0 + 148, () {}),
                      zona(const Key('boton_avisos'), 'Avisos', 918, y0 + 38, 1032, y0 + 148, alAvisos ?? () {}),
                      zona(const Key('boton_ajustes'), 'Ajustes', 1043, y0 + 38, 1160, y0 + 148, alAjustes ?? () {}),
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
                          ped.left + 40, ped.top, ped.right - 40, ped.bottom, alBuscarAlimentos),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ]),
      );
    });
  }
}

/// Ambiente futurista del fondo en las zonas libres (sin tapar nada).
class _Ambiente extends CustomPainter {
  const _Ambiente({required this.escala, required this.horizonte, required this.inicio});

  final double escala;
  final double horizonte;
  final double inicio;

  @override
  void paint(Canvas canvas, Size s) {
    final k = estiloActual.resplandor ? 0.5 + 0.5 * estiloActual.intensidad : 0.35;
    // Haces de luz verticales suaves.
    for (final (x, w) in [(0.30, 70.0), (0.70, 70.0), (0.5, 120.0)]) {
      final r = Rect.fromLTWH(s.width * x - w * escala, inicio, 2 * w * escala, horizonte - inicio);
      canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0x0042D8FF),
                const Color(0x2242D8FF).withValues(alpha: 0.13 * k),
                const Color(0x0042D8FF),
              ],
            ).createShader(r));
    }
    // Rejilla del suelo pulido en perspectiva.
    final linea = Paint()
      ..strokeWidth = 1
      ..color = const Color(0xFF7FE8FF).withValues(alpha: 0.18 * k);
    final cx = s.width / 2;
    for (var i = -12; i <= 12; i++) {
      canvas.drawLine(Offset(cx + i * s.width * 0.035, horizonte), Offset(cx + i * s.width * 0.20, s.height), linea);
    }
    for (var j = 1; j <= 10; j++) {
      final t = math.pow(j / 10, 1.7).toDouble();
      final y = horizonte + (s.height - horizonte) * t;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), linea);
    }
    // Partículas de luz.
    final rnd = math.Random(11);
    final p = Paint();
    for (var i = 0; i < 70; i++) {
      final y = inicio + rnd.nextDouble() * (s.height - inicio);
      final x = rnd.nextDouble() * s.width;
      p.color = Colors.white.withValues(alpha: (0.10 + rnd.nextDouble() * 0.35) * k);
      canvas.drawCircle(Offset(x, y), (0.8 + rnd.nextDouble() * 1.8) * escala * 3, p);
    }
  }

  @override
  bool shouldRepaint(covariant _Ambiente o) => o.escala != escala || o.horizonte != horizonte || o.inicio != inicio;
}

/// Funde el borde superior o inferior de una parte del fondo con la
/// continuación (sin cortes visibles).
/// En pantallas más anchas que el diseño (tableta) funde los laterales del
/// fondo con la textura de los lados para que no se vea ningún corte.
Widget _bordes(bool lleno, Widget child, {double borde = 0.13}) {
  if (lleno) return child;
  return ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (r) => LinearGradient(
      colors: const [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
      stops: [0, borde, 1 - borde, 1],
    ).createShader(r),
    child: child,
  );
}

Widget _fundido({required bool arriba, required bool abajo, required Widget child}) {
  if (!arriba && !abajo) return child;
  return ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (b) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        arriba ? const Color(0x00FFFFFF) : Colors.white,
        Colors.white,
        Colors.white,
        abajo ? const Color(0x00FFFFFF) : Colors.white,
      ],
      stops: [0, arriba ? 0.18 : 0, abajo ? 0.62 : 1, 1],
    ).createShader(b),
    child: child,
  );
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

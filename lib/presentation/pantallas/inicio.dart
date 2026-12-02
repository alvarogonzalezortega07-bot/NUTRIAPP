import 'dart:math' as math;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/estilo.dart';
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
  'assets/portada/fondo_cabecera.jpg',
  'assets/portada/fondo_medio.jpg',
  'assets/portada/logo_hojas.png',
  'assets/portada/d_planta_izq.png',
  'assets/portada/d_planta_der.png',
  'assets/portada/d_lampara_izq.png',
  'assets/portada/d_lampara_der.png',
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
        final rotulos = rotulosPortada(d);
        return Stack(children: [
          Positioned.fill(child: _Fondo(d: d)),
          ListView(
            padding: EdgeInsets.zero,
            physics: d.alto > r.maxHeight + 1 ? const ClampingScrollPhysics() : const NeverScrollableScrollPhysics(),
            children: [
              SizedBox(
                width: w,
                height: d.alto,
                child: Stack(clipBehavior: Clip.none, children: [
                  ..._cabecera(d, w),
                  Positioned.fromRect(rect: d.holograma, child: HologramaIa(alPulsar: alBuscarAlimentos)),
                  for (final e in d.carpetas.entries)
                    Positioned.fromRect(
                      rect: e.value,
                      child: CarpetaHolografica(
                        carpeta: e.key,
                        texto: rotulos.textos[e.key]!,
                        tamRotulo: rotulos.tam,
                        pestanaIzquierda: e.key == Carpeta.perfil,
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
      Positioned.fromRect(
        rect: d.logo,
        child: Semantics(container: true, header: true, label: 'NUTRIAPP IA', excludeSemantics: true, child: const _Marca()),
      ),
      Positioned(
        left: c.left + m,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_inicio'),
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

/// Rótulos de la portada con un único tamaño de letra para todas las
/// carpetas. En horizontal van en una línea; en vertical se elige, para
/// SUPLEMENTACIÓN, la partición silábica (SUPLEMEN-TACIÓN) si así el tamaño
/// común resulta claramente mayor.
({Map<Carpeta, String> textos, double tam}) rotulosPortada(DistribucionPortada d) {
  Map<Carpeta, String> textos(bool partir) => {
        for (final c in d.carpetas.keys)
          c: d.modo == ModoPortada.horizontal
              ? c.tituloPortada.replaceAll('\n', ' ')
              : (partir && c == Carpeta.suplementacion ? 'SUPLEMEN-\nTACIÓN' : c.tituloPortada),
      };
  double tam(Map<Carpeta, String> t) => CarpetaHolografica.tamanoComun({
        for (final e in d.carpetas.entries) e.key: (t[e.key]!, e.value.size, e.key == Carpeta.perfil),
      });
  final entero = textos(false);
  final partido = textos(true);
  final a = tam(entero), b = tam(partido);
  return b > a * 1.15 ? (textos: partido, tam: b) : (textos: entero, tam: a);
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
  });

  final Key clave;
  final String etiqueta;
  final IconData icono;
  final Color neon;
  final VoidCallback? alPulsar;
  final bool punto;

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

/// Marca: hojas verdes, NUTRIAPP en relieve, línea de pulso con «IA» y lema.
class _Marca extends StatelessWidget {
  const _Marca();

  @override
  Widget build(BuildContext context) {
    // Composición de tamaño fijo (300 × 172) que se ajusta a su caja sin
    // deformarse: todo es texto y dibujo vectorial salvo las hojas.
    return MediaQuery.withNoTextScaling(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 300,
          height: 172,
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned(
              top: 0,
              height: 46,
              child: Image.asset('assets/portada/logo_hojas.png',
                  fit: BoxFit.contain, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
            ),
            Positioned(
              top: 34,
              left: 0,
              right: 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Stack(children: [
                  // Contorno oscuro para el relieve.
                  Row(mainAxisSize: MainAxisSize.min, children: [_contorno('NUTRI'), _contorno('APP')]),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    _degradado('NUTRI', const [Color(0xFFFFFFFF), Color(0xFFDCE8F5), Color(0xFF8FA6C0)]),
                    _degradado('APP', const [Color(0xFFE8FF6A), Color(0xFF8BE81E), Color(0xFF2FA80A)]),
                  ]),
                ]),
              ),
            ),
            const Positioned(top: 98, left: 4, right: 4, height: 30, child: _Pulso()),
            const Positioned(
              top: 140,
              left: 0,
              right: 0,
              height: 26,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Nutrición Inteligente y Personalizada',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    color: Colors.white,
                    shadows: [
                      Shadow(color: Color(0xFF020A1C), blurRadius: 4),
                      Shadow(color: Color(0x8842D8FF), blurRadius: 10),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  static const _estiloMarca = TextStyle(
    fontFamily: 'Montserrat',
    fontWeight: FontWeight.w900,
    fontStyle: FontStyle.italic,
    fontSize: 52,
    letterSpacing: -0.5,
    height: 1.1,
  );

  static Widget _contorno(String t) => Text(t,
      style: _estiloMarca.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFF04122C)));

  static Widget _degradado(String t, List<Color> colores) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colores,
        ).createShader(r),
        child: Text(t, style: _estiloMarca.copyWith(color: Colors.white)),
      );
}

/// Línea de pulso verde a ambos lados del distintivo «IA».
class _Pulso extends StatelessWidget {
  const _Pulso();

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      const Expanded(child: CustomPaint(painter: _PintorPulso(false))),
      Container(
        width: 40,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xE6061A3A),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFF7CFF4F), width: 1.6),
          boxShadow: const [BoxShadow(color: Color(0x997CFF4F), blurRadius: 8)],
        ),
        child: const Text('IA',
            style: TextStyle(
                fontFamily: 'Montserrat', fontWeight: FontWeight.w900, fontSize: 17, color: Colors.white)),
      ),
      const Expanded(child: CustomPaint(painter: _PintorPulso(true))),
    ]);
  }
}

class _PintorPulso extends CustomPainter {
  const _PintorPulso(this.espejo);
  final bool espejo;

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2;
    // Trazado de electrocardiograma (de fuera hacia el distintivo).
    final pts = <Offset>[
      Offset(0, y),
      Offset(s.width * 0.38, y),
      Offset(s.width * 0.46, y - s.height * 0.42),
      Offset(s.width * 0.53, y + s.height * 0.40),
      Offset(s.width * 0.60, y - s.height * 0.20),
      Offset(s.width * 0.66, y),
      Offset(s.width, y),
    ];
    final p = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = espejo ? Offset(s.width - pts[i].dx, pts[i].dy) : pts[i];
      if (i == 0) {
        p.moveTo(o.dx, o.dy);
      } else {
        p.lineTo(o.dx, o.dy);
      }
    }
    final grad = LinearGradient(
      colors: espejo
          ? const [Color(0xFF7CFF4F), Color(0x007CFF4F)]
          : const [Color(0x007CFF4F), Color(0xFF7CFF4F)],
    ).createShader(Offset.zero & s);
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..shader = grad
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..shader = grad);
  }

  @override
  bool shouldRepaint(covariant _PintorPulso o) => o.espejo != espejo;
}

/// Fondo de la portada: cabecera del diseño (silueta anatómica, mancuernas,
/// batido y plantas) sin la marca ni los pulsadores, textura holográfica
/// nítida, arcos de luz, suelo en perspectiva y decoración en los bordes.
class _Fondo extends StatelessWidget {
  const _Fondo({required this.d});
  final DistribucionPortada d;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final w = r.maxWidth, h = r.maxHeight;
      final altoCab = w * 640 / 1205; // proporción original, sin estirar
      final ref = d.modo == ModoPortada.vertical ? w : h * 0.9;
      final horizonte = d.holograma.top + d.holograma.height * 0.55;
      return IgnorePointer(
        child: Stack(children: [
          const Positioned.fill(child: FondoFuturista()),
          Positioned.fill(
            child: Image.asset('assets/portada/fondo_medio.jpg',
                fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true),
          ),
          Positioned(
            left: 0,
            top: 0,
            width: w,
            height: altoCab,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (b) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.62, 1],
              ).createShader(b),
              child: Image.asset('assets/portada/fondo_cabecera.jpg',
                  fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _Ambiente(horizonte: math.min(horizonte, h - 40), arriba: d.cabecera.top)),
          ),
          // Decoración en los bordes, con su proporción original.
          Positioned(
              left: 0,
              top: d.cabecera.bottom + ref * 0.02,
              width: ref * 0.11,
              height: ref * 0.11 * 250 / 140,
              child: _deco('d_planta_izq.png')),
          Positioned(
              right: 0,
              top: d.cabecera.bottom + ref * 0.30,
              width: ref * 0.07,
              height: ref * 0.07 * 180 / 85,
              child: _deco('d_planta_der.png')),
          Positioned(
              left: 0,
              bottom: h - horizonte - ref * 0.05,
              width: ref * 0.055,
              height: ref * 0.055 * 280 / 70,
              child: _deco('d_lampara_izq.png')),
          Positioned(
              right: 0,
              bottom: h - horizonte - ref * 0.07,
              width: ref * 0.052,
              height: ref * 0.052 * 170 / 65,
              child: _deco('d_lampara_der.png')),
        ]),
      );
    });
  }

  Widget _deco(String a) => Opacity(
        opacity: 0.9,
        child: Image.asset('assets/portada/$a', fit: BoxFit.contain, excludeFromSemantics: true),
      );
}

/// Arcos de luz del techo, haces verticales, suelo pulido en perspectiva con
/// reflejos de colores y partículas: todo vectorial y nítido.
class _Ambiente extends CustomPainter {
  const _Ambiente({required this.horizonte, required this.arriba});

  final double horizonte;
  final double arriba;

  @override
  void paint(Canvas canvas, Size s) {
    final k = estiloActual.resplandor ? 0.5 + 0.5 * estiloActual.intensidad : 0.35;
    final w = s.width, h = s.height;
    // Arcos luminosos del techo (túnel holográfico).
    for (final (f, a) in [(0.78, 0.55), (0.96, 0.35)]) {
      final rect = Rect.fromCenter(center: Offset(w / 2, arriba + w * 0.30), width: w * f * 1.6, height: w * f * 0.9);
      canvas.drawArc(
          rect,
          math.pi * 1.06,
          math.pi * 0.88,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = const Color(0xFF8CEBFF).withValues(alpha: a * k)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    }
    // Haces de luz verticales suaves.
    for (final (x, ancho) in [(0.30, 0.07), (0.70, 0.07), (0.5, 0.12)]) {
      final r = Rect.fromLTWH(w * (x - ancho), arriba, 2 * ancho * w, horizonte - arriba);
      canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0x0042D8FF),
                const Color(0xFF42D8FF).withValues(alpha: 0.10 * k),
                const Color(0x0042D8FF),
              ],
            ).createShader(r));
    }
    // Suelo pulido: rejilla en perspectiva.
    final linea = Paint()
      ..strokeWidth = 1
      ..color = const Color(0xFF7FE8FF).withValues(alpha: 0.16 * k);
    final cx = w / 2;
    for (var i = -12; i <= 12; i++) {
      canvas.drawLine(Offset(cx + i * w * 0.035, horizonte), Offset(cx + i * w * 0.20, h), linea);
    }
    for (var j = 1; j <= 10; j++) {
      final t = math.pow(j / 10, 1.7).toDouble();
      final y = horizonte + (h - horizonte) * t;
      canvas.drawLine(Offset(0, y), Offset(w, y), linea);
    }
    // Reflejos de colores en el suelo (como las luces del diseño).
    for (final (x, color) in [
      (0.08, const Color(0xFFFFA63D)),
      (0.30, const Color(0xFF3FD8FF)),
      (0.70, const Color(0xFF3FD8FF)),
      (0.92, const Color(0xFF7CFF4F)),
    ]) {
      final r = Rect.fromCenter(center: Offset(w * x, h - 6), width: w * 0.26, height: 46);
      canvas.drawOval(
          r,
          Paint()
            ..shader = RadialGradient(colors: [color.withValues(alpha: 0.42 * k), color.withValues(alpha: 0)])
                .createShader(r));
    }
    // Partículas de luz.
    final rnd = math.Random(11);
    final p = Paint();
    for (var i = 0; i < 80; i++) {
      final y = arriba + rnd.nextDouble() * (h - arriba);
      final x = rnd.nextDouble() * w;
      p.color = Colors.white.withValues(alpha: (0.10 + rnd.nextDouble() * 0.35) * k);
      canvas.drawCircle(Offset(x, y), 0.6 + rnd.nextDouble() * 1.4, p);
    }
  }

  @override
  bool shouldRepaint(covariant _Ambiente o) => o.horizonte != horizonte || o.arriba != arriba;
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

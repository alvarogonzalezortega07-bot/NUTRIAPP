import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/asistente/instrucciones.dart';
import '../../application/suplementacion/servicio_suplementacion.dart';
import '../../domain/suplementacion/suplementos.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/estado_async.dart';
import '../widgets/vista_plan.dart';
import '../widgets/estilo.dart';

/// Carpeta 4 — SUPLEMENTACIÓN, en formato visual: anillo resumen, tarjetas
/// de color por suplemento (icono, estado, dato y barra) y el detalle
/// completo al tocar cada una.
class PantallaSuplementacion extends StatefulWidget {
  const PantallaSuplementacion({
    super.key,
    required this.servicio,
    required this.reloj,
    this.visible = true,
    this.alIrDieta,
  });

  final ServicioSuplementacion servicio;
  final DateTime Function() reloj;

  /// ARQ-35: con estado conservado, al volver a verse recarga datos.
  final bool visible;

  /// UX-12: CTA sin plan.
  final VoidCallback? alIrDieta;

  @override
  State<PantallaSuplementacion> createState() => _PantallaSuplementacionState();
}

class _PantallaSuplementacionState extends State<PantallaSuplementacion> {
  late Future<ResultadoSuplementacion> _futuro =
      widget.servicio.evaluar(widget.reloj());

  @override
  void didUpdateWidget(PantallaSuplementacion old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) _reintentar();
  }

  void _reintentar() {
    setState(() {
      _futuro = widget.servicio.evaluar(widget.reloj());
    });
  }

  static const _iconos = {
    'creatina': '💪',
    'omega3': '🐟',
    'vitamina_d': '☀️',
    'hierro': '🩸',
    'vitamina_b12': '🥩',
    'proteina': '🥛',
    'electrolitos': '💧',
  };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ResultadoSuplementacion>(
      future: _futuro,
      builder: (context, s) {
        if (s.hasError) {
          return EstadoError(
            accion: 'No se pudo evaluar tu suplementación',
            error: s.error,
            alReintentar: _reintentar,
          );
        }
        final r = s.data;
        if (r == null) {
          return const EstadoCarga(mensaje: 'Evaluando tu suplementación…');
        }
        final plan = r.plan;
        if (plan == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ExcludeSemantics(
                      child: Text('💊', style: TextStyle(fontSize: 56))),
                  const SizedBox(height: 12),
                  const Text(
                    'Genera la dieta del mes para evaluar tu suplementación '
                    'con lo que realmente comes.',
                    key: Key('suplementos_sin_plan'),
                    textAlign: TextAlign.center,
                  ),
                  if (widget.alIrDieta != null) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      key: const Key('cta_suple_dieta'),
                      onPressed: widget.alIrDieta,
                      icon: const Icon(Icons.restaurant_rounded),
                      label: const Text('Ir a Dieta actual'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        final valorar = r.evaluaciones
            .where((e) => e.estado == EstadoSuplemento.valorar)
            .length;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Aparicion(
              orden: 0,
              child: _Resumen(
                total: r.evaluaciones.length,
                valorar: valorar,
                titulo: tituloPlan(plan),
              ),
            ),
            if (r.ningunoAValorar)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: _Globo(
                  key: Key('sin_suplementos'),
                  texto:
                      'No se recomienda suplementación adicional: tu plan cubre lo evaluado.',
                ),
              ),
            Builder(
              builder: (context) {
                final (clave, instruccion) = comentarioSuplementos(
                  r.evaluaciones,
                );
                return ComentarioIa(clave: clave, instruccion: instruccion);
              },
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, c) {
                final columnas = c.maxWidth > 700 ? 3 : 2;
                final ancho = (c.maxWidth - 10 * (columnas - 1)) / columnas;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < r.evaluaciones.length; i++)
                      SizedBox(
                        width: ancho,
                        child: Aparicion(
                          orden: i + 1,
                          child: _Tarjeta(
                            r.evaluaciones[i],
                            icono: _iconos[r.evaluaciones[i].ficha.id] ?? '💊',
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              'NUTRIAPP no prescribe suplementos: señala cuáles conviene valorar con '
              'un profesional. Toca cada tarjeta para ver dosis estudiadas, '
              'precauciones y fuente oficial.',
              style: TextStyle(
                fontSize: 11.5,
                color: colorTextoPanelSecundario,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Panel resumen con anillo animado: cuántos conviene valorar.
class _Resumen extends StatelessWidget {
  const _Resumen({
    required this.total,
    required this.valorar,
    required this.titulo,
  });
  final int total;
  final int valorar;
  final String titulo;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.suplementacion;
    final ok = total - valorar;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: c.degradadoAccesible,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: c.colorOscuro.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // RA3-UX-08: anillo anunciado con su cifra.
          Semantics(
            label: '$ok de $total suplementos cubiertos',
            child: ExcludeSemantics(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: total == 0 ? 0 : ok / total),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => SizedBox(
                  width: 86,
                  height: 86,
                  child: CustomPaint(
                    painter: _Anillo(v),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$ok/$total',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                            ),
                          ),
                          const Text(
                            'cubiertos',
                            style:
                                TextStyle(color: Colors.white, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Pastilla('$ok no necesarios'),
                    _Pastilla('$valorar a valorar'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Anillo extends CustomPainter {
  _Anillo(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 6;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * v,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 9,
    );
  }

  @override
  bool shouldRepaint(_Anillo old) => old.v != v;
}

class _Pastilla extends StatelessWidget {
  const _Pastilla(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          t,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      );
}

/// Globo de mensaje (estilo bocadillo).
class _Globo extends StatelessWidget {
  const _Globo({super.key, required this.texto});
  final String texto;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fondoSuave(const Color(0xFFE8F7EE)),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: Text(
          texto,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: acentoTexto(const Color(0xFF14663C)),
          ),
        ),
      );
}

/// Tarjeta de color de cada suplemento; al tocarla se abre el detalle.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.e, {required this.icono});
  final Evaluacion e;
  final String icono;

  @override
  Widget build(BuildContext context) {
    final valorar = e.estado == EstadoSuplemento.valorar;
    final color = valorar ? const Color(0xFFF08C00) : const Color(0xFF14A05A);
    final fondo =
        fondoSuave(valorar ? const Color(0xFFFFF3E0) : const Color(0xFFE9F8EF));
    return Material(
      key: Key('suplemento_${e.ficha.id}'),
      color: fondo,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _detalle(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.25),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: ExcludeSemantics(
                      child: Text(icono, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            valorar ? 'Valorar' : 'Cubierto',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                e.ficha.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                ),
              ),
              if (e.dato != null) ...[
                const SizedBox(height: 4),
                Text(
                  e.dato!,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
              if (e.nivel != null) ...[
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: e.nivel!),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(7),
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.18),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      'Ver detalle',
                      style: TextStyle(
                        fontSize: 11,
                        color: colorTextoPanelSecundario,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: colorTextoPanelSecundario,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _detalle(BuildContext context) {
    final f = e.ficha;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Text(icono, style: const TextStyle(fontSize: 34)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    f.nombre,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _Globo(texto: '${e.estado.etiqueta}: ${e.motivo}'),
            _Apartado('🎯', 'Para qué sirve', f.utilidad),
            _Apartado('📏', 'Dosis estudiada', f.dosis),
            _Apartado(
              '⚠️',
              'Precauciones e interacciones',
              f.precauciones.map((p) => '• $p').join('\n'),
            ),
            _Apartado('📚', 'Fuente', f.fuente),
          ],
        ),
      ),
    );
  }
}

class _Apartado extends StatelessWidget {
  const _Apartado(this.emoji, this.titulo, this.texto);
  final String emoji;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fondoSuave(const Color(0xFFF6F3FF)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$emoji ${titulo.toUpperCase()}',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
                color: acentoTexto(const Color(0xFF6B2FD1)),
              ),
            ),
            const SizedBox(height: 4),
            Text(texto),
          ],
        ),
      );
}

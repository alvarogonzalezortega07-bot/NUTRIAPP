import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/hidratacion/servicio_hidratacion.dart';

const _agua1 = Color(0xFF4FD6FF);
const _agua2 = Color(0xFF1F6FE0);

/// Hidratación de hoy en la portada: anillo animado, +/− y vasos rápidos.
class TarjetaHidratacion extends StatefulWidget {
  const TarjetaHidratacion({super.key, required this.servicio});

  final ServicioHidratacion servicio;

  @override
  State<TarjetaHidratacion> createState() => _TarjetaHidratacionState();
}

class _TarjetaHidratacionState extends State<TarjetaHidratacion> {
  EstadoHidratacion? _e;

  @override
  void initState() {
    super.initState();
    unawaited(widget.servicio.hoy().then((e) {
      if (mounted) setState(() => _e = e);
    }));
  }

  Future<void> _sumar(int ml) async {
    final e = await widget.servicio.sumar(ml);
    if (mounted) setState(() => _e = e);
  }

  Future<void> _ajustes() async {
    final e = _e;
    if (e == null) return;
    var minutos = e.dia.minutosEjercicio;
    var calor = e.dia.calor;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ajustar el objetivo de hoy',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
              ),
              const SizedBox(height: 10),
              const Text('Ejercicio hoy'),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in const [0, 30, 60, 90, 120])
                    ChoiceChip(
                      key: Key('ejercicio_$m'),
                      label: Text(m == 0 ? 'Nada' : '$m min'),
                      selected: minutos == m,
                      onSelected: (_) => set(() => minutos = m),
                    ),
                ],
              ),
              SwitchListTile(
                key: const Key('interruptor_calor'),
                contentPadding: EdgeInsets.zero,
                value: calor,
                onChanged: (v) => set(() => calor = v),
                title: const Text('Hace calor o sudo mucho'),
              ),
              const Text(
                'Base EFSA: 2,5 L (hombres) y 2,0 L (mujeres) de agua total al día; '
                'el 80 % se bebe. Se añaden 500 ml por hora de ejercicio y 500 ml '
                'con calor, hasta un máximo de 4 L. Si tienes una enfermedad renal o '
                'cardiaca, sigue la pauta de tu médico.',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF4A5A50)),
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const Key('guardar_hidratacion'),
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  backgroundColor: _agua2,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: const Text('GUARDAR'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    final n = await widget.servicio.ajustar(
      minutosEjercicio: minutos,
      calor: calor,
    );
    if (mounted) setState(() => _e = n);
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    return Container(
      key: const Key('tarjeta_hidratacion'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8BE9FF), _agua1, _agua2],
          stops: [0.0, 0.35, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: _agua2.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: e == null
          ? const SizedBox(
              height: 110,
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            )
          : Row(
              children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: e.progreso),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => CustomPaint(
                      painter: _Anillo(v),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.water_drop_rounded,
                                color: Colors.white, size: 22),
                            Text(
                              '${(v * 100).round()} %',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ],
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
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'HIDRATACIÓN DE HOY',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          IconButton(
                            key: const Key('ajustes_hidratacion'),
                            tooltip: 'Ajustar objetivo',
                            onPressed: _ajustes,
                            icon: const Icon(
                              Icons.tune_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${e.dia.ml} / ${e.objetivoMl} ml',
                        key: const Key('ml_hidratacion'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (e.restriccionLiquidos) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'Restricción de líquidos en tus informes: objetivo conservador. Sigue la pauta de tu médico.',
                          key: Key('aviso_restriccion_liquidos'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _Boton(
                            '−250',
                            const Key('menos_250'),
                            () => _sumar(-250),
                          ),
                          _Boton(
                            '+250',
                            const Key('mas_250'),
                            () => _sumar(250),
                          ),
                          _Boton(
                            '+500',
                            const Key('mas_500'),
                            () => _sumar(500),
                          ),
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

class _Boton extends StatelessWidget {
  const _Boton(this.texto, this.clave, this.alPulsar);
  final String texto;
  final Key clave;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => FilledButton(
        key: clave,
        onPressed: alPulsar,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: 0.95),
          foregroundColor: _agua2,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w900),
        ),
        child: Text(texto),
      );
}

class _Anillo extends CustomPainter {
  _Anillo(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 7;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11,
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
        ..strokeWidth = 11,
    );
  }

  @override
  bool shouldRepaint(covariant _Anillo old) => old.v != v;
}

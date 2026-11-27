import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/evolucion/servicio_evolucion.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/modelos.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/cabecera_carpeta.dart';

String _n(double v, [int d = 1]) => v.toStringAsFixed(d).replaceAll('.', ',');
String _f(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Carpeta EVOLUCIÓN Y PROGRESO (módulo 13, seguimiento básico).
class PantallaEvolucion extends StatefulWidget {
  const PantallaEvolucion({super.key, required this.servicio, required this.reloj});

  final ServicioEvolucion servicio;
  final DateTime Function() reloj;

  @override
  State<PantallaEvolucion> createState() => _PantallaEvolucionState();
}

class _PantallaEvolucionState extends State<PantallaEvolucion> {
  List<Medicion>? _m;
  ResumenEvolucion? _r;
  Sexo? _sexo;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final m = await widget.servicio.listar();
    final (r, sexo) = await widget.servicio.resumen();
    if (mounted) {
      setState(() {
        _m = m;
        _r = r;
        _sexo = sexo;
      });
    }
  }

  Future<void> _anadir() async {
    final guardado = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _HojaMedicion(servicio: widget.servicio, fecha: widget.reloj()),
    );
    if (guardado == true) await _cargar();
  }

  Future<void> _borrar(Medicion m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar esta medición?'),
        content: Text('${_f(m.fecha)} · ${_n(m.pesoKg)} kg'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
              key: const Key('confirmar_borrar_medicion'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) {
      await widget.servicio.borrar(m.id);
      await _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.evolucion;
    final m = _m;
    if (m == null) return const Center(child: CircularProgressIndicator());
    final r = _r;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
          orden: 0,
          child: CabeceraCarpeta(
            carpeta: c,
            pie: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (r != null)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ChipCabecera(
                        icono: Icons.monitor_weight_rounded,
                        texto: '${_n(r.actual.pesoKg)} kg',
                        carpeta: c),
                    ChipCabecera(
                        icono: r.cambioKg <= 0
                            ? Icons.trending_down_rounded
                            : Icons.trending_up_rounded,
                        texto: '${r.cambioKg > 0 ? '+' : ''}${_n(r.cambioKg)} kg desde el inicio',
                        carpeta: c),
                    if (r.ritmoKgSemana != null)
                      ChipCabecera(
                          icono: Icons.speed_rounded,
                          texto: '${r.ritmoKgSemana! > 0 ? '+' : ''}${_n(r.ritmoKgSemana!, 2)} kg/semana',
                          carpeta: c),
                  ]),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('boton_anadir_medicion'),
                  onPressed: _anadir,
                  icon: const Icon(Icons.add_rounded, size: 26),
                  label: const Text('AÑADIR MEDICIÓN',
                      style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.8)),
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: c.colorOscuro,
                      minimumSize: const Size.fromHeight(54)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (m.isEmpty)
          const Aparicion(
            orden: 1,
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Aún no hay mediciones. Añade tu peso (y, si quieres, cintura, '
                'cadera y grasa corporal) para ver tu evolución.',
                key: Key('evolucion_vacia'),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else ...[
          Aparicion(orden: 1, child: _Grafica(mediciones: m)),
          const SizedBox(height: 12),
          if (r != null) Aparicion(orden: 2, child: _Indicadores(r: r, sexo: _sexo)),
          if (r != null)
            Builder(builder: (context) {
              final (clave, instruccion) = comentarioEvolucion(r);
              return ComentarioIa(clave: clave, instruccion: instruccion);
            }),
          const SizedBox(height: 12),
          Aparicion(
            orden: 3,
            child: Card(
              color: Colors.white,
              child: Column(children: [
                for (final x in m)
                  ListTile(
                    key: Key('medicion_${x.id}'),
                    leading: Icon(Icons.event_note_rounded, color: c.colorOscuro),
                    title: Text('${_n(x.pesoKg)} kg',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text([
                      _f(x.fecha),
                      if (x.cinturaCm != null) 'cintura ${_n(x.cinturaCm!)} cm',
                      if (x.caderaCm != null) 'cadera ${_n(x.caderaCm!)} cm',
                      if (x.grasaPct != null) 'grasa ${_n(x.grasaPct!)} % (estimación)',
                    ].join(' · ')),
                    trailing: IconButton(
                      tooltip: 'Eliminar',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => _borrar(x),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ],
    );
  }
}

class _Indicadores extends StatelessWidget {
  const _Indicadores({required this.r, required this.sexo});

  final ResumenEvolucion r;
  final Sexo? sexo;

  @override
  Widget build(BuildContext context) {
    Widget fila(String n, String v, Riesgo? riesgo) {
      final color = switch (riesgo) {
        Riesgo.saludable => const Color(0xFF178A4C),
        Riesgo.aumentado => const Color(0xFFD97A00),
        Riesgo.alto => const Color(0xFFC62828),
        null => ColoresApp.texto,
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(flex: 2, child: Text(n)),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(riesgo == null ? v : '$v · ${riesgo.etiqueta}',
                textAlign: TextAlign.end,
                style: TextStyle(fontWeight: FontWeight.w800, color: color)),
          ),
        ]),
      );
    }

    final ica = r.cinturaAltura;
    final icc = r.cinturaCadera;
    final s = sexo;
    return Card(
      key: const Key('indicadores_evolucion'),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('INDICADORES',
                style: TextStyle(
                    fontSize: 11.5,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    color: ColoresApp.textoSecundario)),
            const SizedBox(height: 6),
            fila('Cambio total',
                '${r.cambioKg > 0 ? '+' : ''}${_n(r.cambioKg)} kg (${_n(r.cambioPct)} %)', null),
            if (r.imc != null) fila('IMC', _n(r.imc!), null),
            if (ica != null)
              fila('Cintura / altura', _n(ica, 2), riesgoCinturaAltura(ica)),
            if (icc != null && s != null)
              fila('Cintura / cadera', _n(icc, 2), riesgoCinturaCadera(icc, s)),
            for (final a in r.avisos)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('⚠️ $a', style: const TextStyle(color: Color(0xFFB45F00))),
              ),
            const SizedBox(height: 6),
            const Text(
              'Criterios: cintura/altura según NICE (0,40–0,49 saludable; '
              '0,50–0,59 aumentado; ≥ 0,60 alto); cintura/cadera según OMS '
              '(≥ 0,90 hombres, ≥ 0,85 mujeres). Ritmo: recta de mínimos '
              'cuadrados. Orientativo; no sustituye una valoración profesional.',
              style: TextStyle(fontSize: 10.5, color: ColoresApp.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grafica extends StatelessWidget {
  const _Grafica({required this.mediciones});

  final List<Medicion> mediciones;

  @override
  Widget build(BuildContext context) {
    final m = List.of(mediciones)..sort((a, b) => a.fecha.compareTo(b.fecha));
    return Card(
      key: const Key('grafica_peso'),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('PESO (kg)',
                style: TextStyle(
                    fontSize: 11.5,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    color: ColoresApp.textoSecundario)),
            const SizedBox(height: 8),
            SizedBox(
              height: 170,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) =>
                    CustomPaint(painter: _PintorPeso(m, t), size: Size.infinite),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PintorPeso extends CustomPainter {
  _PintorPeso(this.m, this.progreso);

  final List<Medicion> m;
  final double progreso;

  @override
  void paint(Canvas canvas, Size size) {
    if (m.isEmpty) return;
    const c = Carpeta.evolucion;
    final pesos = [for (final x in m) x.pesoKg];
    var lo = pesos.reduce(math.min), hi = pesos.reduce(math.max);
    if (hi - lo < 2) {
      lo -= 1;
      hi += 1;
    }
    const izq = 38.0, abajo = 18.0;
    final ancho = size.width - izq - 6, alto = size.height - abajo - 6;
    final t0 = m.first.fecha, dt = m.last.fecha.difference(t0).inMinutes.toDouble();
    Offset punto(Medicion x) => Offset(
        izq + (dt == 0 ? ancho / 2 : x.fecha.difference(t0).inMinutes / dt * ancho),
        6 + (1 - (x.pesoKg - lo) / (hi - lo)) * alto);
    final texto = TextPainter(textDirection: TextDirection.ltr);
    final rejilla = Paint()..color = const Color(0x14000000)..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = 6 + alto * i / 3;
      canvas.drawLine(Offset(izq, y), Offset(size.width, y), rejilla);
      texto
        ..text = TextSpan(
            text: _n(hi - (hi - lo) * i / 3),
            style: const TextStyle(fontSize: 10, color: ColoresApp.textoSecundario))
        ..layout();
      texto.paint(canvas, Offset(0, y - 7));
    }
    final pts = [for (final x in m) punto(x)];
    final base = 6 + alto;
    final camino = Path()..moveTo(pts.first.dx, base + (pts.first.dy - base) * progreso);
    for (final p in pts.skip(1)) {
      camino.lineTo(p.dx, base + (p.dy - base) * progreso);
    }
    final relleno = Path.from(camino)
      ..lineTo(pts.last.dx, base)
      ..lineTo(pts.first.dx, base)
      ..close();
    canvas.drawPath(
        relleno,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.colorClaro.withValues(alpha: 0.45), c.colorClaro.withValues(alpha: 0.0)],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)));
    canvas.drawPath(
        camino,
        Paint()
          ..color = c.colorOscuro
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    for (final p in pts) {
      final q = Offset(p.dx, base + (p.dy - base) * progreso);
      canvas.drawCircle(q, 5, Paint()..color = Colors.white);
      canvas.drawCircle(q, 3.5, Paint()..color = c.colorOscuro);
    }
    texto
      ..text = TextSpan(
          text: '${_f(m.first.fecha)}  –  ${_f(m.last.fecha)}',
          style: const TextStyle(fontSize: 10, color: ColoresApp.textoSecundario))
      ..layout();
    texto.paint(canvas, Offset(izq, size.height - 14));
  }

  @override
  bool shouldRepaint(covariant _PintorPeso old) =>
      old.progreso != progreso || old.m != m;
}

class _HojaMedicion extends StatefulWidget {
  const _HojaMedicion({required this.servicio, required this.fecha});

  final ServicioEvolucion servicio;
  final DateTime fecha;

  @override
  State<_HojaMedicion> createState() => _HojaMedicionState();
}

class _HojaMedicionState extends State<_HojaMedicion> {
  final _peso = TextEditingController();
  final _cintura = TextEditingController();
  final _cadera = TextEditingController();
  final _grasa = TextEditingController();
  bool _perfil = true;
  List<String> _errores = const [];

  @override
  void dispose() {
    for (final c in [_peso, _cintura, _cadera, _grasa]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(TextEditingController c) =>
      c.text.trim().isEmpty ? null : double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _guardar() async {
    final peso = _v(_peso);
    final e = Medicion.validar(
        peso: peso, cintura: _v(_cintura), cadera: _v(_cadera), grasa: _v(_grasa));
    if (e.isNotEmpty) {
      setState(() => _errores = e);
      return;
    }
    await widget.servicio.anadir(
      Medicion(
          fecha: widget.fecha,
          pesoKg: peso!,
          cinturaCm: _v(_cintura),
          caderaCm: _v(_cadera),
          grasaPct: _v(_grasa)),
      actualizarPerfil: _perfil,
    );
    if (mounted) Navigator.pop(context, true);
  }

  Widget _campo(TextEditingController c, String k, String et, String suf) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          key: Key(k),
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: et, suffixText: suf),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Nueva medición · ${_f(widget.fecha)}',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(height: 12),
            _campo(_peso, 'campo_peso_medicion', 'Peso *', 'kg'),
            _campo(_cintura, 'campo_cintura', 'Cintura (opcional)', 'cm'),
            _campo(_cadera, 'campo_cadera', 'Cadera (opcional)', 'cm'),
            _campo(_grasa, 'campo_grasa', 'Grasa corporal (opcional, báscula)', '%'),
            SwitchListTile(
              key: const Key('actualizar_perfil'),
              contentPadding: EdgeInsets.zero,
              value: _perfil,
              onChanged: (v) => setState(() => _perfil = v),
              title: const Text('Actualizar el peso del perfil'),
              subtitle: const Text('Se usará en los cálculos y en la próxima dieta.'),
            ),
            for (var i = 0; i < _errores.length; i++)
              Text(_errores[i],
                  key: Key('error_medicion_$i'),
                  style: const TextStyle(color: Color(0xFFC62828))),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('guardar_medicion'),
              onPressed: _guardar,
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Carpeta.evolucion.colorOscuro),
              child: const Text('GUARDAR MEDICIÓN'),
            ),
          ],
        ),
      ),
    );
  }
}

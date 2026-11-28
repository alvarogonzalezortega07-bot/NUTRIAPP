import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/evolucion/servicio_evolucion.dart';
import '../../application/evolucion/mediciones_de_informes.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/modelos.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/superficies.dart';

String _n(double v, [int d = 1]) => v.toStringAsFixed(d).replaceAll('.', ',');
String _f(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Carpeta EVOLUCIÓN Y PROGRESO (módulo 13, seguimiento básico).
class PantallaEvolucion extends StatefulWidget {
  const PantallaEvolucion(
      {super.key,
      required this.servicio,
      required this.reloj,
      this.clinico,
      this.abrirInformes});

  final ServicioEvolucion servicio;
  final DateTime Function() reloj;
  final ServicioClinico? clinico;
  final VoidCallback? abrirInformes;

  @override
  State<PantallaEvolucion> createState() => _PantallaEvolucionState();
}

class _PantallaEvolucionState extends State<PantallaEvolucion> {
  List<Medicion>? _m;
  ResumenEvolucion? _r;
  Sexo? _sexo;
  bool _importando = false;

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
      builder: (ctx) =>
          _HojaMedicion(servicio: widget.servicio, fecha: widget.reloj()),
    );
    if (guardado == true) await _cargar();
  }

  Future<void> _importar({bool informes = false}) async {
    setState(() => _importando = true);
    try {
      final importables = informes
          ? medicionesDeInformes(await widget.clinico!.documentos())
          : await widget.servicio.buscarImportables(widget.reloj());
      if (!mounted) return;
      if (importables.isEmpty) {
        _avisar(informes
            ? 'No hay informes de composición analizados con un pesaje y fecha reconocibles.'
            : 'No hay mediciones nuevas de peso de los últimos 30 días.');
        return;
      }
      final seleccionadas = await showModalBottomSheet<List<Medicion>>(
        context: context,
        showDragHandle: true,
        builder: (_) =>
            _SeleccionImportacion(mediciones: importables, deInforme: informes),
      );
      if (seleccionadas == null || !mounted) return;
      final cantidad = await widget.servicio.importar(seleccionadas);
      if (!mounted) return;
      await _cargar();
      if (mounted) _avisar('Mediciones importadas: $cantidad');
    } on AccesoMediciones catch (error) {
      if (mounted) _avisar(error.mensaje);
    } catch (_) {
      if (mounted) _avisar('No se pudieron importar las mediciones.');
    } finally {
      if (mounted) setState(() => _importando = false);
    }
  }

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _borrar(Medicion m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar esta medición?'),
        content: Text('${_f(m.fecha)} · ${_n(m.pesoKg)} kg'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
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
        if (r != null)
          Aparicion(orden: 0, child: _Cifras(r: r))
        else
          const SizedBox.shrink(),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('boton_anadir_medicion'),
          onPressed: _anadir,
          icon: const Icon(Icons.add_rounded, size: 24),
          label: const Text('AÑADIR MEDICIÓN',
              style:
                  TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.8)),
          style: FilledButton.styleFrom(
              backgroundColor: c.colorOscuro,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
        ),
        if (widget.servicio.fuente != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _importando ? null : _importar,
            icon: const Icon(Icons.monitor_weight_outlined),
            label: Text(_importando
                ? 'Consultando Health Connect…'
                : 'IMPORTAR PESO DE HEALTH CONNECT'),
          ),
        ],
        if (widget.clinico != null) ...[
          const SizedBox(height: 8),
          PanelClaro(
            titulo: 'INFORMES DE COMPOSICIÓN',
            icono: Icons.picture_as_pdf_outlined,
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                if (widget.abrirInformes != null)
                  OutlinedButton.icon(
                    onPressed: widget.abrirInformes,
                    icon: const Icon(Icons.file_upload_outlined),
                    label: const Text('Adjuntar PDF o imagen'),
                  ),
                OutlinedButton.icon(
                  onPressed:
                      _importando ? null : () => _importar(informes: true),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Revisar mediciones propuestas'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (m.isEmpty)
          const Aparicion(
            orden: 1,
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(children: [
                Icon(Icons.show_chart_rounded,
                    color: Color(0xFF4146A0), size: 52),
                SizedBox(height: 8),
                Text(
                  'Añade tu primera medición para ver tu progreso.',
                  key: Key('evolucion_vacia'),
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
          )
        else ...[
          RejillaAdaptable(
            children: [
              Aparicion(orden: 1, child: GraficaPeso(mediciones: m)),
              if (r != null)
                Aparicion(orden: 2, child: _Indicadores(r: r, sexo: _sexo)),
            ],
          ),
          if (r != null)
            Builder(builder: (context) {
              final (clave, instruccion) = comentarioEvolucion(r);
              return ComentarioIa(clave: clave, instruccion: instruccion);
            }),
          const SizedBox(height: 12),
          Aparicion(
            orden: 3,
            child: _LineaTiempo(
              mediciones: m,
              alBorrar: _borrar,
              color: c.colorOscuro,
            ),
          ),
        ],
      ],
    );
  }
}

/// Tres cifras grandes con flechas de tendencia.
class _Cifras extends StatelessWidget {
  const _Cifras({required this.r});
  final ResumenEvolucion r;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.evolucion;
    final baja = r.cambioKg <= 0;
    Widget tarjeta(
            String titulo, String valor, String? flecha, Color color, Key? k) =>
        Expanded(
          child: Container(
            key: k,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                    color: color.withValues(alpha: 0.18),
                    blurRadius: 12,
                    offset: const Offset(0, 5))
              ],
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Column(children: [
              Text(titulo,
                  style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: ColoresApp.textoSecundario)),
              const SizedBox(height: 4),
              FittedBox(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (flecha != null)
                    Text(flecha,
                        style: TextStyle(
                            fontSize: 18,
                            color: color,
                            fontWeight: FontWeight.w900)),
                  Text(valor,
                      style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: color)),
                ]),
              ),
            ]),
          ),
        );
    return Row(children: [
      tarjeta('PESO ACTUAL', '${_n(r.actual.pesoKg)} kg', null, c.colorOscuro,
          const Key('cifra_peso')),
      const SizedBox(width: 8),
      tarjeta(
          'DESDE EL INICIO',
          '${r.cambioKg > 0 ? '+' : ''}${_n(r.cambioKg)} kg',
          baja ? '▼' : '▲',
          baja ? const Color(0xFF14A05A) : const Color(0xFFF08C00),
          const Key('cifra_cambio')),
      const SizedBox(width: 8),
      tarjeta(
          'RITMO / SEMANA',
          r.ritmoKgSemana == null
              ? '—'
              : '${r.ritmoKgSemana! > 0 ? '+' : ''}${_n(r.ritmoKgSemana!, 2)}',
          r.ritmoKgSemana == null ? null : (r.ritmoKgSemana! <= 0 ? '↘' : '↗'),
          const Color(0xFF2F46D6),
          const Key('cifra_ritmo')),
    ]);
  }
}

/// Medidores de colores por zonas (con la posición del valor marcada).
class _Indicadores extends StatelessWidget {
  const _Indicadores({required this.r, required this.sexo});

  final ResumenEvolucion r;
  final Sexo? sexo;

  static const _verde = Color(0xFF14A05A);
  static const _ambar = Color(0xFFF0A000);
  static const _rojo = Color(0xFFE5384F);
  static const _azul = Color(0xFF4FA3FF);

  @override
  Widget build(BuildContext context) {
    final ica = r.cinturaAltura;
    final icc = r.cinturaCadera;
    final s = sexo;
    final imc = r.imc;
    return Container(
      key: const Key('indicadores_evolucion'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (imc != null)
            _Medidor(
              titulo: 'IMC',
              etiqueta: _n(imc) +
                  (imc < 18.5
                      ? ' · Bajo peso'
                      : imc < 25
                          ? ' · Normal'
                          : imc < 30
                              ? ' · Sobrepeso'
                              : ' · Obesidad'),
              valor: imc,
              min: 15,
              max: 40,
              zonas: const [
                (18.5, _azul),
                (25, _verde),
                (30, _ambar),
                (40, _rojo)
              ],
            ),
          if (ica != null)
            _Medidor(
              titulo: 'Cintura / altura',
              etiqueta: '${_n(ica, 2)} · ${riesgoCinturaAltura(ica).etiqueta}',
              valor: ica,
              min: 0.35,
              max: 0.75,
              zonas: const [(0.5, _verde), (0.6, _ambar), (0.75, _rojo)],
            ),
          if (icc != null && s != null)
            _Medidor(
              titulo: 'Cintura / cadera',
              etiqueta:
                  '${_n(icc, 2)} · ${riesgoCinturaCadera(icc, s).etiqueta}',
              valor: icc,
              min: 0.65,
              max: 1.15,
              zonas: [(s == Sexo.mujer ? 0.85 : 0.90, _verde), (1.15, _rojo)],
            ),
          for (final a in r.avisos)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(14)),
              child: Text('⚠️ $a',
                  style: const TextStyle(
                      color: Color(0xFFB45F00), fontSize: 12.5)),
            ),
          const SizedBox(height: 6),
          const Text(
            'IMC: OMS (< 18,5 · 18,5–24,9 · 25–29,9 · ≥ 30). Cintura/altura: NICE '
            '(0,40–0,49 · 0,50–0,59 · ≥ 0,60). Cintura/cadera: OMS (≥ 0,90 hombres, '
            '≥ 0,85 mujeres). Orientativo.',
            style: TextStyle(fontSize: 10, color: ColoresApp.textoSecundario),
          ),
        ],
      ),
    );
  }
}

class _Medidor extends StatelessWidget {
  const _Medidor({
    required this.titulo,
    required this.etiqueta,
    required this.valor,
    required this.min,
    required this.max,
    required this.zonas,
  });

  final String titulo;
  final String etiqueta;
  final double valor;
  final double min;
  final double max;

  /// (límite superior, color) de cada zona, en orden.
  final List<(double, Color)> zonas;

  @override
  Widget build(BuildContext context) {
    final pos = ((valor - min) / (max - min)).clamp(0.0, 1.0);
    var colorValor = zonas.last.$2;
    for (final z in zonas) {
      if (valor < z.$1) {
        colorValor = z.$2;
        break;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
          const Spacer(),
          Flexible(
            child: Text(etiqueta,
                textAlign: TextAlign.end,
                style:
                    TextStyle(fontWeight: FontWeight.w900, color: colorValor)),
          ),
        ]),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          var desde = min;
          return SizedBox(
            height: 24,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                right: 0,
                top: 8,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Row(children: [
                    for (final z in zonas)
                      () {
                        final ancho =
                            ((z.$1.clamp(min, max) - desde) / (max - min))
                                .clamp(0.0, 1.0);
                        desde = z.$1.clamp(min, max);
                        return Expanded(
                          flex: math.max(1, (ancho * 1000).round()),
                          child: Container(
                              height: 8, color: z.$2.withValues(alpha: 0.85)),
                        );
                      }(),
                  ]),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pos),
                duration: duracionVisual(context, 900),
                curve: Curves.easeOutBack,
                builder: (context, v, _) => Positioned(
                  left: (w - 20) * v.clamp(0.0, 1.0),
                  top: 0,
                  child: Container(
                    width: 20,
                    height: 24,
                    alignment: Alignment.topCenter,
                    child: Icon(Icons.arrow_drop_down_rounded,
                        color: colorValor, size: 26),
                  ),
                ),
              ),
            ]),
          );
        }),
      ]),
    );
  }
}

/// Línea de tiempo de mediciones con la diferencia respecto a la anterior.
class _LineaTiempo extends StatelessWidget {
  const _LineaTiempo(
      {required this.mediciones, required this.alBorrar, required this.color});

  final List<Medicion> mediciones;
  final Future<void> Function(Medicion) alBorrar;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final orden = [...mediciones]..sort((a, b) => b.fecha.compareTo(a.fecha));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 6),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('🗓️ HISTORIAL',
              style: TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800)),
        ),
        for (var i = 0; i < orden.length; i++)
          () {
            final x = orden[i];
            final previa = i + 1 < orden.length ? orden[i + 1] : null;
            final d = previa == null ? null : x.pesoKg - previa.pesoKg;
            final cd = d == null
                ? ColoresApp.textoSecundario
                : (d <= 0 ? const Color(0xFF14A05A) : const Color(0xFFF08C00));
            return Row(key: Key('medicion_${x.id}'), children: [
              Column(children: [
                Container(
                    width: 12,
                    height: 12,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle)),
                if (i + 1 < orden.length)
                  Container(
                      width: 2,
                      height: 34,
                      color: color.withValues(alpha: 0.3)),
              ]),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${_n(x.pesoKg)} kg',
                          style: const TextStyle(fontWeight: FontWeight.w900)),
                      Text(
                          [
                            _f(x.fecha),
                            if (x.cinturaCm != null)
                              'cintura ${_n(x.cinturaCm!)}',
                            if (x.grasaPct != null)
                              'grasa ${_n(x.grasaPct!)} %',
                          ].join(' · '),
                          style: const TextStyle(
                              fontSize: 11, color: ColoresApp.textoSecundario)),
                    ]),
              ),
              if (d != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: cd.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text('${d <= 0 ? '▼' : '▲'} ${_n(d.abs())}',
                      style: TextStyle(
                          color: cd,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ),
              IconButton(
                tooltip: 'Eliminar',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed: () => alBorrar(x),
              ),
            ]);
          }(),
      ]),
    );
  }
}

class GraficaPeso extends StatelessWidget {
  const GraficaPeso({super.key, required this.mediciones});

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
                duration: duracionVisual(context, 700),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) => CustomPaint(
                    painter: _PintorPeso(m, t), size: Size.infinite),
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
    final t0 = m.first.fecha,
        dt = m.last.fecha.difference(t0).inMinutes.toDouble();
    Offset punto(Medicion x) => Offset(
        izq +
            (dt == 0
                ? ancho / 2
                : x.fecha.difference(t0).inMinutes / dt * ancho),
        6 + (1 - (x.pesoKg - lo) / (hi - lo)) * alto);
    final texto = TextPainter(textDirection: TextDirection.ltr);
    final rejilla = Paint()
      ..color = const Color(0x14000000)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = 6 + alto * i / 3;
      canvas.drawLine(Offset(izq, y), Offset(size.width, y), rejilla);
      texto
        ..text = TextSpan(
            text: _n(hi - (hi - lo) * i / 3),
            style: const TextStyle(
                fontSize: 10, color: ColoresApp.textoSecundario))
        ..layout();
      texto.paint(canvas, Offset(0, y - 7));
    }
    final pts = [for (final x in m) punto(x)];
    final base = 6 + alto;
    final camino = Path()
      ..moveTo(pts.first.dx, base + (pts.first.dy - base) * progreso);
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
            colors: [
              c.colorClaro.withValues(alpha: 0.45),
              c.colorClaro.withValues(alpha: 0.0)
            ],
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
          style:
              const TextStyle(fontSize: 10, color: ColoresApp.textoSecundario))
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
  final _muscular = TextEditingController();
  final _esqueletico = TextEditingController();
  final _visceral = TextEditingController();
  bool _perfil = true;
  List<String> _errores = const [];

  @override
  void dispose() {
    for (final c in [
      _peso,
      _cintura,
      _cadera,
      _grasa,
      _muscular,
      _esqueletico,
      _visceral
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(TextEditingController c) => c.text.trim().isEmpty
      ? null
      : double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _guardar() async {
    final peso = _v(_peso);
    final e = Medicion.validar(
      peso: peso,
      cintura: _v(_cintura),
      cadera: _v(_cadera),
      grasa: _v(_grasa),
      masaMuscular: _v(_muscular),
      musculoEsqueletico: _v(_esqueletico),
      indiceGrasaVisceral: _v(_visceral),
    );
    if ([_cintura, _cadera, _grasa, _muscular, _esqueletico, _visceral]
        .any((c) => c.text.trim().isNotEmpty && _v(c) == null)) {
      e.add('Comprueba los valores numéricos introducidos.');
    }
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
          grasaPct: _v(_grasa),
          masaMuscularKg: _v(_muscular),
          musculoEsqueleticoKg: _v(_esqueletico),
          indiceGrasaVisceral: _v(_visceral)),
      actualizarPerfil: _perfil,
    );
    if (mounted) Navigator.pop(context, true);
  }

  Widget _campo(TextEditingController c, String k, String et, String suf) =>
      Padding(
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
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(height: 12),
            _campo(_peso, 'campo_peso_medicion', 'Peso *', 'kg'),
            _campo(_cintura, 'campo_cintura', 'Cintura (opcional)', 'cm'),
            _campo(_cadera, 'campo_cadera', 'Cadera (opcional)', 'cm'),
            _campo(_grasa, 'campo_grasa', 'Grasa corporal (opcional, báscula)',
                '%'),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Más datos de composición corporal'),
              children: [
                _campo(_muscular, 'campo_masa_muscular', 'Masa muscular', 'kg'),
                _campo(_esqueletico, 'campo_musculo_esqueletico',
                    'Músculo esquelético', 'kg'),
                _campo(_visceral, 'campo_grasa_visceral',
                    'Grasa visceral (índice de la báscula)', ''),
              ],
            ),
            SwitchListTile(
              key: const Key('actualizar_perfil'),
              contentPadding: EdgeInsets.zero,
              value: _perfil,
              onChanged: (v) => setState(() => _perfil = v),
              title: const Text('Actualizar el peso del perfil'),
              subtitle:
                  const Text('Se usará en los cálculos y en la próxima dieta.'),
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

class _SeleccionImportacion extends StatefulWidget {
  const _SeleccionImportacion(
      {required this.mediciones, required this.deInforme});
  final List<Medicion> mediciones;
  final bool deInforme;

  @override
  State<_SeleccionImportacion> createState() => _SeleccionImportacionState();
}

class _SeleccionImportacionState extends State<_SeleccionImportacion> {
  final _seleccionadas = <Medicion>{};

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Selecciona las mediciones que quieras guardar',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.mediciones.length,
                  itemBuilder: (context, i) {
                    final m = widget.mediciones[i];
                    return CheckboxListTile(
                      title: Text('${_n(m.pesoKg)} kg · ${_f(m.fecha)}'),
                      subtitle: Text([
                        m.origen,
                        if (m.grasaPct case final valor?)
                          'Grasa corporal: ${_n(valor)} %',
                        if (m.masaMuscularKg case final valor?)
                          'Masa muscular: ${_n(valor)} kg',
                        if (m.musculoEsqueleticoKg case final valor?)
                          'Músculo esquelético: ${_n(valor)} kg',
                        if (m.indiceGrasaVisceral case final valor?)
                          'Grasa visceral: índice ${_n(valor)}',
                      ].join(' · ')),
                      value: _seleccionadas.contains(m),
                      onChanged: (activar) => setState(() {
                        if (activar == true) {
                          _seleccionadas.add(m);
                        } else {
                          _seleccionadas.remove(m);
                        }
                      }),
                    );
                  },
                ),
              ),
              FilledButton(
                onPressed: _seleccionadas.isEmpty
                    ? null
                    : () => Navigator.pop(context, _seleccionadas.toList()),
                child: const Text('Guardar mediciones seleccionadas'),
              ),
            ],
          ),
        ),
      );
}

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/evolucion/servicio_evolucion.dart';
import '../../domain/evolucion/cambios_ia.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/modelos.dart';
import '../../domain/motor/imc.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/estado_async.dart';
import '../widgets/cabecera_carpeta.dart';
import '../../domain/perfil/perfil.dart' show Objetivo;
import '../tema/tokens.dart';
import '../widgets/estilo.dart';

String _n(double v, [int d = 1]) => formatoDecimalEs(v, d); // UX-17
String _f(DateTime f) => formatoFechaEs(f); // UX-17

/// Carpeta EVOLUCIÓN Y PROGRESO (módulo 13, seguimiento básico).
class PantallaEvolucion extends StatefulWidget {
  const PantallaEvolucion({
    super.key,
    required this.servicio,
    required this.reloj,
    this.visible = true,
  });

  final ServicioEvolucion servicio;
  final DateTime Function() reloj;

  /// ARQ-35: con estado conservado, al volver a verse recarga datos.
  final bool visible;

  @override
  State<PantallaEvolucion> createState() => _PantallaEvolucionState();
}

class _PantallaEvolucionState extends State<PantallaEvolucion> {
  List<Medicion>? _m;
  ResumenEvolucion? _r;
  Sexo? _sexo;
  Objetivo? _objetivo;
  Object? _errorCarga;

  @override
  void didUpdateWidget(PantallaEvolucion old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) unawaited(_cargar());
  }

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    try {
      final m = await widget.servicio.listar();
      final (r, sexo) = await widget.servicio.resumen();
      final objetivo = await widget.servicio.objetivo();
      if (mounted) {
        setState(() {
          _m = m;
          _r = r;
          _sexo = sexo;
          _objetivo = objetivo;
          _errorCarga = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _errorCarga = e);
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

  Future<void> _editar(Medicion m) async {
    final guardado = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _HojaMedicion(
        servicio: widget.servicio,
        fecha: m.fecha,
        existente: m,
      ),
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_borrar_medicion'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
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
    if (_errorCarga != null && m == null) {
      return EstadoError(
        accion: 'No se pudo cargar tu evolución',
        error: _errorCarga,
        alReintentar: _cargar,
      );
    }
    if (m == null) {
      return const EstadoCarga(mensaje: 'Cargando tu evolución…');
    }
    final r = _r;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (r != null)
          Aparicion(orden: 0, child: _Cifras(r: r, objetivo: _objetivo))
        else
          const SizedBox.shrink(),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('boton_anadir_medicion'),
          onPressed: _anadir,
          icon: const Icon(Icons.add_rounded, size: 24),
          label: const Text(
            'AÑADIR MEDICIÓN',
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.8),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: c.colorOscuro,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (m.isEmpty)
          const Aparicion(
            orden: 1,
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Text('📈', style: TextStyle(fontSize: 52)),
                  SizedBox(height: 8),
                  Text(
                    'Añade tu primera medición para ver tu progreso.',
                    key: Key('evolucion_vacia'),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else ...[
          Aparicion(orden: 1, child: _Grafica(mediciones: m)),
          const SizedBox(height: 12),
          if (r != null)
            Aparicion(
              orden: 2,
              child: _Indicadores(r: r, sexo: _sexo),
            ),
          if (r != null)
            Builder(
              builder: (context) {
                final (clave, instruccion) = comentarioEvolucion(r);
                return ComentarioIa(clave: clave, instruccion: instruccion);
              },
            ),
          const SizedBox(height: 12),
          Aparicion(
            orden: 3,
            child: _LineaTiempo(
              mediciones: m,
              alBorrar: _borrar,
              alEditar: _editar,
              objetivo: _objetivo,
              color: c.colorOscuro,
            ),
          ),
        ],
      ],
    );
  }
}

/// UX-13: color de una variación de peso según el objetivo: bajar es
/// favorable solo si se busca bajar; subir, si se busca subir/ganar.
/// Sin objetivo o mantenimiento: neutro (no se juzga).
Color colorVariacionPeso(double cambio, Objetivo? objetivo) {
  if (cambio == 0) return colorTextoPanelSecundario;
  final favorable = switch (objetivo) {
    Objetivo.bajarPeso => cambio < 0,
    Objetivo.subirPeso || Objetivo.ganarMusculo => cambio > 0,
    _ => null,
  };
  if (favorable == null) return const Color(0xFF2F46D6);
  return favorable ? Tokens.colorOk : Tokens.colorAviso;
}

/// Tres cifras grandes con flechas de tendencia.
class _Cifras extends StatelessWidget {
  const _Cifras({required this.r, this.objetivo});
  final ResumenEvolucion r;
  final Objetivo? objetivo;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.evolucion;
    final baja = r.cambioKg <= 0;
    Widget tarjeta(
      String titulo,
      String valor,
      String? flecha,
      Color color,
      Key? k,
    ) =>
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
                  offset: const Offset(0, 5),
                ),
              ],
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colorTextoPanelSecundario,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (flecha != null)
                      Text(
                        flecha,
                        style: TextStyle(
                          fontSize: 18,
                          color: color,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    Flexible(
                      child: Text(
                        valor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        tarjeta(
          'PESO ACTUAL',
          '${_n(r.actual.pesoKg)} kg',
          null,
          c.colorOscuro,
          const Key('cifra_peso'),
        ),
        const SizedBox(width: 8),
        tarjeta(
          'DESDE EL INICIO',
          '${r.cambioKg > 0 ? '+' : ''}${_n(r.cambioKg)} kg',
          baja ? '▼' : '▲',
          colorVariacionPeso(r.cambioKg, objetivo),
          const Key('cifra_cambio'),
        ),
        const SizedBox(width: 8),
        tarjeta(
          'RITMO / SEMANA',
          r.ritmoKgSemana == null
              ? '—'
              : '${r.ritmoKgSemana! > 0 ? '+' : ''}${_n(r.ritmoKgSemana!, 2)}',
          r.ritmoKgSemana == null ? null : (r.ritmoKgSemana! <= 0 ? '↘' : '↗'),
          const Color(0xFF2F46D6),
          const Key('cifra_ritmo'),
        ),
      ],
    );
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
        color: colorSuperficieFicha,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (imc != null)
            _Medidor(
              titulo: 'IMC',
              etiqueta: '${_n(imc)} · ${categoriaImcOms(imc).etiqueta}',
              valor: imc,
              min: 15,
              max: 40,
              zonas: const [
                (18.5, _azul),
                (25, _verde),
                (30, _ambar),
                (40, _rojo),
              ],
            ),
          if (r.historialImc.length >= 2) _SerieImc(r.historialImc),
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
                color: fondoSuave(const Color(0xFFFFF3E0)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Aviso: $a',
                style: const TextStyle(
                  color: Color(0xFFB45F00),
                  fontSize: 12.5,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            'IMC: OMS (< 18,5 · 18,5–24,9 · 25–29,9 · ≥ 30). Cintura/altura: NICE '
            '(0,40–0,49 · 0,50–0,59 · ≥ 0,60). Cintura/cadera: OMS (≥ 0,90 hombres, '
            '≥ 0,85 mujeres). Orientativo.',
            style: TextStyle(fontSize: 11.5, color: colorTextoPanelSecundario),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              Flexible(
                child: Text(
                  etiqueta,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: colorValor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              var desde = min;
              return SizedBox(
                height: 24,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 8,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          children: [
                            for (final z in zonas)
                              () {
                                final ancho = ((z.$1.clamp(min, max) - desde) /
                                        (max - min))
                                    .clamp(0.0, 1.0);
                                desde = z.$1.clamp(min, max);
                                return Expanded(
                                  flex: math.max(1, (ancho * 1000).round()),
                                  child: Container(
                                    height: 8,
                                    color: z.$2.withValues(alpha: 0.85),
                                  ),
                                );
                              }(),
                          ],
                        ),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: pos),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutBack,
                      builder: (context, v, _) => Positioned(
                        left: (w - 20) * v.clamp(0.0, 1.0),
                        top: 0,
                        child: Container(
                          width: 20,
                          height: 24,
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.arrow_drop_down_rounded,
                            color: colorValor,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Línea de tiempo de mediciones con la diferencia respecto a la anterior.
/// PERF2-07: se construyen las 100 más recientes; el historial completo
/// se despliega bajo demanda (antes, años de mediciones se construían
/// enteros en cada reconstrucción de la pantalla).
class _LineaTiempo extends StatefulWidget {
  const _LineaTiempo({
    required this.mediciones,
    required this.alBorrar,
    required this.alEditar,
    required this.color,
    this.objetivo,
  });

  final List<Medicion> mediciones;
  final Future<void> Function(Medicion) alBorrar;
  final Future<void> Function(Medicion) alEditar;
  final Color color;
  final Objetivo? objetivo;

  @override
  State<_LineaTiempo> createState() => _LineaTiempoState();
}

class _LineaTiempoState extends State<_LineaTiempo> {
  // RA3-UX-11: historial por tandas (antes 100 filas de golpe).
  static const _iniciales = 20;
  int _visibles = _iniciales;

  List<Medicion> get mediciones => widget.mediciones;
  Future<void> Function(Medicion) get alBorrar => widget.alBorrar;
  Future<void> Function(Medicion) get alEditar => widget.alEditar;
  Color get color => widget.color;
  Objetivo? get objetivo => widget.objetivo;

  @override
  Widget build(BuildContext context) {
    final ordenCompleto = [...mediciones]
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    final orden = ordenCompleto.take(_visibles).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 6),
      decoration: BoxDecoration(
        color: colorSuperficieFicha,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              'HISTORIAL',
              style: TextStyle(
                fontSize: 11.5,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (var i = 0; i < orden.length; i++)
            () {
              final x = orden[i];
              final previa =
                  i + 1 < ordenCompleto.length ? ordenCompleto[i + 1] : null;
              final d = previa == null ? null : x.pesoKg - previa.pesoKg;
              final cd = d == null
                  ? colorTextoPanelSecundario
                  : colorVariacionPeso(d, objetivo);
              return Row(
                key: Key('medicion_${x.id}'),
                children: [
                  Column(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (i + 1 < orden.length)
                        Container(
                          width: 2,
                          height: 34,
                          color: color.withValues(alpha: 0.3),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_n(x.pesoKg)} kg',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          [
                            _f(x.fecha),
                            if (x.cinturaCm != null)
                              'cintura ${_n(x.cinturaCm!)}',
                            if (x.grasaPct != null)
                              'grasa ${_n(x.grasaPct!)} %',
                          ].join(' · '),
                          style: TextStyle(
                            fontSize: 11,
                            color: colorTextoPanelSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (d != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: cd.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${d <= 0 ? '▼' : '▲'} ${_n(d.abs())}',
                        style: TextStyle(
                          color: cd,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  IconButton(
                    key: Key('editar_medicion_${x.id}'),
                    tooltip: 'Editar medición del ${_f(x.fecha)}',
                    icon: const Icon(Icons.edit_rounded, size: 20),
                    onPressed: () => alEditar(x),
                  ),
                  IconButton(
                    tooltip: 'Eliminar',
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    onPressed: () => alBorrar(x),
                  ),
                ],
              );
            }(),
          if (ordenCompleto.length > _visibles)
            TextButton(
              key: const Key('mostrar_todas_mediciones'),
              onPressed: () => setState(() => _visibles += 50),
              child: Text(
                'Mostrar más mediciones (${ordenCompleto.length - _visibles} restantes)',
              ),
            ),
        ],
      ),
    );
  }
}

class _Grafica extends StatefulWidget {
  const _Grafica({required this.mediciones});

  final List<Medicion> mediciones;

  @override
  State<_Grafica> createState() => _GraficaState();
}

class _GraficaState extends State<_Grafica> {
  Medicion? _tocada;

  @override
  Widget build(BuildContext context) {
    final serie = seriePeso(widget.mediciones);
    final porFecha = {for (final x in widget.mediciones) x.fecha: x};
    final m = [for (final p in serie.puntos) porFecha[p.$1]!];
    final pesos = [for (final x in m) x.pesoKg];
    final resumen = m.isEmpty
        ? 'Gráfica de peso sin mediciones'
        : 'Gráfica de peso: ${m.length} mediciones, de '
            '${_n(m.first.pesoKg)} kg el ${_f(m.first.fecha)} a '
            '${_n(m.last.pesoKg)} kg el ${_f(m.last.fecha)}. '
            'Mínimo ${_n(pesos.reduce(math.min))} kg, '
            'máximo ${_n(pesos.reduce(math.max))} kg.';
    return Card(
      key: const Key('grafica_peso'),
      color: colorSuperficieFicha,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'PESO (kg) · toca un punto para verlo',
              style: TextStyle(
                fontSize: 11.5,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w800,
                color: colorTextoPanelSecundario,
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: resumen,
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 170,
                  child: LayoutBuilder(
                    builder: (context, r) => GestureDetector(
                      key: const Key('grafica_peso_tactil'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) {
                        if (m.isEmpty) return;
                        // UX-13: punto más cercano al toque (eje X).
                        const izq = 38.0;
                        final ancho = r.maxWidth - izq - 6;
                        final t0 = m.first.fecha;
                        final dt =
                            m.last.fecha.difference(t0).inMinutes.toDouble();
                        var mejor = m.first;
                        var dist = double.infinity;
                        for (final x in m) {
                          final px = izq +
                              (dt == 0
                                  ? ancho / 2
                                  : x.fecha.difference(t0).inMinutes /
                                      dt *
                                      ancho);
                          final dd = (px - d.localPosition.dx).abs();
                          if (dd < dist) {
                            dist = dd;
                            mejor = x;
                          }
                        }
                        setState(() => _tocada = mejor);
                      },
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, _) => CustomPaint(
                          painter: _PintorPeso(m, t),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                _tocada == null
                    ? resumen
                    : '${_n(_tocada!.pesoKg)} kg · ${_f(_tocada!.fecha)}',
                key: const Key('grafica_peso_resumen'),
                style: TextStyle(
                  fontSize: 12,
                  color: colorTextoPanelSecundario,
                ),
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
          6 + (1 - (x.pesoKg - lo) / (hi - lo)) * alto,
        );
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
          style: TextStyle(
            fontSize: 11.5,
            color: colorTextoPanelSecundario,
          ),
        )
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
            c.colorClaro.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      camino,
      Paint()
        ..color = c.colorOscuro
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in pts) {
      final q = Offset(p.dx, base + (p.dy - base) * progreso);
      canvas.drawCircle(q, 5, Paint()..color = Colors.white);
      canvas.drawCircle(q, 3.5, Paint()..color = c.colorOscuro);
    }
    texto
      ..text = TextSpan(
        text: '${_f(m.first.fecha)}  –  ${_f(m.last.fecha)}',
        style: TextStyle(fontSize: 11.5, color: colorTextoPanelSecundario),
      )
      ..layout();
    texto.paint(canvas, Offset(izq, size.height - 14));
  }

  @override
  bool shouldRepaint(covariant _PintorPeso old) =>
      old.progreso != progreso || old.m != m;
}

class _HojaMedicion extends StatefulWidget {
  const _HojaMedicion({
    required this.servicio,
    required this.fecha,
    this.existente,
  });

  final ServicioEvolucion servicio;
  final DateTime fecha;

  /// UX-13: medición a editar (mismo id al guardar).
  final Medicion? existente;

  @override
  State<_HojaMedicion> createState() => _HojaMedicionState();
}

class _HojaMedicionState extends State<_HojaMedicion> {
  final _peso = TextEditingController();
  final _cintura = TextEditingController();
  final _cadera = TextEditingController();
  final _grasa = TextEditingController();
  final _musculo = TextEditingController();
  final _visceral = TextEditingController();
  bool _perfil = true;
  List<String> _errores = const [];
  late DateTime _fecha = widget.fecha;

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    if (e != null) {
      String v(double? x) => x == null ? '' : _n(x);
      _peso.text = _n(e.pesoKg);
      _cintura.text = v(e.cinturaCm);
      _cadera.text = v(e.caderaCm);
      _grasa.text = v(e.grasaPct);
      _musculo.text = v(e.masaMuscularKg);
      _visceral.text = e.grasaVisceral?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_peso, _cintura, _cadera, _grasa, _musculo, _visceral]) {
      c.dispose();
    }
    super.dispose();
  }

  /// UX-13: texto no numérico no se ignora en silencio: NaN hace que
  /// la validación lo señale como error visible.
  double? _v(TextEditingController c) => c.text.trim().isEmpty
      ? null
      : (double.tryParse(c.text.trim().replaceAll(',', '.')) ?? double.nan);

  Future<void> _guardar() async {
    final peso = _v(_peso);
    final e = Medicion.validar(
      peso: peso,
      cintura: _v(_cintura),
      cadera: _v(_cadera),
      grasa: _v(_grasa),
      musculo: _v(_musculo),
      visceral: _v(_visceral)?.round(),
    );
    if (e.isNotEmpty) {
      setState(() => _errores = e);
      return;
    }
    final nueva = Medicion(
      idPropio: widget.existente?.idPropio,
      fecha: _fecha,
      pesoKg: peso!,
      cinturaCm: _v(_cintura),
      caderaCm: _v(_cadera),
      grasaPct: _v(_grasa),
      masaMuscularKg: _v(_musculo),
      grasaVisceral: _v(_visceral)?.round(),
      origen: widget.existente?.origen ?? 'manual',
      alturaCm: widget.existente?.alturaCm,
    );
    if (widget.existente != null) {
      await widget.servicio.editar(nueva, actualizarPerfil: _perfil);
    } else {
      await widget.servicio.anadir(nueva, actualizarPerfil: _perfil);
    }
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
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existente == null ? 'Nueva medición' : 'Editar medición',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            const SizedBox(height: 8),
            // UX-13: fecha elegible (pasada o hoy, nunca futura).
            OutlinedButton.icon(
              key: const Key('fecha_medicion'),
              onPressed: () async {
                final hoy = DateTime.now();
                final elegida = await showDatePicker(
                  context: context,
                  initialDate: _fecha.isAfter(hoy) ? hoy : _fecha,
                  firstDate: DateTime(2015),
                  lastDate: hoy,
                  locale: const Locale('es', 'ES'),
                );
                if (elegida != null && mounted) {
                  setState(() => _fecha = DateTime(
                        elegida.year,
                        elegida.month,
                        elegida.day,
                        _fecha.hour,
                        _fecha.minute,
                      ));
                }
              },
              icon: const Icon(Icons.calendar_month_rounded),
              label: Text('Fecha: ${_f(_fecha)}'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                alignment: Alignment.centerLeft,
              ),
            ),
            const SizedBox(height: 12),
            _campo(_peso, 'campo_peso_medicion', 'Peso *', 'kg'),
            _campo(_cintura, 'campo_cintura', 'Cintura (opcional)', 'cm'),
            _campo(_cadera, 'campo_cadera', 'Cadera (opcional)', 'cm'),
            _campo(
              _grasa,
              'campo_grasa',
              'Grasa corporal (opcional, báscula)',
              '%',
            ),
            _campo(
              _musculo,
              'campo_musculo',
              'Masa muscular (opcional, báscula)',
              'kg',
            ),
            _campo(
              _visceral,
              'campo_visceral',
              'Grasa visceral (opcional, nivel 1–59)',
              '',
            ),
            SwitchListTile(
              key: const Key('actualizar_perfil'),
              contentPadding: EdgeInsets.zero,
              value: _perfil,
              onChanged: (v) => setState(() => _perfil = v),
              title: const Text('Actualizar el peso del perfil'),
              subtitle: const Text(
                'Se usará en los cálculos y en la próxima dieta.',
              ),
            ),
            for (var i = 0; i < _errores.length; i++)
              Text(
                _errores[i],
                key: Key('error_medicion_$i'),
                style: const TextStyle(color: Color(0xFFC62828)),
              ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('guardar_medicion'),
              onPressed: _guardar,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: Carpeta.evolucion.colorOscuro,
              ),
              child: const Text('GUARDAR MEDICIÓN'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Evolución del IMC: un punto por medición, cada uno con su peso y la
/// altura de entonces (misma fuente que PERFIL; nunca se reescriben).
class _SerieImc extends StatelessWidget {
  const _SerieImc(this.puntos);
  final List<(DateTime, double)> puntos;

  @override
  Widget build(BuildContext context) {
    final u = puntos.last.$2, p = puntos.first.$2;
    final d = u - p;
    return Padding(
      key: const Key('serie_imc'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Evolución del IMC (${puntos.length} mediciones): '
            '${_n(p)} → ${_n(u)} (${d >= 0 ? '+' : ''}${_n(d)})',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: colorTextoPanel,
            ),
          ),
          const SizedBox(height: 4),
          Semantics(
            label: 'Gráfica de evolución del IMC: de ${_n(p)} a ${_n(u)}',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 44,
                child: CustomPaint(painter: _PintorSerieImc(puntos)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PintorSerieImc extends CustomPainter {
  _PintorSerieImc(this.puntos);
  final List<(DateTime, double)> puntos;

  @override
  void paint(Canvas canvas, Size s) {
    final vs = [for (final x in puntos) x.$2];
    var lo = vs.reduce(math.min) - 0.5, hi = vs.reduce(math.max) + 0.5;
    if (hi - lo < 1) {
      lo -= 0.5;
      hi += 0.5;
    }
    final t0 = puntos.first.$1.millisecondsSinceEpoch.toDouble();
    final dt = math.max(1.0, puntos.last.$1.millisecondsSinceEpoch - t0);
    Offset pto((DateTime, double) x) => Offset(
          (x.$1.millisecondsSinceEpoch - t0) / dt * (s.width - 8) + 4,
          s.height - 4 - (x.$2 - lo) / (hi - lo) * (s.height - 8),
        );
    // Franja normopeso (18,5–24,9) como referencia.
    final yA = s.height - 4 - (25 - lo) / (hi - lo) * (s.height - 8);
    final yB = s.height - 4 - (18.5 - lo) / (hi - lo) * (s.height - 8);
    canvas.drawRect(
      Rect.fromLTRB(
        0,
        yA.clamp(0.0, s.height),
        s.width,
        yB.clamp(0.0, s.height),
      ),
      Paint()..color = const Color(0x2214A05A),
    );
    final camino = Path()..moveTo(pto(puntos.first).dx, pto(puntos.first).dy);
    for (final x in puntos.skip(1)) {
      camino.lineTo(pto(x).dx, pto(x).dy);
    }
    canvas.drawPath(
      camino,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF07867F),
    );
    for (final x in puntos) {
      canvas.drawCircle(pto(x), 3, Paint()..color = const Color(0xFF2EE6D0));
    }
  }

  @override
  bool shouldRepaint(covariant _PintorSerieImc o) => o.puntos != puntos;
}

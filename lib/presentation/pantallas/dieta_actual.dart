import 'dart:async';
import '../widgets/errores_usuario.dart';

import 'package:material_ui/material_ui.dart';

import '../../application/cache_futuro.dart';
import '../../application/dieta/servicio_dietas.dart';
import '../../application/hidratacion/servicio_hidratacion.dart';
import '../../application/informes/servicio_informes.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/micronutrientes/cobertura.dart';
import '../../domain/dieta/sustitucion.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/estado_async.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/panel_micronutrientes.dart';
import '../widgets/tarjeta_hidratacion.dart';
import '../widgets/vista_plan.dart';
import '../widgets/estilo.dart';

/// Carpeta central — DIETA ACTUAL: plan del mes local vigente. Al cambiar de
/// mes no muestra planes antiguos como vigentes y espera a GENERAR DIETA.
class PantallaDietaActual extends StatefulWidget {
  const PantallaDietaActual({
    super.key,
    required this.servicio,
    required this.informes,
    required this.reloj,
    this.hidratacion,
    this.precargarIa,
    this.visible = true,
  });

  /// Registro diario de líquidos (módulo 18), dentro de la dieta del día.
  final ServicioHidratacion? hidratacion;
  final ServicioDietas servicio;
  final ServicioInformes informes;
  final DateTime Function() reloj;

  /// Precarga Gemma al entrar a preparar la dieta, sin inferir.
  final Future<void> Function()? precargarIa;

  /// ARQ-35: con estado conservado, al volver a verse recarga datos.
  final bool visible;

  @override
  State<PantallaDietaActual> createState() => _PantallaDietaActualState();
}

class _PantallaDietaActualState extends State<PantallaDietaActual> {
  /// Cobertura de micronutrientes calculada una vez por plan (antes se
  /// recalculaba en cada reconstrucción, con tirones al desplazar).
  /// ARQ-33: el fallo no queda cacheado y la clave incluye la
  /// huella del contexto (perfil/exclusiones cambian la cobertura).
  final _micros =
      CacheFuturo<List<Cobertura>>(ttl: const Duration(minutes: 10));

  Future<List<Cobertura>> _microsDe(PlanMensual plan) => _micros.obtener(
        '${plan.id}|${plan.huellaContexto}',
        () => widget.servicio.coberturaMicros(plan),
      );

  bool _cargando = true;
  bool _generando = false;
  PlanMensual? _plan;
  List<String> _pendientes = const [];
  String? _error;
  bool _desactualizada = false;
  List<String> _contextoUsado = const [];
  EstadoPreparacionDieta? _preparacion;
  FaseGeneracion? _fase;

  @override
  void didUpdateWidget(PantallaDietaActual old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible && !_generando) unawaited(_cargar());
  }

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
    final precargar = widget.precargarIa;
    if (precargar != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(precargar());
      });
    }
  }

  Future<void> _cargar() async {
    try {
      final plan = await widget.servicio.planDelMes(widget.reloj());
      final pendientes = await widget.servicio.datosPendientes();
      final preparacion = await widget.servicio.estadoPreparacion();
      final desactualizada = await widget.servicio.dietaDesactualizada(
        widget.reloj(),
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _pendientes = pendientes;
        _desactualizada = desactualizada;
        _contextoUsado = plan?.contextoUsado ?? const [];
        _preparacion = preparacion;
        _cargando = false;
        // RA3-UX-02: carga correcta = error anterior limpio.
        _error = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = mensajeErrorUsuario(e, 'No se pudo leer el archivo de dietas');
        _cargando = false;
      });
    }
  }

  Future<void> _generar({bool confirmar = false}) async {
    if (confirmar) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Generar una nueva versión?'),
          content: const Text(
            'La versión actual se conservará en MIS DIETAS. Se creará una versión nueva del plan de este mes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Generar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _generando = true;
      _error = null;
    });
    try {
      final r = await widget.servicio.generar(
        widget.reloj(),
        onFase: (f) {
          if (mounted) setState(() => _fase = f);
        },
      );
      if (!mounted) return;
      setState(() {
        _generando = false;
        _fase = null;
        if (r.esValido) {
          _plan = r.valor;
        } else {
          _error = r.errores.map((e) => e.mensaje).join('\n');
        }
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _generando = false;
        _fase = null;
        _error = mensajeErrorUsuario(e, 'No se pudo generar el plan');
      });
    }
  }

  /// Sustitución inteligente: equivalencias con gramos recalculados. Al
  /// elegir una, se archiva una nueva versión (la anterior no se altera).
  Future<void> _sustituir(PlanMensual plan, int c, int a, int r) async {
    final original = plan.comidas[c].alternativas[a].raciones[r];
    final elegida = await showModalBottomSheet<PropuestaSustitucion>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _HojaSustitucion(
        original: original,
        cargarPropuestas: () => widget.servicio.sustitutos(plan, c, a, r),
      ),
    );
    if (elegida == null || !mounted) return;
    // UX-21: confirmar antes de guardar la nueva versión (antes un
    // toque en la lista sustituía sin vuelta atrás visible).
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Sustituir este alimento?'),
        content: Text(
          '${original.nombre} (${original.gramos.round()} g) pasará a '
          '${elegida.alimento.nombre} (${elegida.gramos.round()} g). '
          'Se guardará una versión nueva del plan; la anterior se '
          'conserva en Mis dietas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_sustitucion'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sustituir'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await _sustituirConfirmado(plan, c, a, r, elegida, mensajero);
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = mensajeErrorUsuario(e, 'No se pudo sustituir'),
        );
      }
    }
  }

  Future<void> _sustituirConfirmado(
    PlanMensual plan,
    int c,
    int a,
    int r,
    PropuestaSustitucion elegida,
    ScaffoldMessengerState mensajero,
  ) async {
    final res = await widget.servicio.sustituir(
      plan,
      c,
      a,
      r,
      elegida,
      widget.reloj(),
    );
    if (!mounted) return;
    if (res.esValido) {
      // RA3-UX-02: sustitución correcta limpia el error anterior.
      setState(() {
        _plan = res.valor;
        _error = null;
      });
      mensajero.showSnackBar(
        SnackBar(
          content: Text(
            'Guardada la versión ${res.valor!.version}; '
            'la anterior se conserva en MIS DIETAS.',
          ),
        ),
      );
    } else {
      setState(() => _error = res.errores.map((e) => e.mensaje).join('\n'));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const EstadoCarga(mensaje: 'Cargando tu dieta…');
    final plan = _plan;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
          orden: 0,
          child: CabeceraCarpeta(
            carpeta: Carpeta.dietaActual,
            subtitulo: plan == null
                ? 'Tu plan del mes en curso'
                : 'Plan validado del mes en curso',
            pie: plan == null
                ? null
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChipCabecera(
                        icono: Icons.local_fire_department_rounded,
                        texto: '${plan.kcalObjetivo} kcal/día',
                        carpeta: Carpeta.dietaActual,
                      ),
                      ChipCabecera(
                        icono: Icons.restaurant_rounded,
                        texto: '${plan.comidas.length} comidas',
                        carpeta: Carpeta.dietaActual,
                      ),
                      ChipCabecera(
                        icono: Icons.layers_rounded,
                        texto: 'Versión ${plan.version}',
                        carpeta: Carpeta.dietaActual,
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        if (widget.hidratacion != null) ...[
          Aparicion(
            orden: 1,
            child: TarjetaHidratacion(servicio: widget.hidratacion!),
          ),
          const SizedBox(height: 14),
        ],
        if (_error != null) ...[
          Semantics(
            liveRegion: true,
            child: Card(
              color: fondoSuave(const Color(0xFFFDE7EE)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_error!, key: const Key('error_dieta')),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('reintentar_dieta'),
                      onPressed: _cargar,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (plan == null)
          ..._sinPlan()
        else ...[
          BotonesPdf(plan: plan, informes: widget.informes),
          const SizedBox(height: 12),
          if (plan.personalizacion.isNotEmpty) ...[
            Aparicion(
              orden: 2,
              child: _TarjetaPersonalizacion(plan.personalizacion),
            ),
            const SizedBox(height: 12),
          ],
          Builder(
            builder: (context) {
              final (clave, instruccion) = comentarioDieta(plan);
              return ComentarioIa(clave: clave, instruccion: instruccion);
            },
          ),
          VistaPlan(
            key: ValueKey(plan.id),
            plan: plan,
            onSustituir: (c, a, r) => _sustituir(plan, c, a, r),
          ),
          const SizedBox(height: 12),
          FutureBuilder(
            key: ValueKey('micros_${plan.id}'),
            future: _microsDe(
                plan), // UX-20: futuro memorizado por plan (CacheFuturo)
            builder: (context, s) => s.hasData
                ? PanelMicronutrientes(coberturas: s.data!)
                : s.hasError
                    // UX2-03: error visible, no panel invisible.
                    ? const Text(
                        'No se pudo calcular la cobertura de micronutrientes.',
                        key: Key('error_micronutrientes'),
                      )
                    : const Text('Calculando micronutrientes…'),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('boton_regenerar'),
            onPressed: _generando ? null : () => _generar(confirmar: true),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Generar nueva versión'),
          ),
          if (_desactualizada) ...[
            const SizedBox(height: 12),
            Card(
              key: const Key('dieta_desactualizada'),
              color: fondoSuave(const Color(0xFFFFF4D6)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Desactualizada',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF8A5A00),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'El perfil, los informes o la evolución han cambiado. El plan actual se conserva; genera una nueva versión si quieres actualizarlo.',
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      key: const Key('boton_regenerar_desactualizada'),
                      onPressed:
                          _generando ? null : () => _generar(confirmar: true),
                      child: const Text('Regenerar dieta'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (plan.modoAlternativoLocal)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Modo local alternativo: el motor determinista generó el plan.',
                key: Key('modo_local_dieta'),
              ),
            ),
          if (_contextoUsado.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Contexto usado (${_contextoUsado.length} datos)',
              key: const Key('contexto_dieta'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ],
        ],
      ],
    );
  }

  List<Widget> _sinPlan() {
    final listo = _preparacion?.listo ?? _pendientes.isEmpty;
    final mes = widget.reloj();
    return [
      Card(
        color: colorSuperficieFicha,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'DIETA - ${mesesTexto[mes.month - 1]} ${mes.year}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Estado: pendiente de generar',
                key: const Key('estado_pendiente'),
                style: TextStyle(color: colorTextoPanelSecundario),
              ),
              const SizedBox(height: 12),
              Text(
                'ESTADO DE PREPARACIÓN',
                style: TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w800,
                  color: colorTextoPanelSecundario,
                ),
              ),
              const SizedBox(height: 6),
              for (final item
                  in _preparacion?.items ?? const <ItemPreparacion>[])
                _Comprobacion(item.texto, item.estado, item.detalle),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      _BotonGenerar(
        activo: listo && !_generando,
        generando: _generando,
        alPulsar: () => _generar(),
      ),
      if (_generando && _fase != null) ...[
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            _fase!.etiqueta,
            key: const Key('fase_generacion'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        'El motor calcula la energía con tus datos y valida cada comida antes de guardar el plan. Nunca se genera automáticamente.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: colorTextoPanelSecundario),
      ),
    ];
  }
}

class _Comprobacion extends StatelessWidget {
  const _Comprobacion(this.texto, this.estado, this.detalle);

  final String texto;
  final EstadoPreparacionItem estado;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$texto: ${switch (estado) {
        EstadoPreparacionItem.correcto => 'correcto',
        EstadoPreparacionItem.bloqueante => 'bloqueante',
        EstadoPreparacionItem.informativo => 'informativo'
      }}${detalle == null ? '' : '. $detalle'}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              switch (estado) {
                EstadoPreparacionItem.correcto => Icons.check_circle_rounded,
                EstadoPreparacionItem.bloqueante => Icons.error_outline_rounded,
                EstadoPreparacionItem.informativo => Icons.info_outline_rounded,
              },
              color: switch (estado) {
                EstadoPreparacionItem.correcto => Carpeta.perfil.colorOscuro,
                EstadoPreparacionItem.bloqueante => const Color(0xFFB26A00),
                EstadoPreparacionItem.informativo => colorTextoPanelSecundario,
              },
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    texto,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (detalle != null)
                    Text(
                      detalle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorTextoPanelSecundario,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonGenerar extends StatelessWidget {
  const _BotonGenerar({
    required this.activo,
    required this.generando,
    required this.alPulsar,
  });

  final bool activo;
  final bool generando;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: activo || generando ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            colors: [ColoresApp.naranjaBoton1, ColoresApp.naranjaBoton2],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66FF7A1A),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: TextButton.icon(
          key: const Key('boton_generar'),
          onPressed: activo ? alPulsar : null,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            foregroundColor: const Color(0xFF2A1200),
            disabledForegroundColor: const Color(0xFF2A1200),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          icon: generando
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              : const Icon(Icons.auto_awesome_rounded, size: 26),
          label: Text(
            generando ? 'GENERANDO…' : 'GENERAR DIETA',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }
}

class _HojaSustitucion extends StatefulWidget {
  const _HojaSustitucion(
      {required this.original, required this.cargarPropuestas});

  final Racion original;

  /// UX2-02: fábrica para poder reintentar tras un error.
  final Future<List<PropuestaSustitucion>> Function() cargarPropuestas;

  @override
  State<_HojaSustitucion> createState() => _HojaSustitucionState();
}

class _HojaSustitucionState extends State<_HojaSustitucion> {
  late Future<List<PropuestaSustitucion>> _propuestas =
      widget.cargarPropuestas();

  static String _g(double v) => v.toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final original = widget.original;
    final o = original.nutrientes;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: FutureBuilder<List<PropuestaSustitucion>>(
          future: _propuestas,
          builder: (context, snap) {
            final lista = snap.data;
            return ListView(
              key: const Key('hoja_sustitucion'),
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(
                  'Sustituir ${original.nombre}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_g(original.gramos)} g · ${_g(o.kcal)} kcal · '
                  'P ${_g(o.proteinaG)} · HC ${_g(o.carbohidratosG)} · '
                  'G ${_g(o.grasaG)}',
                  style: TextStyle(color: colorTextoPanelSecundario),
                ),
                const SizedBox(height: 4),
                Text(
                  'Equivalencias por energía y macronutrientes, con los '
                  'gramos recalculados. Nunca se proponen alimentos con tus '
                  'alérgenos excluidos.',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorTextoPanelSecundario,
                  ),
                ),
                const SizedBox(height: 10),
                if (snap.hasError)
                  // UX2-02: error visible con salida, no spinner infinito.
                  Column(
                    key: const Key('error_sustitucion'),
                    children: [
                      const Text(
                        'No se pudieron calcular las equivalencias. '
                        'Vuelve a intentarlo.',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton(
                            key: const Key('reintentar_sustitucion'),
                            onPressed: () {
                              setState(() {
                                _propuestas = widget.cargarPropuestas();
                              });
                            },
                            child: const Text('Reintentar'),
                          ),
                          TextButton(
                            key: const Key('cerrar_sustitucion'),
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cerrar'),
                          ),
                        ],
                      ),
                    ],
                  )
                else if (lista == null)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (lista.isEmpty) ...[
                  const Text(
                    'No hay equivalencias compatibles.',
                    key: Key('sin_sustitutos'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const Key('cerrar_sustitucion'),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cerrar'),
                    ),
                  ),
                ] else
                  for (var i = 0; i < lista.length; i++)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        key: Key('sustituto_$i'),
                        title: Text(
                          lista[i].alimento.nombre,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${lista[i].estado.etiqueta.isEmpty ? '' : 'Peso ${lista[i].estado.etiqueta} · '}'
                          '${_g(lista[i].nutrientes.kcal)} kcal · '
                          'P ${_g(lista[i].nutrientes.proteinaG)} · '
                          'HC ${_g(lista[i].nutrientes.carbohidratosG)} · '
                          'G ${_g(lista[i].nutrientes.grasaG)}',
                        ),
                        trailing: Text(
                          '${_g(lista[i].gramos)} g',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        onTap: () => Navigator.pop(context, lista[i]),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Ajustes aplicados a la dieta (clínicos, guardarraíles e instrucciones).
class _TarjetaPersonalizacion extends StatelessWidget {
  const _TarjetaPersonalizacion(this.ajustes);
  final List<String> ajustes;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('personalizacion_clinica'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2F46D6), Color(0xFF7B2FF7)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'DIETA PERSONALIZADA: AJUSTES APLICADOS',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            for (final a in ajustes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $a',
                  style: const TextStyle(color: Colors.white, height: 1.3),
                ),
              ),
            const SizedBox(height: 4),
            const Text(
              'La IA local extrajo los datos; el motor nutricional los validó y '
              'calculó el plan.',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      );
}

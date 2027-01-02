import 'dart:async';

import '../widgets/estado_async.dart';

import 'package:material_ui/material_ui.dart';

import '../../ai/motor_analisis.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../../domain/clinico/analitos.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/resumen_clinico.dart';
import '../widgets/estilo.dart';

/// INFORMES CLÍNICOS PERSONALES: el usuario solo adjunta documentos. Gemma 4
/// lee todos los folios, los clasifica sola (sin carpetas visibles) y la
/// app genera el resumen visual con lo analizado.
class PantallaInformesClinicos extends StatefulWidget {
  const PantallaInformesClinicos({
    super.key,
    required this.servicio,
    this.visible = true,
  });

  final ServicioClinico servicio;

  /// PERF-UI-02: oculta en el IndexedStack no recarga ni se reconstruye.
  final bool visible;

  @override
  State<PantallaInformesClinicos> createState() =>
      _PantallaInformesClinicosState();
}

class _PantallaInformesClinicosState extends State<PantallaInformesClinicos>
    with WidgetsBindingObserver {
  PerfilClinico? _perfil;
  (String, DateTime)? _narrativa;
  InfoIa? _ia;
  bool _guardando = false;
  List<String> _errores = const [];
  StreamSubscription<void>? _sub;
  bool _sucio = false;
  bool _cargando = false;
  Object? _errorCarga;

  ServicioClinico get _s => widget.servicio;

  /// RA3-UX-03: reanudar en segundo plano nunca deja una excepción sin
  /// capturar; el fallo de lectura ya se muestra como error con reintento.
  Future<void> _reanudar() async {
    try {
      await _s.precargarSinInferencia();
      await _s.reanudarPendientes();
    } on Object {
      // Visible en la carga principal; aquí no se duplica el aviso.
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_cargar());
    _sub = _s.cambios.listen((_) {
      if (widget.visible) {
        unawaited(_cargar());
      } else {
        _sucio = true;
      }
    });
    // Los documentos guardan el último folio confirmado. Si Android cerró el
    // proceso mientras la app estaba en segundo plano, reanuda desde ese
    // punto al volver a INFORMES, sin exigir un segundo toque.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_reanudar());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // La suscripción de actividad vive en el sub-widget de progreso
    // (PERF2-07) y se cancela en su propio dispose.
    unawaited(_sub?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && widget.visible) {
      unawaited(_reanudar());
    }
  }

  @override
  void didUpdateWidget(PantallaInformesClinicos old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible && _sucio) {
      _sucio = false;
      unawaited(_cargar());
    }
  }

  Future<void> _cargar() async {
    // PERF-IA-05: single-flight; ráfagas de cambios = una recarga.
    if (_cargando) {
      _sucio = true;
      return;
    }
    _cargando = true;
    try {
      await _cargarUnaVez();
    } finally {
      _cargando = false;
      if (_sucio && widget.visible && mounted) {
        _sucio = false;
        unawaited(_cargar());
      }
    }
  }

  Future<void> _cargarUnaVez() async {
    // RA3-UX-03: si la lectura falla, error con reintento; antes la
    // excepción quedaba sin capturar y _perfil null = spinner eterno.
    try {
      final p = await _s.perfil();
      final n = await _s.narrativa();
      final ia = await _s.infoIa();
      if (!mounted) return;
      setState(() {
        _perfil = p;
        _narrativa = n;
        _ia = ia;
        _errorCarga = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _errorCarga = e);
    }
  }

  /// Adjuntar es inmediato: se cifra y guarda cada archivo y el análisis
  /// sigue en segundo plano aunque cambies de pantalla.
  Future<void> _adjuntar() async {
    final sel = _s.selector;
    if (sel == null) return;
    List<ArchivoAdjunto> archivos;
    try {
      archivos = await sel.elegir();
    } on FormatoNoCompatible catch (e) {
      if (!mounted) return;
      setState(() => _errores = [e.mensaje]);
      return;
    }
    if (archivos.isEmpty || !mounted) return;
    setState(() {
      _guardando = true;
      _errores = const [];
    });
    final errores = await _s.adjuntar(archivos);
    if (!mounted) return;
    setState(() {
      _guardando = false;
      _errores = errores;
    });
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final p = _perfil;
    if (p == null) {
      if (_errorCarga != null) {
        return EstadoError(
          accion: 'No se pudieron cargar tus informes',
          error: _errorCarga,
          alReintentar: () {
            setState(() => _errorCarga = null);
            unawaited(_cargar());
          },
        );
      }
      return const EstadoCarga(mensaje: 'Cargando tus informes…');
    }
    final ia = _ia;
    final preparando = _s.preparacionIa;
    final progreso = _s.progreso;
    final pendientes = p.documentos
        .where(
          (d) => d.estado != EstadoAnalisis.analizado && !d.excluidoPorUsuario,
        )
        .length;
    final avisos = [..._errores, ..._s.avisos];
    var orden = 0;
    return CustomScrollView(
      key: const Key('informes_scroll'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Aparicion(
              orden: orden++,
              child: _BotonAdjuntar(
                alPulsar: _guardando ? null : _adjuntar,
                guardando: _guardando,
              ),
            ),
          ),
        ),
        if (!p.vacio)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            sliver: _Documentos(
              servicio: _s,
              visible: widget.visible,
              documentos: p.documentos,
              alBorrar: (d) async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('¿Eliminar este documento?'),
                    content: Text(
                      'Se borrará «${d.nombre}», lo extraído de él y sus versiones e instantáneas en este dispositivo. La copia de Drive se actualizará en la próxima copia; los archivos ya exportados no se borran.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        key: const Key('confirmar_borrar_documento'),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Eliminar'),
                      ),
                    ],
                  ),
                );
                if (ok == true) await _s.borrar(d.id);
              },
              alReanudar: (d) => _s.reanudarError(d.id),
              alExcluir: (d) =>
                  _s.excluirDocumento(d.id, excluir: !d.excluidoPorUsuario),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.list(
            children: [
              // Sin contadores ni avisos de espera: solo el botón accionable
              // cuando hay documentos por analizar y nada está en curso. El
              // progreso real de descarga lo muestra el banner del agente.
              if (pendientes > 0 &&
                  ia?.estado != EstadoIa.noDisponible &&
                  progreso == null &&
                  preparando == null) ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const Key('reanudar_analisis_pendiente'),
                  onPressed: () => unawaited(_reanudar()),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('ANALIZAR DOCUMENTOS PENDIENTES'),
                ),
              ],
              for (var i = 0; i < avisos.length; i++) ...[
                const SizedBox(height: 6),
                Text(
                  avisos[i],
                  key: Key('aviso_informes_$i'),
                  style:
                      const TextStyle(fontSize: 11.5, color: Color(0xFFB45F00)),
                ),
              ],
              ..._pendientesRevision(p.documentos),
              const SizedBox(height: 16),
              if (p.resultados.isEmpty &&
                  p.ajustes.isEmpty &&
                  p.diagnosticos.isEmpty)
                ResumenClinicoVacio(
                  mensaje: p.vacio
                      ? 'Adjunta analíticas o informes: aquí verás tu resumen.'
                      : pendientes > 0
                          ? 'Tu resumen aparecerá aquí al terminar el análisis.'
                          : 'Sin datos con repercusión nutricional.',
                )
              else
                ResumenClinicoVisual(
                  perfil: p,
                  narrativa: _narrativa,
                  alDescartar: (r) => _s.descartarDato(
                    documentoId: r.documentoId!,
                    pagina: r.pagina,
                    analitoClave: r.analito.clave,
                  ),
                ),
              ..._descartados(p.documentos),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _pendientesRevision(List<DocumentoClinico> docs) {
    final filas = <Widget>[];
    final inventarios = <Widget>[];
    var indice = 0;
    for (final d in docs) {
      for (final h in d.hallazgos) {
        if (!h.pendienteRevision || h.confirmado || h.descartado) continue;
        final i = indice++;
        filas.add(
          ListTile(
            key: Key('revision_${d.id}_$i'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const IconoTono(Icons.rate_review_rounded, tam: 22),
            title: Text(h.texto),
            subtitle: Text(
              '«${d.nombre}» · folio ${h.pagina}'
              '${h.motivoRevision == null ? '' : ' · ${h.motivoRevision}'}'
              '${h.cita == null ? '' : '\nCita: «${h.cita}»'}',
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                TextButton(
                  key: Key('confirmar_${d.id}_$i'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _s.confirmarDato(
                    documentoId: d.id,
                    pagina: h.pagina,
                    texto: h.texto,
                  ),
                  child: const Text('Confirmar'),
                ),
                TextButton(
                  key: Key('descartar_revision_${d.id}_$i'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _s.descartarHallazgo(
                    documentoId: d.id,
                    pagina: h.pagina,
                    texto: h.texto,
                  ),
                  child: const Text('Descartar'),
                ),
              ],
            ),
          ),
        );
      }
      final inv = d.inventario;
      if (inv != null) {
        inventarios.add(
          Text(
            'Inventario «${d.nombre}»: ${inv.leidas}/${inv.total} unidades'
            '${inv.todasContabilizadas ? '' : ' · FALTAN UNIDADES'}',
            key: Key('inventario_${d.id}'),
            style: TextStyle(
              fontSize: 11,
              color: colorTextoPanelSecundario,
            ),
          ),
        );
      }
    }
    if (filas.isEmpty && inventarios.isEmpty) return const [];
    return [
      if (filas.isNotEmpty) ...[
        const SizedBox(height: 12),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            'REVISIÓN PENDIENTE (${filas.length})',
            key: const Key('revision_pendiente_titulo'),
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: colorTextoPanel,
            ),
          ),
        ),
        const Text(
          'Estos datos no entran en tu dieta hasta que los confirmes. '
          'Si están mal leídos, descártalos.',
          style: TextStyle(fontSize: 12),
        ),
        ...filas,
      ],
      if (inventarios.isNotEmpty) ...[
        const SizedBox(height: 8),
        ...inventarios,
      ],
    ];
  }

  /// Valores que el usuario marcó como mal leídos, con opción de restaurarlos.
  List<Widget> _descartados(List<DocumentoClinico> docs) {
    final filas = <Widget>[];
    for (final d in docs) {
      for (final h in d.hallazgos) {
        if (!h.descartado || h.tipo != TipoHallazgo.resultado) continue;
        final a = identificarAnalito(h.analito ?? h.texto);
        if (a == null) continue;
        filas.add(
          ListTile(
            key: Key('descartado_${a.clave}_${h.pagina}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const IconoTono(Icons.flag_rounded, tam: 22),
            title: Text(
              '${a.nombre}: ${h.valor ?? '—'} ${h.unidad ?? ''}'.trim(),
            ),
            subtitle: Text(
              'Folio ${h.pagina} de «${d.nombre}» · descartado por ti',
            ),
            trailing: TextButton(
              key: Key('restaurar_${a.clave}_${h.pagina}'),
              onPressed: () => _s.descartarDato(
                documentoId: d.id,
                pagina: h.pagina,
                analitoClave: a.clave,
                descartar: false,
              ),
              child: const Text('Restaurar'),
            ),
          ),
        );
      }
    }
    if (filas.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      Text(
        'DATOS DESCARTADOS (${filas.length})',
        style: TextStyle(
          fontWeight: FontWeight.w900,
          color: colorTextoPanel,
        ),
      ),
      ...filas,
    ];
  }
}

class _BotonAdjuntar extends StatelessWidget {
  const _BotonAdjuntar({required this.alPulsar, this.guardando = false});
  final VoidCallback? alPulsar;
  final bool guardando;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.informes;
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: c.degradadoAccesible,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: c.colorOscuro.withValues(alpha: 0.4),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: InkWell(
          key: const Key('boton_adjuntar'),
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (guardando)
                  const SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                  )
                else
                  const Icon(
                    Icons.upload_file_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        guardando
                            ? 'GUARDANDO Y CIFRANDO…'
                            : 'ADJUNTAR DOCUMENTOS',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'PDF, fotos, Word o texto',
                        style: TextStyle(color: Colors.white, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.add_circle_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Una sola línea con barra fina: lo que hace la IA, sin ocupar pantalla.
class _LineaEstado extends StatelessWidget {
  const _LineaEstado({super.key, required this.texto, required this.valor});
  final String texto;
  final double? valor;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: colorTextoPanelSecundario,
            ),
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: valor,
            minHeight: 3,
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      );
}

/// PERF2-07: el progreso (actividad cada 250 ms) reconstruye solo
/// esta lista, no toda la pantalla con resumen y revisión.
class _Documentos extends StatefulWidget {
  const _Documentos({
    required this.servicio,
    required this.visible,
    required this.documentos,
    required this.alBorrar,
    required this.alReanudar,
    required this.alExcluir,
  });

  final ServicioClinico servicio;
  final bool visible;
  final List<DocumentoClinico> documentos;
  final void Function(DocumentoClinico) alBorrar;
  final void Function(DocumentoClinico) alReanudar;

  /// ARQ-20: excluir/reincluir sin borrar.
  final void Function(DocumentoClinico) alExcluir;

  @override
  State<_Documentos> createState() => _DocumentosState();
}

class _DocumentosState extends State<_Documentos> {
  StreamSubscription<void>? _subActividad;

  List<DocumentoClinico> get documentos => widget.documentos;
  ProgresoAnalisis? get progreso => widget.servicio.progreso;
  int? get preparando => widget.servicio.preparacionIa;
  void Function(DocumentoClinico) get alBorrar => widget.alBorrar;
  void Function(DocumentoClinico) get alReanudar => widget.alReanudar;
  void Function(DocumentoClinico) get alExcluir => widget.alExcluir;

  @override
  void initState() {
    super.initState();
    _subActividad = widget.servicio.actividad.listen((_) {
      // Panel oculto en el IndexedStack: ni reconstruir.
      if (mounted && widget.visible) setState(() {});
    });
  }

  @override
  void didUpdateWidget(_Documentos old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) setState(() {});
  }

  @override
  void dispose() {
    unawaited(_subActividad?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  static IconData _icono(TipoDocumento t) => switch (t) {
        TipoDocumento.analitica => Icons.science_rounded,
        TipoDocumento.informeMedico => Icons.description_rounded,
        TipoDocumento.prescripcion => Icons.medication_rounded,
        TipoDocumento.alergologia => Icons.no_food_rounded,
        TipoDocumento.pruebaImagen => Icons.image_search_rounded,
        TipoDocumento.composicionCorporal => Icons.monitor_weight_rounded,
        TipoDocumento.otro => Icons.insert_drive_file_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final esperando = documentos
        .where(
          (d) =>
              d.estado == EstadoAnalisis.sinIa ||
              d.estado == EstadoAnalisis.pendiente,
        )
        .map((d) => d.id)
        .toList();
    // RA3-UX-11: documentos virtualizados (builder), no Column con
    // todas las tarjetas construidas al abrir Informes.
    return SliverList.builder(
      key: const Key('lista_documentos'),
      itemCount: documentos.length,
      itemBuilder: (context, indice) {
        final d = documentos[indice];
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Material(
            color: colorSuperficieFicha,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        _icono(d.tipo),
                        size: 20,
                        color: const Color(0xFF2F46D6),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.nombre,
                              key: Key('documento_${d.id}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              '${d.tipo.etiqueta} · ${d.paginas} folios',
                              style: TextStyle(
                                fontSize: 11,
                                color: colorTextoPanelSecundario,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (d.estado == EstadoAnalisis.error &&
                          !d.excluidoPorUsuario)
                        IconButton(
                          tooltip: 'Reanudar el análisis',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: () => alReanudar(d),
                        ),
                      IconButton(
                        key: Key('excluir_${d.id}'),
                        tooltip: d.excluidoPorUsuario
                            ? 'Volver a incluir en la dieta'
                            : 'Excluir de la dieta (no se borra)',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: Icon(
                          d.excluidoPorUsuario
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_rounded,
                          size: 20,
                        ),
                        onPressed: () => alExcluir(d),
                      ),
                      IconButton(
                        key: Key('borrar_${d.id}'),
                        tooltip: 'Eliminar',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                        onPressed: () => alBorrar(d),
                      ),
                    ],
                  ),
                  if (d.excluidoPorUsuario)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(30, 0, 8, 4),
                      child: Text(
                        'Excluido por ti: no cuenta en tu dieta ni bloquea su generación.',
                        style: TextStyle(
                          fontSize: 11,
                          color: colorTextoPanelSecundario,
                        ),
                      ),
                    )
                  // Aviso SOLO mientras se analiza (o espera a la IA).
                  else if (progreso != null &&
                      progreso!.documento == d.nombre &&
                      d.estado != EstadoAnalisis.analizado)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(30, 2, 8, 4),
                      child: _LineaEstado(
                        key: const Key('progreso_analisis'),
                        texto:
                            'Analizando · folio ${progreso!.pagina}/${progreso!.total}',
                        valor: progreso!.total == 0
                            ? null
                            : progreso!.pagina / progreso!.total,
                      ),
                    )
                  else if (preparando != null &&
                      esperando.isNotEmpty &&
                      esperando.first == d.id)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(30, 2, 8, 4),
                      child: _LineaEstado(
                        key: const Key('tarjeta_preparando_ia'),
                        texto:
                            'Preparando la IA local · $preparando % (solo la primera vez)',
                        valor: preparando! / 100,
                      ),
                    )
                  else if (d.estado == EstadoAnalisis.analizado)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(30, 2, 8, 4),
                      child: Text(
                        '${d.hallazgos.length} ${d.hallazgos.length == 1 ? 'dato extraído' : 'datos extraídos'}',
                        key: Key('analizado_${d.id}'),
                        style: TextStyle(
                          fontSize: 11,
                          color: colorTextoPanelSecundario,
                        ),
                      ),
                    )
                  else if (d.estado == EstadoAnalisis.error)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(30, 0, 8, 4),
                      child: Text(
                        'Análisis detenido: pulsa ANALIZAR DOCUMENTOS PENDIENTES para continuar',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFB45F00),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

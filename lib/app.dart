import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'application/ajustes/servicio_ajustes.dart' show ModoVisual;
import 'application/cache_futuro.dart';
import 'application/suplementacion/servicio_suplementacion.dart';
import 'application/actualizacion/servicio_actualizacion.dart';
import 'application/ia/politica_e2e.dart';
import 'presentation/pantallas/acceso_local.dart';
import 'composicion.dart';
import 'domain/dieta/plan.dart';
import 'domain/perfil/perfil.dart';
import 'presentation/pantallas/ajustes.dart';
import 'presentation/pantallas/alimentos.dart';
import 'presentation/pantallas/compra.dart';
import 'presentation/pantallas/dieta_actual.dart';
import 'presentation/pantallas/evolucion.dart';
import 'presentation/pantallas/informes_clinicos.dart';
import 'presentation/pantallas/inicio.dart';
import 'presentation/pantallas/mis_dietas.dart';
import 'presentation/pantallas/perfil.dart';
import 'presentation/pantallas/preparacion.dart';
import 'presentation/pantallas/recuperar_acceso.dart';
import 'presentation/pantallas/suplementacion.dart';
import 'presentation/tema/carpetas.dart';
import 'presentation/tema/tema.dart';
import 'presentation/tema/version.dart';
import 'presentation/widgets/barra_inferior.dart';
import 'presentation/widgets/comentario_ia.dart';
import 'presentation/widgets/insignia_ia.dart';
import 'presentation/widgets/oferta_actualizacion.dart';
import 'presentation/widgets/banner_agente_ia.dart';
import 'presentation/widgets/barra_superior.dart';
import 'presentation/widgets/estilo.dart';
import 'presentation/widgets/fondo_ecosistema.dart';
import 'presentation/pantallas/avisos.dart';
import 'data/plataforma/privacidad_visual.dart';

bool? _privacidadAplicada;

/// RA3-UX-09: construcciones reales de paneles del armazón (guarda
/// medida en tests: navegar no reconstruye paneles ocultos).
int construccionesPanelesArmazon = 0;

class NutriApp extends StatelessWidget {
  const NutriApp({super.key, required this.dependencias, this.reloj});

  final Dependencias dependencias;

  /// Permite fijar la fecha en las pruebas. Por defecto, la fecha local.
  final DateTime Function()? reloj;

  @override
  Widget build(BuildContext context) {
    // UX2-11: el modo nocturno de Ajustes aplica el tema oscuro real
    // (antes themeMode era siempre claro y solo cambiaban los paneles).
    return ValueListenableBuilder(
      valueListenable: dependencias.ajustes.general,
      builder: (context, general, _) => ValueListenableBuilder(
        valueListenable: dependencias.ajustes.visual,
        builder: (context, visual, _) => MaterialApp(
          title: 'NUTRIAPP',
          // Solo dos idiomas: castellano (España) o inglés.
          locale: general.idioma == 'en'
              ? const Locale('en')
              : const Locale('es', 'ES'),
          supportedLocales: const [Locale('es', 'ES'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          theme: temaClaro(),
          darkTheme: temaOscuro(),
          themeMode: visual.modo == ModoVisual.nocturno
              ? ThemeMode.dark
              : ThemeMode.light,
          // El asistente Gemma está disponible en todas las pantallas.
          // Tamaño de texto elegido en Ajustes (se aplica al instante).
          builder: (context, child) => ValueListenableBuilder<double>(
            valueListenable: dependencias.ajustes.escalaTexto,
            builder: (context, escala, _) => ValueListenableBuilder(
              valueListenable: dependencias.ajustes.visual,
              builder: (context, visual, _) {
                // Apariencia elegida en Ajustes: modo, brillo, animaciones y contraste.
                estiloActual = visual;
                // SEG-14: FLAG_SECURE según la opción guardada (solo al cambiar).
                if (_privacidadAplicada != visual.privacidadVisual) {
                  _privacidadAplicada = visual.privacidadVisual;
                  unawaited(PrivacidadVisual.aplicar(visual.privacidadVisual));
                }
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    // UX-02 + RA3-UX-07: escala del sistema combinada con
                    // el ajuste interno, nunca sustituida ni capada por
                    // debajo de lo pedido (antes 0,85–2,2 recortaba la
                    // accesibilidad). Solo un tope amplio de seguridad.
                    textScaler: TextScaler.linear(
                      (MediaQuery.textScalerOf(context).scale(10) / 10 * escala)
                          .clamp(0.5, 4.0),
                    ),
                    disableAnimations: !visual.animaciones ||
                        MediaQuery.of(context).disableAnimations,
                    highContrast: visual.altoContraste ||
                        MediaQuery.of(context).highContrast,
                    boldText:
                        visual.altoContraste || MediaQuery.of(context).boldText,
                  ),
                  child: AmbitoAsistente(
                    servicio: dependencias.asistente,
                    child: child!,
                  ),
                );
              },
            ),
          ),
          // SEG-04: primero sesión y contraseña local; después el estado de
          // la clave del espacio activo (un local dañado no bloquea Google).
          home: PuertaAcceso(
            acceso: dependencias.accesoLocal,
            cuenta: dependencias.cuenta,
            omitir: omitirAccesoLocalEnE2e(),
            app: Arranque(
              gestor: dependencias.gestorClave,
              esGoogle: dependencias.cuenta?.sesion.esGoogle ?? false,
              alCerrarSesion: dependencias.cuenta == null
                  ? null
                  : () async {
                      await dependencias.cuenta!.continuarSinCuenta();
                    },
              app: Armazon(
                reloj: reloj ?? DateTime.now,
                dependencias: dependencias,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Estructura común: barra superior (Inicio y Atrás), contenido de la
/// carpeta activa y barra inferior. Mantiene el historial de navegación.
class Armazon extends StatefulWidget {
  const Armazon({super.key, required this.reloj, required this.dependencias});

  final DateTime Function() reloj;
  final Dependencias dependencias;

  @override
  State<Armazon> createState() => _ArmazonState();
}

class _ArmazonState extends State<Armazon> with WidgetsBindingObserver {
  final List<Carpeta> _historial = [Carpeta.inicio];

  /// ARQ-35: carpetas ya visitadas; se montan una vez y conservan
  /// su estado efímero (scroll, selección) al volver, en vez de
  /// remontar solo la activa y perderlo todo.
  final Set<Carpeta> _visitadas = {Carpeta.inicio};

  /// ARQ-32: día con el que se montaron las carpetas. Al cambiar la
  /// fecha con la app abierta (medianoche, resumed) se invalidan.
  late DateTime _diaMontado;
  Timer? _temporizadorDia;

  StreamSubscription<void>? _subAvisos;
  bool _avisosPrevios = false;

  @override
  void initState() {
    super.initState();
    _diaMontado = widget.reloj();
    // RA3-UX-05: el punto de avisos sigue el estado real; antes solo
    // se recalculaba si el armazón se reconstruía por otro motivo.
    _avisosPrevios = _hayAvisos;
    _subAvisos = widget.dependencias.actualizacion.cambios.listen((_) {
      final ahora = _hayAvisos;
      if (mounted && ahora != _avisosPrevios) {
        _avisosPrevios = ahora;
        setState(() {});
      }
    });
    // ARQ-32: vigila el cambio de día con la app abierta.
    // PERF2-09: un temporizador hasta pasada la medianoche en vez
    // de despertar cada minuto durante toda la sesión.
    _programarCambioDia();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_preparacionSiFalta());
    unawaited(_iniciarCuenta());
    // Primera entrada: Gemma se descarga sola, sin pulsar nada.
    // El E2E de actualización no descarga el modelo real de 3,66 GB.
    if (arrancarAgenteAlAbrir()) {
      unawaited(widget.dependencias.agente?.arrancar() ?? Future<void>.value());
    }
    final a = widget.dependencias.actualizacion;
    unawaited(a.comprobar());
    // Mientras usas la app también busca versiones nuevas: así la nueva se
    // descarga en segundo plano y queda instalada en cuanto sales.
    if (a.fase != FaseActualizacion.desactivada) {
      // Cada 15 min (antes 5): al abrir/volver ya se comprueba y Android lo
      // hace cada 30 min en segundo plano; menos consultas de red y batería.
      _temporizador = Timer.periodic(
        const Duration(minutes: 15),
        (_) => a.comprobar(),
      );
    }
  }

  Future<void> _iniciarCuenta() async {
    final cuenta = widget.dependencias.cuenta;
    if (cuenta == null) return;
    await cuenta.iniciar();
    await widget.dependencias.copiaDrive?.cargarEstado();
    // ARQ-35: listener tras await solo si sigue montado (dispose ya
    // lo retira; sin esto quedaría un listener huérfano).
    if (!mounted) return;
    widget.dependencias.red?.addListener(_reintentarDrive);
  }

  void _reintentarDrive() {
    final red = widget.dependencias.red?.value;
    if (red != null && !red.sinConexion) {
      unawaited(
        widget.dependencias.copiaDrive?.alVolverLaRed() ?? Future<void>.value(),
      );
    }
  }

  /// Al abrir: si falta el permiso para instalar una actualización de NUTRIAPP,
  /// ofrece el ajuste del sistema como mucho una vez al día.
  Future<void> _preparacionSiFalta() async {
    final d = widget.dependencias;
    await d.ajustes.cargar();
    unawaited(_mantenimiento());
    final s = d.sistema;
    if (s == null ||
        !mounted ||
        const bool.fromEnvironment('NUTRIAPP_SIN_PREPARACION')) {
      return;
    }
    final ahora = DateTime.now().millisecondsSinceEpoch;
    if (ahora - d.ajustes.preparacionMostrada < 20 * 3600 * 1000) return;
    if (!await PantallaPreparacion.faltaAlgo(s) || !mounted) return;
    await d.ajustes.marcarPreparacionMostrada(ahora);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PantallaPreparacion(sistema: s)),
    );
  }

  /// Al abrir y al volver a la app: copia diaria (instantánea verificada) si
  /// hoy aún no hay, avisos reprogramados según Ajustes y el plan vigente, e
  /// importación de Health Connect si está conectada. Nunca bloquea la app.
  Future<void> _mantenimiento() async {
    // Una sola pasada a la vez y como mucho cada 10 min: al alternar entre
    // apps no se repiten la copia, la reprogramación de avisos y Health
    // Connect en cada vuelta (eran trabajos duplicados al volver).
    final ahora = DateTime.now();
    if (_manteniendo ||
        (_ultimoMantenimiento != null &&
            ahora.difference(_ultimoMantenimiento!) <
                const Duration(minutes: 10))) {
      return;
    }
    _manteniendo = true;
    _ultimoMantenimiento = ahora;
    try {
      await _mantenimientoSinLimite();
    } finally {
      _manteniendo = false;
    }
  }

  bool _manteniendo = false;
  DateTime? _ultimoMantenimiento;

  Future<void> _mantenimientoSinLimite() async {
    final d = widget.dependencias;
    try {
      if (d.ajustes.general.value.copiaDiaria) {
        await d.instantaneas.diariaSiToca();
      }
    } on Object {
      // El estado (error y reintento) queda visible en Ajustes → Copia.
    }
    try {
      await d.avisos.sincronizar();
    } on Object {
      // Sin permiso o sin plataforma: Ajustes → Notificaciones lo muestra.
    }
    try {
      if ((await d.salud.estado()).conectada) await d.salud.importar();
    } on Object {
      // Health Connect no disponible en este momento.
    }
  }

  Timer? _temporizador;
  DateTime? _ultimaVuelta;
  bool _recursosLiberados = false;

  /// ARQ-32: si cambió el día, las carpetas se remontan con la
  /// fecha nueva (plan/compra/hidratación dejan de mostrar ayer).
  void _programarCambioDia() {
    _temporizadorDia?.cancel();
    final ahora = widget.reloj();
    final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
    _temporizadorDia = Timer(
      manana.difference(ahora) + const Duration(seconds: 5),
      () {
        _comprobarCambioDia();
        _programarCambioDia();
      },
    );
  }

  void _comprobarCambioDia() {
    final hoy = widget.reloj();
    if (hoy.year == _diaMontado.year &&
        hoy.month == _diaMontado.month &&
        hoy.day == _diaMontado.day) {
      return;
    }
    _diaMontado = hoy;
    if (!mounted) return;
    setState(() {
      _generacion++;
      _planInicio.invalidar();
      _perfilInicio.invalidar();
    });
  }

  @override
  void dispose() {
    unawaited(_subAvisos?.cancel() ?? Future<void>.value());
    widget.dependencias.red?.removeListener(_reintentarDrive);
    WidgetsBinding.instance.removeObserver(this);
    _temporizador?.cancel();
    _temporizadorDia?.cancel();
    super.dispose();
  }

  /// Al salir de la app se instala la versión nueva ya descargada; al volver,
  /// se comprueba si hay otra.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    final a = widget.dependencias.actualizacion;
    if (estado == AppLifecycleState.paused) unawaited(a.alPasarASegundoPlano());
    if (estado == AppLifecycleState.resumed) {
      _comprobarCambioDia();
      _recursosLiberados = false;
      // RA3-UX-13: ráfagas de resumed (diálogos del sistema, permisos)
      // no relanzan todo el trabajo de vuelta cada vez.
      final ahora = DateTime.now();
      if (_ultimaVuelta != null &&
          ahora.difference(_ultimaVuelta!) < const Duration(seconds: 30)) {
        return;
      }
      _ultimaVuelta = ahora;
      a.alVolver();
      unawaited(a.comprobar());
      unawaited(_mantenimiento());
      unawaited(widget.dependencias.agente?.alVolver() ?? Future<void>.value());
      unawaited(
        widget.dependencias.copiaDrive?.alVolverLaRed() ?? Future<void>.value(),
      );
    }
    if (estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.hidden ||
        estado == AppLifecycleState.detached) {
      // RA3-UX-13: paused+hidden+detached llegan en cadena; liberar
      // recursos una sola vez por salida.
      if (!_recursosLiberados) {
        _recursosLiberados = true;
        unawaited(widget.dependencias.clinico.liberarRecursos());
      }
    }
  }

  Carpeta get _activa => _historial.last;

  /// Datos de la portada: se leen UNA vez al entrar en ella (antes se
  /// releían y descifraban en cada reconstrucción, lo que frenaba la app).
  /// ARQ-33: el fallo de lectura no queda cacheado para siempre.
  final _planInicio = CacheFuturo<PlanMensual?>(
    ttl: const Duration(minutes: 5),
  );
  final _perfilInicio = CacheFuturo<PerfilNutricional?>(
    ttl: const Duration(minutes: 5),
  );

  void _abrir(Carpeta c) {
    if (c == _activa) return;
    if (c == Carpeta.inicio) {
      _planInicio.invalidar();
      _perfilInicio.invalidar();
    }
    _visitadas.add(c);
    setState(() {
      if (c == Carpeta.inicio) {
        _historial
          ..clear()
          ..add(Carpeta.inicio);
      } else {
        _historial.remove(c);
        _historial.add(c);
      }
    });
  }

  void _atras() {
    if (_historial.length > 1) setState(_historial.removeLast);
  }

  /// Se incrementa tras restaurar una copia para recargar todas las
  /// carpetas con los datos restaurados.
  int _generacion = 0;

  Future<void> _abrirAjustes() async {
    final restaurado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PantallaAjustes(
          copias: widget.dependencias.copias,
          actualizacion: widget.dependencias.actualizacion,
          ajustes: widget.dependencias.ajustes,
          clinico: widget.dependencias.clinico,
          sistema: widget.dependencias.sistema,
          perfiles: widget.dependencias.perfiles,
          instantaneas: widget.dependencias.instantaneas,
          registro: widget.dependencias.registro,
          avisos: widget.dependencias.avisos,
          salud: widget.dependencias.salud,
          cuenta: widget.dependencias.cuenta,
          copiaDrive: widget.dependencias.copiaDrive,
          accesoLocal: widget.dependencias.accesoLocal,
          alGestionarCuenta: () => _abrir(Carpeta.perfil),
        ),
      ),
    );
    if (!mounted) return;
    if (restaurado == true) {
      setState(() {
        _historial
          ..clear()
          ..add(Carpeta.inicio);
        _generacion++;
        _planInicio.invalidar();
        _perfilInicio.invalidar();
      });
    } else if (_activa == Carpeta.inicio) {
      // PERF3-UI-02: solo se invalida la portada; antes _generacion++
      // remontaba todas las carpetas visitadas al volver de Ajustes.
      setState(() {
        _paneles.remove(Carpeta.inicio);
        _planInicio.invalidar();
        _perfilInicio.invalidar();
      });
    }
  }

  /// Hay algo que atender: versión lista para instalar o permiso pendiente.
  bool get _hayAvisos {
    final f = widget.dependencias.actualizacion.fase;
    return f == FaseActualizacion.lista || f == FaseActualizacion.requiereToque;
  }

  Future<void> _abrirAvisos() async {
    final d = widget.dependencias;
    await mostrarAvisos(
      context,
      actualizacion: d.actualizacion,
      clinico: d.clinico,
      planDelMes: d.dietas.planDelMes(widget.reloj()),
      alAbrir: _abrir,
      alAjustes: _abrirAjustes,
    );
  }

  void _abrirAlimentos() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaAlimentos(
          cargarBase: widget.dependencias.baseCompleta,
          cargarBase326: widget.dependencias.dietas.baseAlimentos,
          alergenosPerfil: () async =>
              (await widget.dependencias.perfiles.cargar())
                  ?.alergenosExcluidos ??
              const {},
        ),
      ),
    );
  }

  /// RA3-UX-09: paneles ya construidos por carpeta. El IndexedStack
  /// reconstruía TODAS las carpetas visitadas en cada rebuild del
  /// armazón (navegar, punto de avisos…): «se ralentiza al rato».
  /// Ahora cada panel se construye una vez por generación y solo se
  /// reconstruye cuando cambia su visibilidad (visible true/false).
  final _paneles = <Carpeta, (int, bool, Widget)>{};

  Widget _panelDe(Carpeta carpeta) {
    final visible = carpeta == _activa;
    final previo = _paneles[carpeta];
    if (previo != null && previo.$1 == _generacion && previo.$2 == visible) {
      return previo.$3;
    }
    construccionesPanelesArmazon++;
    final panel = carpeta == Carpeta.inicio || carpeta == Carpeta.perfil
        ? _contenidoDe(carpeta)
        : MarcoApartado(carpeta: carpeta, child: _contenidoDe(carpeta));
    _paneles[carpeta] = (_generacion, visible, panel);
    return panel;
  }

  Widget _contenidoDe(Carpeta carpeta) {
    switch (carpeta) {
      case Carpeta.inicio:
        return PantallaInicio(
          alAbrir: _abrir,
          fecha: widget.reloj(),
          alBuscarAlimentos: _abrirAlimentos,
          planDelMes: _planInicio.obtener(
            'inicio',
            () => widget.dependencias.dietas.planDelMes(widget.reloj()),
          ),
          datosPerfil: _perfilInicio.obtener(
            'inicio',
            widget.dependencias.perfiles.cargar,
          ),
          alAjustes: _abrirAjustes,
          alAvisos: _abrirAvisos,
          hayAvisos: _hayAvisos,
          version: versionCorta,
        );
      case Carpeta.perfil:
        return PantallaPerfil(
          repositorio: widget.dependencias.perfiles,
          informes: widget.dependencias.informes,
          planVigente: () =>
              widget.dependencias.dietas.planDelMes(widget.reloj()),
          clinico: widget.dependencias.clinico,
          evolucion: widget.dependencias.evolucion,
          alAbrirEvolucion: () => _abrir(Carpeta.evolucion),
          alAbrirInformes: () => _abrir(Carpeta.informes),
          interpretacionImc: widget.dependencias.interpretacionImc,
          reloj: widget.reloj,
          visible: _activa == Carpeta.perfil,
        );
      case Carpeta.informes:
        return PantallaInformesClinicos(
          servicio: widget.dependencias.clinico,
          visible: _activa == Carpeta.informes,
        );
      case Carpeta.dietaActual:
        return PantallaDietaActual(
          servicio: widget.dependencias.dietas,
          informes: widget.dependencias.informes,
          hidratacion: widget.dependencias.hidratacion,
          reloj: widget.reloj,
          // PERF-IA-04: Dieta no precarga Gemma por pendientes clínicos;
          // la IA se carga al generar o en Informes con trabajo real.
          visible: _activa == Carpeta.dietaActual,
        );
      case Carpeta.misDietas:
        return PantallaMisDietas(
          servicio: widget.dependencias.dietas,
          informes: widget.dependencias.informes,
          visible: _activa == Carpeta.misDietas,
          alIrDieta: () => _abrir(Carpeta.dietaActual),
        );
      case Carpeta.suplementacion:
        return PantallaSuplementacion(
          servicio: ServicioSuplementacion(widget.dependencias.dietas),
          reloj: widget.reloj,
          visible: _activa == Carpeta.suplementacion,
          alIrDieta: () => _abrir(Carpeta.dietaActual),
        );
      case Carpeta.evolucion:
        return PantallaEvolucion(
          servicio: widget.dependencias.evolucion,
          reloj: widget.reloj,
          visible: _activa == Carpeta.evolucion,
        );
      case Carpeta.compra:
        return PantallaCompra(
          servicio: widget.dependencias.compra,
          reloj: widget.reloj,
          visible: _activa == Carpeta.compra,
          alIrDieta: () => _abrir(Carpeta.dietaActual),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    // ACT-07: oferta de actualización nada más entrar (una por versión).
    return OfertaActualizacionAlEntrar(
      servicio: widget.dependencias.actualizacion,
      child: PopScope(
        canPop: _historial.length == 1,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _atras();
        },
        // Fondo único del ecosistema detrás de todo (barra de estado, contenido
        // y barra inferior): el mismo recurso en la portada y en los interiores.
        child: Stack(
          children: [
            // RepaintBoundary: el fondo no se repinta al cambiar el contenido.
            Positioned.fill(
              child: RepaintBoundary(
                child: FondoEcosistema(interior: _activa != Carpeta.inicio),
              ),
            ),
            Scaffold(
              backgroundColor: Colors.transparent,
              // En la portada el contenido continúa bajo la barra inferior.
              extendBody: _activa == Carpeta.inicio,
              body: Stack(
                children: [
                  Column(
                    children: [
                      BarraSuperior(
                        carpeta: _activa,
                        alInicio: () => _abrir(Carpeta.inicio),
                        alAtras: _atras,
                        alAjustes: _abrirAjustes,
                        alAvisos: _abrirAvisos,
                        hayAvisos: _hayAvisos,
                        // IA visible con actividad real en toda carpeta;
                        // en reposo no ocupa espacio (sin reserva).
                        insignia:
                            InsigniaIa(servicio: widget.dependencias.clinico),
                      ),
                      // Interfaz limpia: el banner solo aparece con actividad
                      // real o error accionable (descarga con progreso y
                      // pausa, análisis con folio y cancelación, pausa con
                      // reanudación o error). Sin conexión, «lista» o espera
                      // no ocupan espacio en ninguna carpeta ni en portada.
                      if (widget.dependencias.agente != null)
                        BannerAgenteIa(agente: widget.dependencias.agente!),
                      Expanded(
                        // ARQ-35: IndexedStack perezoso: cada carpeta se
                        // monta al visitarla y conserva su estado; las
                        // no visitadas no se montan (sin precargas).
                        child: IndexedStack(
                          index: _activa.index,
                          children: [
                            for (final carpeta in Carpeta.values)
                              if (!_visitadas.contains(carpeta))
                                const SizedBox.shrink()
                              else
                                KeyedSubtree(
                                  key: ValueKey('$carpeta-$_generacion'),
                                  // PERF-UI-02: paneles ocultos sin tickers
                                  // (spinners/animaciones no programan frames).
                                  child: TickerMode(
                                    enabled: carpeta == _activa,
                                    // PERF3-UI-01: repintado aislado por
                                    // carpeta; el fondo y la barra no se
                                    // re-rasterizan al desplazar.
                                    child: RepaintBoundary(
                                      child: _panelDe(carpeta),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              bottomNavigationBar: RepaintBoundary(
                child: BarraInferior(activa: _activa, alSeleccionar: _abrir),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

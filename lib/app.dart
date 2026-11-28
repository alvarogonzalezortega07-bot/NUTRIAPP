import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'application/suplementacion/servicio_suplementacion.dart';
import 'application/ajustes/servicio_ajustes.dart';
import 'application/actualizacion/servicio_actualizacion.dart';
import 'composicion.dart';
import 'presentation/pantallas/ajustes.dart';
import 'presentation/pantallas/alimentos.dart';
import 'presentation/pantallas/compra.dart';
import 'presentation/pantallas/dieta_actual.dart';
import 'presentation/pantallas/escaner.dart';
import 'presentation/pantallas/evolucion.dart';
import 'presentation/pantallas/informes_clinicos.dart';
import 'presentation/pantallas/inicio.dart';
import 'presentation/pantallas/mis_dietas.dart';
import 'presentation/pantallas/perfil.dart';
import 'presentation/pantallas/preparacion.dart';
import 'presentation/pantallas/recuperar_acceso.dart';
import 'presentation/pantallas/recordatorios.dart';
import 'presentation/pantallas/suplementacion.dart';
import 'presentation/tema/carpetas.dart';
import 'presentation/tema/tema.dart';
import 'presentation/widgets/barra_inferior.dart';
import 'presentation/widgets/comentario_ia.dart';
import 'presentation/widgets/insignia_ia.dart';
import 'presentation/widgets/barra_superior.dart';
import 'presentation/widgets/superficies.dart';

class NutriApp extends StatelessWidget {
  const NutriApp(
      {super.key, required this.dependencias, this.reloj, this.abrirCamara});

  final Dependencias dependencias;

  /// Sustituye la cámara en las pruebas.
  final AbrirCamara? abrirCamara;

  /// Permite fijar la fecha en las pruebas. Por defecto, la fecha local.
  final DateTime Function()? reloj;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NUTRIAPP',
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('es', 'ES')],
      debugShowCheckedModeBanner: false,
      theme: temaClaro(),
      darkTheme: temaOscuro(),
      themeMode: ThemeMode.light,
      // El asistente Gemma está disponible en todas las pantallas.
      // Tamaño de texto elegido en Ajustes (se aplica al instante).
      builder: (context, child) => ValueListenableBuilder<AspectoVisual>(
        valueListenable: dependencias.ajustes.aspecto,
        builder: (context, aspecto, _) => AmbienteVisual(
          aspecto: aspecto,
          child: ValueListenableBuilder<double>(
            valueListenable: dependencias.ajustes.escalaTexto,
            builder: (context, escala, _) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(escala),
                highContrast:
                    aspecto.altoContraste || MediaQuery.highContrastOf(context),
                disableAnimations: !aspecto.animaciones ||
                    MediaQuery.disableAnimationsOf(context),
              ),
              child: AmbitoAsistente(
                servicio: dependencias.asistente,
                child: child!,
              ),
            ),
          ),
        ),
      ),
      home: Arranque(
        gestor: dependencias.gestorClave,
        app: Armazon(
            reloj: reloj ?? DateTime.now,
            dependencias: dependencias,
            abrirCamara: abrirCamara),
      ),
    );
  }
}

/// Estructura común: barra superior (Inicio y Atrás), contenido de la
/// carpeta activa y barra inferior. Mantiene el historial de navegación.
class Armazon extends StatefulWidget {
  const Armazon(
      {super.key,
      required this.reloj,
      required this.dependencias,
      this.abrirCamara});

  final DateTime Function() reloj;
  final Dependencias dependencias;
  final AbrirCamara? abrirCamara;

  @override
  State<Armazon> createState() => _ArmazonState();
}

class _ArmazonState extends State<Armazon> with WidgetsBindingObserver {
  final List<Carpeta> _historial = [Carpeta.inicio];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_preparacionSiFalta());
    final a = widget.dependencias.actualizacion;
    unawaited(a.comprobar());
    // Mientras usas la app también busca versiones nuevas: así la nueva se
    // descarga en segundo plano y queda instalada en cuanto sales.
    if (a.fase != FaseActualizacion.desactivada) {
      _temporizador =
          Timer.periodic(const Duration(minutes: 5), (_) => a.comprobar());
    }
  }

  /// Al abrir: si falta algún requisito del sistema para actualizarse sola
  /// y preparar Gemma en segundo plano, se muestra (como mucho una vez al día).
  Future<void> _preparacionSiFalta() async {
    final d = widget.dependencias;
    await d.ajustes.cargar();
    final s = d.sistema;
    if (s == null ||
        !mounted ||
        const bool.fromEnvironment('NUTRIAPP_SIN_PREPARACION')) {
      return;
    }
    final ahora = DateTime.now().millisecondsSinceEpoch;
    if (ahora - d.ajustes.preparacionMostrada < 20 * 3600 * 1000) return;
    if (!await PantallaPreparacion.faltaAlgo(s, d.ajustes) || !mounted) return;
    await d.ajustes.marcarPreparacionMostrada(ahora);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PantallaPreparacion(
            sistema: s, ajustes: d.ajustes, clinico: d.clinico)));
  }

  Timer? _temporizador;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _temporizador?.cancel();
    super.dispose();
  }

  /// Al salir de la app se instala la versión nueva ya descargada; al volver,
  /// se comprueba si hay otra.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    final a = widget.dependencias.actualizacion;
    if (estado == AppLifecycleState.paused) unawaited(a.alPasarASegundoPlano());
    if (estado == AppLifecycleState.resumed) {
      a.alVolver();
      unawaited(a.comprobar());
    }
  }

  Carpeta get _activa => _historial.last;

  void _abrir(Carpeta c) {
    if (c == _activa) return;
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
              perfiles: widget.dependencias.perfiles,
              actualizacion: widget.dependencias.actualizacion,
              ajustes: widget.dependencias.ajustes,
              clinico: widget.dependencias.clinico,
              sistema: widget.dependencias.sistema,
              alNavegar: _abrir,
              alRecordatorios: _abrirRecordatorios)),
    );
    if (!mounted) return;
    if (restaurado == true) {
      setState(() {
        _historial
          ..clear()
          ..add(Carpeta.inicio);
        _generacion++;
      });
    } else if (_activa == Carpeta.inicio) {
      // Refresca avisos de la portada (p. ej. copia automática activada).
      setState(() => _generacion++);
    }
  }

  void _abrirRecordatorios() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PantallaRecordatorios(
        programador: widget.dependencias.recordatorios,
      ),
    ));
  }

  void _abrirAlimentos() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PantallaAlimentos(cargarBase: widget.dependencias.baseCompleta),
      ),
    );
  }

  Widget _contenido() {
    switch (_activa) {
      case Carpeta.inicio:
        return PantallaInicio(
          alAbrir: _abrir,
          fecha: widget.reloj(),
          alBuscarAlimentos: _abrirAlimentos,
          planDelMes: widget.dependencias.dietas.planDelMes(widget.reloj()),
        );
      case Carpeta.perfil:
        return PantallaPerfil(
            repositorio: widget.dependencias.perfiles,
            informes: widget.dependencias.informes,
            planVigente: () =>
                widget.dependencias.dietas.planDelMes(widget.reloj()),
            clinico: widget.dependencias.clinico,
            evolucion: widget.dependencias.evolucion,
            alAbrir: _abrir,
            reloj: widget.reloj);
      case Carpeta.informes:
        return PantallaInformesClinicos(servicio: widget.dependencias.clinico);
      case Carpeta.dietaActual:
        return PantallaDietaActual(
            servicio: widget.dependencias.dietas,
            informes: widget.dependencias.informes,
            hidratacion: widget.dependencias.hidratacion,
            reloj: widget.reloj);
      case Carpeta.misDietas:
        return PantallaMisDietas(
            servicio: widget.dependencias.dietas,
            informes: widget.dependencias.informes);
      case Carpeta.suplementacion:
        return PantallaSuplementacion(
            servicio: ServicioSuplementacion(widget.dependencias.dietas),
            reloj: widget.reloj);
      case Carpeta.evolucion:
        return PantallaEvolucion(
            servicio: widget.dependencias.evolucion,
            reloj: widget.reloj,
            clinico: widget.dependencias.clinico,
            abrirInformes: () => _abrir(Carpeta.informes));
      case Carpeta.escaner:
        return PantallaEscaner(
            servicio: widget.dependencias.escaner,
            abrirCamara: widget.abrirCamara ?? abrirCamaraEscaner);
      case Carpeta.compra:
        return PantallaCompra(
            servicio: widget.dependencias.compra, reloj: widget.reloj);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _historial.length == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _atras();
      },
      child: Scaffold(
        backgroundColor: _activa == Carpeta.inicio
            ? ColoresApp.fondo
            : _activa.fondoInterior,
        body: Column(
          children: [
            BarraSuperior(
              carpeta: _activa,
              alInicio: () => _abrir(Carpeta.inicio),
              alAtras: _atras,
              alAjustes: _abrirAjustes,
              alRecordatorios: _abrirRecordatorios,
              insignia: _activa == Carpeta.informes
                  ? InsigniaIa(servicio: widget.dependencias.clinico)
                  : null,
            ),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey('$_activa-$_generacion'),
                child: _activa == Carpeta.inicio || _activa == Carpeta.perfil
                    ? _contenido()
                    : Theme(
                        data: temaInterior(Theme.of(context), _activa,
                            AmbienteVisual.de(context)),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                _activa.fondoInterior,
                                Color.lerp(
                                    _activa.fondoInterior, Colors.white, .7)!,
                              ],
                            ),
                          ),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1050),
                              child: _contenido(),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
        bottomNavigationBar:
            BarraInferior(activa: _activa, alSeleccionar: _abrir),
      ),
    );
  }
}

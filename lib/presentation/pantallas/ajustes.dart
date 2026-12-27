import 'dart:async';
import 'dart:typed_data';
import '../widgets/errores_usuario.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../application/actualizacion/servicio_actualizacion.dart';
import '../../application/copias/servicio_copia_drive.dart';
import '../../application/copias/servicio_copias.dart';
import '../../application/identidad/servicio_acceso_local.dart';
import '../../application/identidad/servicio_cuenta.dart';
import 'privacidad.dart';
import '../../domain/identidad/politica_copia.dart';
import '../tema/version.dart';
import 'ajustes_extra.dart';
import 'ajustes_servicios.dart';
import '../../application/avisos/servicio_avisos.dart';
import '../../application/copias/instantaneas.dart';
import '../../application/salud/servicio_salud.dart';
import '../../application/evolucion/servicio_evolucion.dart';
import 'preparacion.dart';
import '../../application/sistema/servicio_sistema.dart';
import '../../application/ajustes/servicio_ajustes.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../../application/perfil/repositorio_perfil.dart';
import '../../domain/perfil/perfil.dart';
import '../widgets/estilo.dart';
import '../widgets/fondo_ecosistema.dart';

/// Ajustes. Incluye las copias de seguridad cifradas (crear, verificar y
/// restaurar). Devuelve `true` al cerrarse si se han restaurado datos.
class PantallaAjustes extends StatefulWidget {
  const PantallaAjustes({
    super.key,
    required this.copias,
    this.actualizacion,
    this.ajustes,
    this.clinico,
    this.sistema,
    this.perfiles,
    this.instantaneas,
    this.registro = const RegistroCambiosNulo(),
    this.avisos,
    this.salud,
    this.alGestionarCuenta,
    this.cuenta,
    this.copiaDrive,
    this.accesoLocal,
  });

  /// Copias diarias (instantáneas verificadas e inmutables).
  final ServicioInstantaneas? instantaneas;
  final RegistroCambios registro;

  /// Notificaciones locales reales.
  final ServicioAvisos? avisos;

  /// Health Connect.
  final ServicioSalud? salud;

  /// «Gestionar cuenta» y el avatar abren PERFIL NUTRICIONAL.
  final VoidCallback? alGestionarCuenta;

  /// Sesión local o Google. Null en pruebas antiguas: se muestra modo local.
  final ServicioCuenta? cuenta;

  /// Copia cifrada en Drive. Solo con sesión Google.
  final ServicioCopiaDrive? copiaDrive;

  /// Acceso local (bloquear / borrar credencial, SEG-04/08).
  final ServicioAccesoLocal? accesoLocal;

  /// Para el «Objetivo principal» de la configuración general.
  final RepositorioPerfil? perfiles;

  final ServicioCopias copias;
  final ServicioAjustes? ajustes;
  final ServicioClinico? clinico;
  final ServicioSistema? sistema;

  /// Diagnóstico de las actualizaciones automáticas (sin avisos en la app).
  final ServicioActualizacion? actualizacion;

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  DateTime? _ultima;
  bool? _automatica;
  bool _ocupado = false;
  bool _restaurado = false;
  bool _cuentaCambiada = false;

  PerfilNutricional? _perfil;
  int _seccionActiva = 0;

  /// UX-20: intensidad en curso del slider (se guarda al soltar).
  double? _intensidadEnCurso;
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _scroll = ScrollController();
  final _secciones = {for (final s in _menu) s.$2: GlobalKey()};

  /// UX-14: el menú sigue exactamente el orden del contenido.
  static const _menu = [
    (Icons.settings_rounded, 'GENERAL'),
    (Icons.palette_rounded, 'APARIENCIA Y VISUALIZACIÓN'),
    (Icons.shield_rounded, 'CUENTA Y SEGURIDAD'),
    (Icons.cloud_upload_rounded, 'COPIA DE SEGURIDAD'),
    (Icons.link_rounded, 'INTEGRACIONES'),
    (Icons.notifications_rounded, 'NOTIFICACIONES'),
    (Icons.language_rounded, 'IDIOMA Y REGIÓN'),
    (Icons.accessibility_new_rounded, 'ACCESIBILIDAD'),
    (Icons.memory_rounded, 'IA Y ANÁLISIS'),
    (Icons.info_rounded, 'INFORMACIÓN'),
  ];

  @override
  void initState() {
    super.initState();
    _cargar();
    final g = widget.ajustes?.general.value;
    _nombre.text = g?.nombre ?? '';
    _correo.text = g?.correo ?? '';
    widget.perfiles?.cargar().then((p) {
      if (mounted) setState(() => _perfil = p);
    }).catchError((Object _) {});
  }

  @override
  void dispose() {
    // Lo escrito en nombre y correo se guarda aunque se salga sin pulsar
    // Intro ni tocar fuera del campo.
    _guardadoTexto?.cancel();
    _guardarTextosAhora();
    _nombre.dispose();
    _correo.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Tras desplazar a mano, la pestaña activa pasa a ser la del apartado
  /// visible arriba (la selección sigue al contenido).
  void _seguirSeccion() {
    if (!_scroll.hasClients || _navegando) return;
    final vista = _scroll.position.context.storageContext.findRenderObject();
    if (vista is! RenderBox) return;
    final arriba = vista.localToGlobal(Offset.zero).dy + 40;
    var mejor = _seccionActiva;
    double? dist;
    for (var i = 0; i < _menu.length; i++) {
      final o = _secciones[_menu[i].$2]?.currentContext?.findRenderObject();
      if (o is! RenderBox || !o.attached) continue;
      final y = o.localToGlobal(Offset.zero).dy;
      if (y <= arriba && (dist == null || arriba - y < dist)) {
        dist = arriba - y;
        mejor = i;
      }
    }
    if (mejor != _seccionActiva && mounted) {
      setState(() => _seccionActiva = mejor);
    }
  }

  bool _navegando = false;

  void _irA(String seccion) {
    final c = _secciones[seccion]?.currentContext;
    if (c != null) {
      _navegando = true;
      Scrollable.ensureVisible(
        c,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      ).whenComplete(() => _navegando = false);
    }
  }

  Timer? _guardadoTexto;

  /// Guardado automático de nombre y correo (700 ms después de teclear).
  void _programarGuardadoTexto() {
    _guardadoTexto?.cancel();
    _guardadoTexto = Timer(
      const Duration(milliseconds: 700),
      _guardarTextosAhora,
    );
  }

  void _guardarTextosAhora() {
    final a = widget.ajustes;
    if (a == null) return;
    final g = a.general.value;
    final nombre = _nombre.text.trim(), correo = _correo.text.trim();
    if (g.nombre == nombre && g.correo == correo) return;
    unawaited(a.cambiarGeneral(g.copiar(nombre: nombre, correo: correo)));
  }

  Future<void> _guardarGeneral(
    PreferenciasGenerales Function(PreferenciasGenerales) cambio,
  ) async {
    final a = widget.ajustes;
    if (a == null) return;
    await a.cambiarGeneral(cambio(a.general.value));
    if (mounted) setState(() {});
  }

  Future<void> _guardarVisual(
    PreferenciasVisuales Function(PreferenciasVisuales) cambio,
  ) async {
    final a = widget.ajustes;
    if (a == null) return;
    await a.cambiarVisual(cambio(a.visual.value));
    if (mounted) setState(() {});
  }

  Future<void> _cambiarObjetivo(Objetivo? o) async {
    final repo = widget.perfiles;
    final p = _perfil;
    if (repo == null || p == null) return;
    final nuevo = p.copiar(objetivo: () => o);
    await repo.guardar(nuevo);
    if (mounted) setState(() => _perfil = nuevo);
  }

  Future<void> _cargar() async {
    final u = await widget.copias.ultimaCopia();
    final a = await widget.copias.gestor?.protegida();
    if (mounted) {
      setState(() {
        _ultima = u;
        _automatica = a;
      });
    }
  }

  String _fecha(DateTime f) {
    String d(int n) => n.toString().padLeft(2, '0');
    return '${d(f.day)}/${d(f.month)}/${f.year} a las ${d(f.hour)}:${d(f.minute)}';
  }

  Future<String?> _pedirContrasena({required bool nueva}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _DialogoContrasenaCopia(
        nueva: nueva,
        validar: widget.copias.validarContrasena,
      ),
    );
  }

  Future<void> _crear() async {
    final pw = await _pedirContrasena(nueva: true);
    if (pw == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    try {
      final r = await widget.copias.crearYExportar(pw);
      m.showSnackBar(
        SnackBar(
          content: Text(
            r.esValido
                ? 'Copia verificada: ${r.valor}. Guárdala en un lugar seguro fuera del móvil.'
                : r.errores.first.mensaje,
          ),
        ),
      );
      await _cargar();
    } on Object catch (e) {
      m.showSnackBar(SnackBar(
          content: Text(mensajeErrorUsuario(e, 'No se pudo crear la copia'))));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _restaurar() async {
    final m = ScaffoldMessenger.of(context);
    final Uint8List? bytes;
    try {
      bytes = await widget.copias.canal.importar();
    } on Object catch (e) {
      // RA-14: archivo demasiado grande o ilegible, sin tumbar la pantalla.
      m.showSnackBar(SnackBar(
          content: Text(mensajeErrorUsuario(e, 'No se pudo abrir la copia'))));
      return;
    }
    if (bytes == null || !mounted) return;
    final pw = await _pedirContrasena(nueva: false);
    if (pw == null || !mounted) return;
    setState(() => _ocupado = true);
    final r = await widget.copias.abrir(bytes, pw);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!r.esValido) {
      m.showSnackBar(SnackBar(content: Text(r.errores.first.mensaje)));
      return;
    }
    final c = r.valor!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Restaurar esta copia?'),
        content: Text(
          'Copia del ${_fecha(c.creada)} con '
          '${c.documentos.length} documentos. Se sustituirán los datos '
          'de esta sesión por los de la copia (lo que no venga en la '
          'copia se retira). Antes se guarda una instantánea de tus '
          'datos actuales, recuperable en Copia de seguridad. La otra '
          'sesión (local o Google) no se toca.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_restaurar'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final n = await widget.copias.restaurar(c);
    _restaurado = true;
    m.showSnackBar(SnackBar(content: Text('Restaurados $n documentos.')));
  }

  Widget _seccion(String nombre, Widget panel) =>
      KeyedSubtree(key: _secciones[nombre], child: panel);

  Widget _fila(
    IconData icono,
    String texto,
    Widget derecha, {
    Key? key,
    VoidCallback? alPulsar,
  }) =>
      InkWell(
        key: key,
        onTap: alPulsar,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: decoracionCristal(neonCian, radio: 12),
          child: Row(
            children: [
              Icon(icono, color: const Color(0xFF1252C4), size: 20),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Text(
                  texto,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 2,
                child: Align(alignment: Alignment.centerRight, child: derecha),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const azul = Color(0xFF1252C4);
    final aj = widget.ajustes;
    final g = aj?.general.value ?? const PreferenciasGenerales();
    final v = aj?.visual.value ?? const PreferenciasVisuales();
    // Todos los paneles seguidos en una sola columna (en tableta, las dos
    // columnas dejaban huecos enormes bajo el panel más corto y estrechaban
    // los campos hasta partir palabras).
    Widget pareja(Widget a, Widget b) => Column(children: [a, b]);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _restaurado || _cuentaCambiada);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF3F86CF),
        body: Stack(
          children: [
            const Positioned.fill(child: FondoEcosistema(interior: true)),
            Column(
              children: [
                _cabecera(),
                Expanded(
                  child: DisposicionApartado(
                    claveMenu: const Key('menu_ajustes'),
                    color: azul,
                    opciones: _menu,
                    seleccion: _seccionActiva,
                    imagen: 'assets/portada/ajustes_engranaje.png',
                    alElegir: (i) {
                      setState(() => _seccionActiva = i);
                      _irA(_menu[i].$2);
                    },
                    contenido: NotificationListener<ScrollEndNotification>(
                      onNotification: (_) {
                        _seguirSeccion();
                        return false;
                      },
                      child: SingleChildScrollView(
                        // Conserva la posición al girar la pantalla (el contenido
                        // cambia de sitio en el árbol entre móvil y tableta).
                        key: const PageStorageKey('ajustes_contenido'),
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                        child: Column(
                          children: [
                            _seccion('GENERAL', _panelGeneral(g)),
                            _seccion(
                              'APARIENCIA Y VISUALIZACIÓN',
                              _panelApariencia(v),
                            ),
                            pareja(
                              _seccion('CUENTA Y SEGURIDAD', _panelCuenta()),
                              _seccion('COPIA DE SEGURIDAD', _panelCopias()),
                            ),
                            pareja(
                              _seccion('INTEGRACIONES', _panelIntegraciones()),
                              _seccion('NOTIFICACIONES', _panelAvisos(g)),
                            ),
                            pareja(
                              _seccion('IDIOMA Y REGIÓN', _panelIdioma(g)),
                              _seccion('ACCESIBILIDAD', _panelAccesibilidad(v)),
                            ),
                            _seccion('IA Y ANÁLISIS', _panelIa()),
                            _seccion('INFORMACIÓN', _panelInformacion()),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cabecera() {
    const azul = Color(0xFF1252C4);
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF2082A63), Color(0xD90E3F86)],
        ),
        border: Border(
          bottom: BorderSide(color: neonCian.withValues(alpha: 0.55)),
        ),
        boxShadow: [
          BoxShadow(
            color: neonCian.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          child: Row(
            children: [
              BotonNeon(
                key: const Key('ajustes_atras'),
                etiqueta: 'Atrás',
                icono: Icons.chevron_left_rounded,
                tam: 48,
                sobreOscuro: true,
                alPulsar: () => Navigator.pop(context, _restaurado),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(23),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0E3478), azul],
                    ),
                    border: Border.all(color: neonCian, width: 1.6),
                    boxShadow: [
                      BoxShadow(
                        color: neonCian.withValues(alpha: 0.45),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.settings_rounded, color: Colors.white),
                      SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'AJUSTES',
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (MediaQuery.sizeOf(context).width >= 640) ...[
                const SizedBox(width: 10),
                const LogoNutriapp(escala: 0.8),
              ],
              const SizedBox(width: 8),
              BotonNeon(
                key: const Key('ajustes_inicio'),
                etiqueta: 'Inicio',
                icono: Icons.home_outlined,
                color: const Color(0xFF2FD04A),
                tam: 48,
                sobreOscuro: true,
                alPulsar: () => Navigator.pop(context, _restaurado),
              ),
              if (widget.alGestionarCuenta != null) ...[
                const SizedBox(width: 6),
                _Avatar(
                  nombre: widget.ajustes?.general.value.nombre ?? '',
                  alPulsar: _gestionarCuenta,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _panelGeneral(PreferenciasGenerales g) => PanelConfort(
        titulo: 'Configuración general',
        icono: Icons.settings_rounded,
        color: const Color(0xFF1252C4),
        child: LayoutBuilder(
          builder: (context, r) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _datosGenerales()),
              if (r.maxWidth >= 560) ...[
                const SizedBox(width: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/portada/esc_perfil.jpg',
                    width: 220,
                    height: 150,
                    cacheWidth: 660,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _datosGenerales() => Column(
        children: [
          FilaAjuste(
            icono: Icons.person_rounded,
            etiqueta: 'Nombre del usuario',
            control: TextField(
              key: const Key('ajuste_nombre'),
              controller: _nombre,
              decoration: const InputDecoration(
                hintText: 'Tu nombre',
                suffixIcon: Icon(Icons.edit_outlined, size: 20),
              ),
              onChanged: (_) => _programarGuardadoTexto(),
              onSubmitted: (t) =>
                  _guardarGeneral((x) => x.copiar(nombre: t.trim())),
              onTapOutside: (_) =>
                  _guardarGeneral((x) => x.copiar(nombre: _nombre.text.trim())),
            ),
          ),
          FilaAjuste(
            icono: Icons.mail_rounded,
            etiqueta: 'Correo vinculado',
            nota:
                'Se guarda cifrado en este dispositivo y forma parte de tus copias si las activas.',
            control: TextField(
              key: const Key('ajuste_correo'),
              controller: _correo,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'correo@ejemplo.com',
                suffixIcon: Icon(Icons.edit_outlined, size: 20),
              ),
              onChanged: (_) => _programarGuardadoTexto(),
              onSubmitted: (t) =>
                  _guardarGeneral((x) => x.copiar(correo: t.trim())),
              onTapOutside: (_) =>
                  _guardarGeneral((x) => x.copiar(correo: _correo.text.trim())),
            ),
          ),
          if (widget.perfiles != null)
            FilaAjuste(
              icono: Icons.track_changes_rounded,
              etiqueta: 'Objetivo principal',
              nota: 'El mismo de tu Perfil nutricional: cambiarlo aquí '
                  'lo cambia allí (una sola fuente).',
              control: DropdownButtonFormField<Objetivo>(
                key: ValueKey('ajuste_objetivo_${_perfil?.objetivo}'),
                initialValue: _perfil?.objetivo,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF092A43),
                ),
                decoration: const InputDecoration(hintText: 'Sin definir'),
                items: [
                  for (final o in Objetivo.values)
                    DropdownMenuItem(value: o, child: Text(o.etiqueta)),
                ],
                onChanged: _perfil == null ? null : _cambiarObjetivo,
              ),
            ),
        ],
      );

  Widget _panelApariencia(PreferenciasVisuales v) {
    Widget modo(ModoVisual m, List<Color> colores) {
      final activo = v.modo == m;
      return Expanded(
        child: InkWell(
          key: Key('modo_${m.name}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => _guardarVisual((x) => x.copiar(modo: m)),
          child: Container(
            height: MediaQuery.sizeOf(context).width >= 1000 ? 168 : 112,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colores,
              ),
              border: Border.all(
                color: activo ? neonCian : Colors.white,
                width: activo ? 2.4 : 1.2,
              ),
              boxShadow: [
                if (activo)
                  BoxShadow(
                    color: neonCian.withValues(alpha: 0.6),
                    blurRadius: 12,
                  ),
              ],
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: GridView.count(
                        crossAxisCount: 3,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        children: [
                          for (var i = 0; i < 6; i++)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(
                                  alpha: m == ModoVisual.confort ? 0.75 : 0.35,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      m.etiqueta,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        color: m == ModoVisual.confort
                            ? const Color(0xFF092A43)
                            : Colors.white,
                      ),
                    ),
                  ],
                ),
                if (activo)
                  const Positioned(
                    right: 0,
                    top: 0,
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF2FD04A),
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return PanelConfort(
      titulo: 'Apariencia y visualización',
      icono: Icons.palette_rounded,
      color: const Color(0xFF1252C4),
      child: LayoutBuilder(
        builder: (context, r) {
          final modos = Row(
            children: [
              modo(ModoVisual.futurista, const [
                Color(0xFF1B4F9A),
                Color(0xFF0A1F45),
              ]),
              const SizedBox(width: 8),
              modo(ModoVisual.confort, const [
                Color(0xFFE6F1FC),
                Color(0xFFB9D3EE),
              ]),
              const SizedBox(width: 8),
              modo(ModoVisual.nocturno, const [
                Color(0xFF1A1F3D),
                Color(0xFF05070F),
              ]),
            ],
          );
          final intensidad = Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            decoration: decoracionCristal(neonCian, radio: 14),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.wb_sunny_outlined,
                      color: Color(0xFF0E4FB8),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Intensidad de efectos luminosos',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF092A43),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: decoracionValor(),
                      child: Text(
                        '${((_intensidadEnCurso ?? v.intensidad) * 100).round()} %',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
                Slider(
                  key: const Key('ajuste_intensidad'),
                  value: _intensidadEnCurso ?? v.intensidad,
                  divisions: 20,
                  // UX-20: arrastrar no guarda ni reconstruye todo en
                  // cada paso; se persiste una vez al soltar.
                  onChanged: (x) => setState(() => _intensidadEnCurso = x),
                  onChangeEnd: (x) {
                    _intensidadEnCurso = null;
                    _guardarVisual((p) => p.copiar(intensidad: x));
                  },
                ),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Suave',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Intenso',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
          final interruptores = Column(
            children: [
              pildora(
                SwitchListTile(
                  key: const Key('ajuste_animaciones'),
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.play_arrow_rounded,
                    color: Color(0xFF0E4FB8),
                  ),
                  title: const Text('Animaciones y transiciones'),
                  value: v.animaciones,
                  onChanged: (x) =>
                      _guardarVisual((p) => p.copiar(animaciones: x)),
                ),
              ),
              pildora(
                SwitchListTile(
                  key: const Key('ajuste_resplandor'),
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF0E4FB8),
                  ),
                  title: const Text('Efectos de resplandor'),
                  value: v.resplandor,
                  onChanged: (x) =>
                      _guardarVisual((p) => p.copiar(resplandor: x)),
                ),
              ),
            ],
          );
          if (r.maxWidth >= 640) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: modos),
                const SizedBox(width: 10),
                Expanded(
                  flex: 9,
                  child: Column(
                    children: [
                      intensidad,
                      const SizedBox(height: 7),
                      interruptores,
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            children: [
              modos,
              const SizedBox(height: 10),
              intensidad,
              const SizedBox(height: 7),
              interruptores,
            ],
          );
        },
      ),
    );
  }

  Widget _panelCuenta() {
    final cuenta = widget.cuenta;
    final sesion = cuenta?.sesion;
    final google = sesion?.esGoogle == true;
    return PanelConfort(
      titulo: 'Cuenta y seguridad',
      icono: Icons.shield_rounded,
      color: const Color(0xFF1252C4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fila(
            Icons.person_rounded,
            'Perfil nutricional',
            const Icon(Icons.chevron_right_rounded),
            key: const Key('gestionar_cuenta'),
            alPulsar: _gestionarCuenta,
          ),
          _fila(
            Icons.lock_rounded,
            'Cambiar contraseña de la copia exportada',
            const Icon(Icons.chevron_right_rounded),
            key: const Key('cambiar_contrasena'),
            alPulsar: _cambiarContrasena,
          ),
          _fila(
            Icons.verified_user_rounded,
            'Datos cifrados en el dispositivo',
            const Icon(Icons.verified_rounded, color: Color(0xFF1E9E1A)),
          ),
          if (widget.ajustes != null)
            ValueListenableBuilder(
              valueListenable: widget.ajustes!.visual,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('ajuste_privacidad_visual'),
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.visibility_off_rounded),
                title: const Text('Privacidad visual'),
                subtitle: const Text(
                  'Oculta la app en «recientes» y bloquea las capturas '
                  'de pantalla mientras está activada.',
                ),
                value: v.privacidadVisual,
                onChanged: (x) =>
                    _guardarVisual((p) => p.copiar(privacidadVisual: x)),
              ),
            ),
          if (cuenta != null) ...[
            const SizedBox(height: 8),
            Text(
              google
                  ? 'Sesión Google: ${sesion?.correo ?? sesion?.uid ?? ''}'
                  : 'Modo local: los datos no se mezclan con ninguna cuenta Google.',
              key: const Key('estado_sesion'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 8),
            if (!google)
              FilledButton.icon(
                key: const Key('continuar_con_google'),
                onPressed: _ocupado ? null : _continuarConGoogle,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Continuar con Google'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: const Color(0xFF1252C4),
                ),
              ),
            // UX-14: en modo local no se ofrece «continuar sin cuenta»
            // (ya estás sin cuenta); solo cerrar sesión en Google.
            if (google)
              OutlinedButton.icon(
                key: const Key('continuar_sin_cuenta'),
                onPressed: _ocupado ? null : _continuarSinCuenta,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Cerrar sesión de Google'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
          ],
          const Divider(height: 20),
          const Text(
            'Privacidad y tus datos',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
          ),
          const SizedBox(height: 6),
          _fila(
            Icons.privacy_tip_rounded,
            'Política de privacidad',
            const Icon(Icons.chevron_right_rounded),
            key: const Key('ver_privacidad_ajustes'),
            alPulsar: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaPrivacidad(),
              ),
            ),
          ),
          if (!google && widget.accesoLocal != null)
            OutlinedButton.icon(
              key: const Key('bloquear_ahora'),
              onPressed: _ocupado
                  ? null
                  : () {
                      widget.accesoLocal!.bloquear();
                      Navigator.pop(context, true);
                    },
              icon: const Icon(Icons.lock_rounded),
              label: const Text('Bloquear ahora'),
            ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            key: const Key('borrar_datos_dispositivo'),
            onPressed: _ocupado ? null : _borrarDatosDispositivo,
            icon: const Icon(Icons.delete_forever_rounded),
            label: Text(
              google
                  ? 'Borrar datos de esta cuenta en el dispositivo'
                  : 'Borrar datos locales del dispositivo',
            ),
          ),
          if (google) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('eliminar_cuenta'),
              onPressed: _ocupado ? null : _eliminarCuenta,
              icon: const Icon(Icons.person_remove_rounded),
              label: const Text('Eliminar mi cuenta de NUTRIAPP'),
            ),
          ],
          if (cuenta == null)
            _fila(
              Icons.logout_rounded,
              'Cerrar sesión',
              const Text(
                'Modo local',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF28536A),
                ),
              ),
              key: const Key('cerrar_sesion'),
              alPulsar: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Estás en modo local: tus datos están solo en este dispositivo, '
                    'cifrados. Android no los copia a la nube. Exporta una copia .nutriapp '
                    'para recuperarlos si pierdes el móvil.',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _continuarConGoogle() async {
    final cuenta = widget.cuenta;
    final m = ScaffoldMessenger.of(context);
    if (cuenta == null) return;
    try {
      if (!await cuenta.googleDisponible()) {
        m.showSnackBar(
          const SnackBar(
            content: Text(
              'El acceso con Google no está configurado en esta instalación. '
              'Puedes seguir en modo local, sin conexión.',
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Continuar con Google'),
          content: const Text(
            'Firebase Authentication recibirá tu identificador, correo '
            'y nombre, no tus datos de salud. No se pide permiso de '
            'Drive ahora; la copia en Drive es opcional y se activa '
            'después con tu frase de copia.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('confirmar_google_ajustes'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      setState(() => _ocupado = true);
      await cuenta.continuarConGoogle();
      _cuentaCambiada = true;
      await widget.copiaDrive?.cargarEstado();
      if (!mounted) return;
      setState(() {});
      m.showSnackBar(
        const SnackBar(
          content: Text(
            'Sesión Google abierta. Los datos locales de este dispositivo no se han mezclado.',
          ),
        ),
      );
    } on Object catch (e) {
      m.showSnackBar(
        SnackBar(
            content:
                Text(mensajeErrorUsuario(e, 'No se pudo entrar con Google'))),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _continuarSinCuenta() async {
    final cuenta = widget.cuenta;
    if (cuenta == null) return;
    if (cuenta.sesion.esGoogle) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Cerrar sesión de Google?'),
          content: const Text(
            'Pasarás al modo local y se pedirá tu contraseña de acceso '
            'local. Cerrar sesión no borra la copia de Drive, ni el '
            'permiso concedido, ni tu cuenta de NUTRIAPP (Firebase): '
            'para eso usa «Borrar copia» o «Eliminar mi cuenta».',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('confirmar_cerrar_sesion'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cerrar sesión'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _ocupado = true);
    try {
      await cuenta.continuarSinCuenta();
      _cuentaCambiada = true;
      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _gestionarCuenta() {
    final f = widget.alGestionarCuenta;
    if (f == null) return;
    Navigator.pop(context, _restaurado);
    f();
  }

  /// La contraseña protege la clave de las copias cifradas exportadas.
  Future<void> _cambiarContrasena() async {
    final g = widget.copias.gestor;
    final m = ScaffoldMessenger.of(context);
    if (g == null) {
      m.showSnackBar(
        const SnackBar(content: Text('No disponible en la vista previa web.')),
      );
      return;
    }
    final pw = await _pedirContrasena(nueva: true);
    if (pw == null || !mounted) return;
    try {
      await g.proteger(pw);
      m.showSnackBar(
        const SnackBar(content: Text('Contraseña de las copias actualizada.')),
      );
      await _cargar();
    } on Object catch (e) {
      m.showSnackBar(
        SnackBar(
            content: Text(
                mensajeErrorUsuario(e, 'No se pudo cambiar la contraseña'))),
      );
    }
  }

  Widget _panelCopias() {
    return PanelConfort(
      key: const Key('seccion_copias'),
      titulo: 'Copia de seguridad',
      icono: Icons.cloud_upload_rounded,
      color: const Color(0xFF1252C4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '1 · En este dispositivo',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            widget.cuenta?.sesion.esGoogle == true
                ? 'Datos de esta cuenta en el dispositivo'
                : 'Acceso local en este dispositivo',
            key: const Key('estado_copia_auto'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
          ),
          const SizedBox(height: 6),
          const Text(
            PoliticaCopia.recuperacionLocal,
            key: Key('aviso_recuperacion_local'),
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            _automatica == true
                ? 'Clave de cifrado: protegida además con la contraseña de la copia exportada. Nunca se guarda en claro junto a los datos.'
                : 'Clave de cifrado: protegida en este dispositivo (Keystore o tu contraseña de acceso local). Nunca se guarda en claro junto a los datos.',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          const Text(
            'Cada cambio guarda al instante una versión cifrada en el dispositivo '
            '(las 10 últimas de cada apartado). Su contenido solo sale si activas '
            'la copia en Drive o exportas una copia.',
            style: TextStyle(fontSize: 12),
          ),
          if (widget.instantaneas != null) ...[
            const SizedBox(height: 8),
            PanelInstantaneas(
              servicio: widget.instantaneas!,
              registro: widget.registro,
              ajustes: widget.ajustes,
              alRestaurado: () => _restaurado = true,
            ),
            const Divider(height: 18),
            const Text(
              '2 · Archivo cifrado para guardar fuera del móvil',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _ultima == null
                    ? Icons.info_outline_rounded
                    : Icons.check_circle_rounded,
                color:
                    _ultima == null ? Colors.blueGrey : const Color(0xFF1E9E1A),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _ultima == null
                      ? 'Aún no has hecho ninguna copia.'
                      : 'Última copia: ${_fecha(_ultima!)}',
                  key: const Key('estado_copia'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (kIsWeb)
            const Text(
              'No disponible en la vista previa web (no guarda datos).',
              style: TextStyle(fontWeight: FontWeight.w700),
            )
          else ...[
            FilledButton.icon(
              key: const Key('boton_crear_copia'),
              onPressed: _ocupado ? null : _crear,
              icon: const Icon(Icons.ios_share_rounded),
              label: Text(
                widget.instantaneas == null
                    ? 'REALIZAR COPIA AHORA'
                    : 'EXPORTAR COPIA CIFRADA',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: const Color(0xFF1252C4),
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('boton_restaurar_copia'),
              onPressed: _ocupado ? null : _restaurar,
              icon: const Icon(Icons.restore_rounded),
              label: const Text('RESTAURAR UNA COPIA'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
            ),
          ],
          if (widget.copiaDrive != null &&
              widget.cuenta?.sesion.esGoogle == true) ...[
            const Divider(height: 18),
            const Text(
              '3 · Copia cifrada en tu Google Drive',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
            const SizedBox(height: 6),
            const Text(
              'Se cifra en el móvil con tu frase de copia y se guarda en la carpeta '
              'privada de NUTRIAPP en tu cuenta. Google guarda el '
              'archivo cifrado y metadatos (tamaño y fecha), pero no puede leer su '
              'contenido. Sin tu frase no hay recuperación, ni con la cuenta Google.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<EstadoCopiaDrive>(
              valueListenable: widget.copiaDrive!.estado,
              builder: (context, e, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    e.ultimaCorrecta == null
                        ? 'Aún no hay copia en Drive.'
                        : 'Última copia en Drive: ${_fecha(e.ultimaCorrecta!)}',
                    key: const Key('estado_copia_drive'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (e.mensaje != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      e.mensaje!,
                      key: const Key('mensaje_copia_drive'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const Key('boton_copia_drive'),
                    onPressed: _ocupado ? null : _copiaDriveAhora,
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: const Text('Hacer copia ahora'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: const Color(0xFF1252C4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('boton_cambiar_frase_drive'),
                    onPressed: _ocupado ? null : _cambiarFraseDrive,
                    icon: const Icon(Icons.key_rounded),
                    label: const Text(
                        'Crear o cambiar frase de la copia en Drive'),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('boton_borrar_drive'),
                    onPressed: _ocupado ? null : _borrarCopiaDrive,
                    icon: const Icon(Icons.cloud_off_rounded),
                    label: const Text('Borrar copia de Google Drive'),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('boton_restaurar_drive'),
                    onPressed: _ocupado ? null : _restaurarDrive,
                    icon: const Icon(Icons.cloud_download_rounded),
                    label: const Text('Restaurar desde Google Drive'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_ocupado)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    );
  }

  Future<String?> _pedirFraseDrive({required bool crear}) async {
    final a = TextEditingController();
    final b = TextEditingController();
    final frase = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          crear ? 'Frase de la copia en Drive' : 'Tu frase de copia',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              crear
                  ? 'Elige una frase de al menos 12 caracteres. Cifra tu '
                      'copia en Drive: sin ella no se puede recuperar, ni '
                      'con tu cuenta Google. No es tu contraseña de '
                      'acceso local ni la de la copia exportada.'
                  : 'Escribe la frase con la que cifraste tu copia en Drive.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('frase_drive'),
              controller: a,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Frase de la copia en Drive',
              ),
            ),
            if (crear) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('frase_drive_2'),
                controller: b,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Repite la frase',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_frase_drive'),
            onPressed: () {
              if (a.text.length < 12 || (crear && a.text != b.text)) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Usa al menos 12 caracteres y repite la misma frase.',
                    ),
                  ),
                );
                return;
              }
              Navigator.pop(ctx, a.text);
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    a.clear();
    b.clear();
    return frase;
  }

  Future<void> _copiaDriveAhora() async {
    final d = widget.copiaDrive;
    if (d == null) return;
    setState(() => _ocupado = true);
    try {
      var e = await d.hacerCopiaAhora();
      if (e.requiereFrase && mounted) {
        final crear =
            e.sobreLegado || (e.mensaje?.contains('Crea tu frase') ?? false);
        final frase = await _pedirFraseDrive(crear: crear);
        if (frase != null) e = await d.hacerCopiaAhora(frase: frase);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.mensaje ?? 'Copia terminada.')));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _cambiarFraseDrive() async {
    final d = widget.copiaDrive;
    if (d == null) return;
    final frase = await _pedirFraseDrive(crear: true);
    if (frase == null || !mounted) return;
    setState(() => _ocupado = true);
    try {
      final e = await d.hacerCopiaAhora(frase: frase);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.mensaje ?? 'Frase actualizada.')),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _borrarCopiaDrive() async {
    final d = widget.copiaDrive;
    if (d == null) return;
    final ok = await _confirmarBorrado(
      titulo: '¿Borrar la copia de Google Drive?',
      texto: 'Se borrarán la copia cifrada y su sobre de la carpeta privada '
          'de NUTRIAPP en tu Drive. Los datos de este dispositivo y tu '
          'cuenta no se tocan.',
    );
    if (!ok || !mounted) return;
    setState(() => _ocupado = true);
    try {
      final e = await d.borrarCopiaDrive();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.mensaje ?? 'Copia borrada.')),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<bool> _confirmarBorrado({
    required String titulo,
    required String texto,
  }) async {
    final campo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(texto),
            const SizedBox(height: 12),
            TextField(
              key: const Key('confirmar_borrar_texto'),
              controller: campo,
              decoration: const InputDecoration(
                labelText: 'Escribe BORRAR para confirmar',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_borrado'),
            onPressed: () => Navigator.pop(ctx, campo.text.trim() == 'BORRAR'),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _borrarDatosDispositivo() async {
    final google = widget.cuenta?.sesion.esGoogle == true;
    final ok = await _confirmarBorrado(
      titulo: google
          ? '¿Borrar los datos de esta cuenta en el dispositivo?'
          : '¿Borrar los datos locales del dispositivo?',
      texto: google
          ? 'Se borrarán documentos, historial, instantáneas, originales '
              'y apartados de esta cuenta Google en este dispositivo. '
              'No se borra la copia de Drive ni tu cuenta; los datos '
              'locales no se tocan.'
          : 'Se borrarán documentos, historial, instantáneas, originales, '
              'apartados y la contraseña de acceso local. No se puede '
              'deshacer. Las copias exportadas que guardes fuera siguen '
              'existiendo.',
    );
    if (!ok || !mounted) return;
    final gestor = widget.copias.gestor;
    if (gestor == null) return;
    setState(() => _ocupado = true);
    try {
      await gestor.borrarDefinitivamente();
      if (!google) await widget.accesoLocal?.borrarCredencial();
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mensajeErrorUsuario(e, 'No se pudo borrar'))),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _eliminarCuenta() async {
    final cuenta = widget.cuenta;
    final gestor = widget.copias.gestor;
    if (cuenta == null || gestor == null) return;
    final ok = await _confirmarBorrado(
      titulo: '¿Eliminar tu cuenta de NUTRIAPP?',
      texto: 'Se borrará primero la copia de Drive, después tu usuario de '
          'Firebase y el permiso OAuth concedido, y por último los '
          'datos de esta cuenta en el dispositivo. No se borra tu '
          'cuenta de Google, ni archivos exportados o compartidos, ni '
          'Health Connect. Los datos locales no se tocan. Google puede '
          'pedirte volver a entrar para confirmar.',
    );
    if (!ok || !mounted) return;
    setState(() => _ocupado = true);
    try {
      final d = widget.copiaDrive;
      if (d != null) {
        final e = await d.borrarCopiaDrive();
        if (e.fase == FaseCopiaDrive.error) {
          throw StateError(e.mensaje ?? 'No se pudo borrar la copia.');
        }
      }
      await cuenta.eliminarCuentaGoogle(
        antesDeCambiarSesion: gestor.borrarDefinitivamente,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${mensajeErrorUsuario(e, 'No se pudo completar la eliminación')} '
              'Si Google pide reautenticación, cierra sesión, vuelve a '
              'entrar y repite.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _restaurarDrive() async {
    final d = widget.copiaDrive;
    if (d == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Restaurar desde Google Drive?'),
        content: const Text(
          'Se descifrará la copia de tu cuenta y se sustituirán los datos de esta sesión Google. '
          'Antes se guarda una instantánea de los datos actuales. '
          'Los datos del modo local no se tocan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_restaurar_drive'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _ocupado = true);
    try {
      var e = await d.restaurarDesdeDrive();
      if (e.requiereFrase && !e.sobreLegado && mounted) {
        final frase = await _pedirFraseDrive(crear: false);
        if (frase != null) e = await d.restaurarDesdeDrive(frase: frase);
      }
      if (e.fase == FaseCopiaDrive.lista &&
          (e.mensaje?.startsWith('Restaurados') ?? false)) {
        _restaurado = true;
        if (e.sobreLegado && mounted) {
          final frase = await _pedirFraseDrive(crear: true);
          if (frase != null) {
            final migracion = await d.hacerCopiaAhora(frase: frase);
            e = migracion;
          }
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.mensaje ?? 'Restauración terminada.')),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Widget _panelIntegraciones() => PanelConfort(
        titulo: 'Integraciones',
        icono: Icons.link_rounded,
        color: const Color(0xFF1252C4),
        child: PanelSalud(servicio: widget.salud ?? _saludNula),
      );

  static final _saludNula = ServicioSalud(
    fuente: const FuenteSaludNula(),
    evolucion: ServicioEvolucion(
      mediciones: RepositorioMedicionesMemoria(),
      perfiles: RepositorioPerfilMemoria(),
    ),
    perfiles: RepositorioPerfilMemoria(),
  );

  Widget _panelAvisos(PreferenciasGenerales g) => PanelConfort(
        titulo: 'Notificaciones',
        icono: Icons.notifications_rounded,
        color: const Color(0xFF1252C4),
        child: widget.avisos != null && widget.ajustes != null
            ? PanelNotificaciones(
                avisos: widget.avisos!, ajustes: widget.ajustes!)
            : const Text('No disponibles en esta vista.'),
      );

  Widget _panelIdioma(PreferenciasGenerales g) => PanelConfort(
        titulo: 'Idioma y región',
        icono: Icons.language_rounded,
        color: const Color(0xFF1252C4),
        child: Column(
          children: [
            // UX-14: un solo idioma no es un desplegable.
            const ListTile(
              key: Key('ajuste_idioma'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.translate_rounded),
              title: Text('Idioma'),
              subtitle: Text('Castellano (España). Es el único idioma '
                  'disponible por ahora.'),
            ),
            FilaAjuste(
              icono: Icons.place_rounded,
              etiqueta: 'Región',
              control: DropdownButtonFormField<String>(
                key: const Key('ajuste_region'),
                initialValue: g.region,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF092A43),
                ),
                items: [
                  for (final r in PreferenciasGenerales.regiones)
                    DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: (r) {
                  if (r != null) _guardarGeneral((p) => p.copiar(region: r));
                },
              ),
            ),
          ],
        ),
      );

  Widget _panelAccesibilidad(PreferenciasVisuales v) {
    final aj = widget.ajustes;
    return PanelConfort(
      titulo: 'Accesibilidad',
      icono: Icons.accessibility_new_rounded,
      color: const Color(0xFF1252C4),
      child: Column(
        children: [
          if (aj != null)
            ValueListenableBuilder<double>(
              valueListenable: aj.escalaTexto,
              builder: (context, e, _) => Row(
                children: [
                  const Icon(
                    Icons.text_fields_rounded,
                    color: Color(0xFF1252C4),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Tamaño de texto',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  SegmentedButton<double>(
                    key: const Key('ajuste_texto_rapido'),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 0.9,
                        label: Text('A', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: 1.0,
                        label: Text('A', style: TextStyle(fontSize: 15)),
                      ),
                      ButtonSegment(
                        value: 1.3,
                        label: Text('A', style: TextStyle(fontSize: 19)),
                      ),
                    ],
                    selected: {e <= 0.95 ? 0.9 : (e >= 1.2 ? 1.3 : 1.0)},
                    onSelectionChanged: (s) => aj.cambiarEscala(s.first),
                  ),
                ],
              ),
            ),
          if (aj != null)
            ListTile(
              key: const Key('ajuste_texto'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune_rounded),
              title: const Text('Más tamaños de texto'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PantallaTamanoTexto(ajustes: aj),
                ),
              ),
            ),
          SwitchListTile(
            key: const Key('ajuste_contraste'),
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.contrast_rounded),
            title: const Text('Alto contraste'),
            value: v.altoContraste,
            onChanged: (x) => _guardarVisual((p) => p.copiar(altoContraste: x)),
          ),
        ],
      ),
    );
  }

  Widget _panelIa() => PanelConfort(
        titulo: 'IA y análisis',
        icono: Icons.memory_rounded,
        color: const Color(0xFF1252C4),
        child: Column(
          children: [
            if (widget.clinico != null)
              ListTile(
                key: const Key('ajuste_ia'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.memory_rounded),
                title: const Text('IA local (Gemma 4)'),
                subtitle:
                    const Text('Estado, descarga y prueba de rendimiento'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaIaLocal(clinico: widget.clinico!),
                  ),
                ),
              ),
            if (widget.sistema != null)
              ListTile(
                key: const Key('ajuste_preparacion'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.system_update_alt_rounded),
                title: const Text('Actualizaciones automáticas'),
                subtitle: const Text(
                  'Permiso necesario para instalar nuevas versiones',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PantallaPreparacion(sistema: widget.sistema!),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _panelInformacion() => PanelConfort(
        titulo: 'Información',
        icono: Icons.info_rounded,
        color: const Color(0xFF1252C4),
        child: Column(
          children: [
            const ListTile(
              key: Key('version_instalada'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.info_rounded),
              title: Text('Versión instalada'),
              subtitle: Text('NUTRIAPP $versionApp'),
            ),
            if (widget.actualizacion != null)
              _DiagnosticoActualizacion(servicio: widget.actualizacion!),
            ListTile(
              key: const Key('ajuste_diagnostico'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bug_report_rounded),
              title: const Text('Diagnóstico'),
              subtitle: const Text('Informe técnico para copiar y enviar'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PantallaDiagnostico(
                    clinico: widget.clinico,
                    actualizacion: widget.actualizacion,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Estado de las actualizaciones automáticas, en letra pequeña (solo aquí).
class _DiagnosticoActualizacion extends StatefulWidget {
  const _DiagnosticoActualizacion({required this.servicio});
  final ServicioActualizacion servicio;

  @override
  State<_DiagnosticoActualizacion> createState() =>
      _DiagnosticoActualizacionState();
}

class _DiagnosticoActualizacionState extends State<_DiagnosticoActualizacion>
    with WidgetsBindingObserver {
  String? _sistema;
  bool? _permiso;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _leer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Al volver de la pantalla de Android se refresca el estado del permiso.
  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed) _leer();
  }

  Future<void> _leer() async {
    final i = widget.servicio.instalador;
    try {
      final d = await i.diagnostico();
      final p = await i.permisoConcedido();
      if (mounted) {
        setState(() {
          _sistema = d;
          _permiso = p;
        });
      }
    } on Object {
      // Web o pruebas: sin diagnóstico del sistema.
    }
  }

  bool _buscando = false;

  Future<void> _buscarAhora() async {
    setState(() => _buscando = true);
    try {
      await widget.servicio.comprobar();
      await _leer();
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servicio;
    final h = s.ultimaComprobacion;
    String dos(int n) => n.toString().padLeft(2, '0');
    // UX-15: permiso sin leer = «comprobando», nunca «activas».
    final tituloPermiso = switch (_permiso) {
      null => 'Actualizaciones: comprobando el permiso…',
      false => 'Actualizaciones automáticas: falta 1 permiso',
      true => 'Actualizaciones automáticas: activas',
    };
    final estado = switch (s.fase) {
      FaseActualizacion.desactivada => 'Desactivadas en esta compilación',
      FaseActualizacion.alDia => 'Estás en la última versión publicada',
      FaseActualizacion.descargando =>
        'Descargando ${s.disponible?.version ?? ''} (${s.progreso ?? 0} %)',
      FaseActualizacion.lista =>
        '${s.disponible?.version ?? ''} lista: se instala al salir, '
            'o ahora si lo pides',
      FaseActualizacion.requiereToque =>
        '${s.disponible?.version ?? ''}: Android pide tu confirmación',
      FaseActualizacion.error => 'Hubo una incidencia; se reintenta sola',
    };
    final lineas = [
      estado,
      if (h != null)
        'Última comprobación: ${dos(h.hour)}:${dos(h.minute)}'
            '${s.ultimaPublicada == null ? '' : ' · última publicada: compilación ${s.ultimaPublicada}'}',
      if (s.ultimoError != null) s.ultimoError!,
      if (_sistema != null) _sistema!,
    ];
    final notas = s.disponible?.notas;
    return Column(
      key: const Key('panel_actualizacion'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: const Key('diagnostico_actualizacion'),
          leading: Icon(
            _permiso == false
                ? Icons.gpp_maybe_rounded
                : Icons.verified_user_rounded,
            color: _permiso == false
                ? const Color(0xFFE5384F)
                : const Color(0xFF14A05A),
          ),
          title: Text(tituloPermiso),
          subtitle: Text(
            lineas.join('\n'),
            style: const TextStyle(fontSize: 11.5),
          ),
        ),
        if (notas != null && notas.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Novedades: $notas',
              key: const Key('novedades_actualizacion'),
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('buscar_actualizacion_ahora'),
                onPressed: _buscando ? null : _buscarAhora,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(_buscando ? 'Buscando…' : 'Buscar ahora'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
              ),
              if (s.fase == FaseActualizacion.lista ||
                  s.fase == FaseActualizacion.requiereToque)
                FilledButton.icon(
                  key: const Key('instalar_actualizacion_ahora'),
                  onPressed: () async {
                    await s.actualizarAhora();
                    await _leer();
                  },
                  icon: const Icon(Icons.system_update_rounded),
                  label: const Text('Instalar ahora'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                ),
              if (_permiso == false)
                FilledButton.icon(
                  key: const Key('boton_permiso_actualizar'),
                  onPressed: () => s.instalador.pedirPermiso(),
                  icon: const Icon(Icons.security_update_good_rounded),
                  label: const Text('Permitir instalar actualizaciones'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Avatar de la cuenta (iniciales del nombre de Ajustes → General): abre
/// PERFIL NUTRICIONAL.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.nombre, required this.alPulsar});
  final String nombre;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final partes =
        nombre.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final ini = partes.isEmpty
        ? ''
        : partes.take(2).map((x) => x[0].toUpperCase()).join();
    return Semantics(
      button: true,
      label: 'Perfil de la cuenta',
      excludeSemantics: true,
      onTap: alPulsar,
      child: InkWell(
        key: const Key('boton_cuenta'),
        onTap: alPulsar,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF0E3478), Color(0xFF1252C4)],
            ),
            border: Border.all(color: neonCian, width: 2),
            boxShadow: [
              BoxShadow(color: neonCian.withValues(alpha: 0.5), blurRadius: 10),
            ],
          ),
          child: ini.isEmpty
              ? const Icon(Icons.person_rounded, color: Colors.white)
              : Text(
                  ini,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Diálogo de contraseña de copia (SEG-14): los controladores viven en el
/// estado del diálogo y se limpian y liberan al desmontarlo, nunca durante
/// la animación de cierre.
class _DialogoContrasenaCopia extends StatefulWidget {
  const _DialogoContrasenaCopia({required this.nueva, required this.validar});

  final bool nueva;
  final String? Function(String, String) validar;

  @override
  State<_DialogoContrasenaCopia> createState() =>
      _DialogoContrasenaCopiaState();
}

class _DialogoContrasenaCopiaState extends State<_DialogoContrasenaCopia> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;
  var _ver = false;

  @override
  void dispose() {
    _a.clear();
    _b.clear();
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nueva = widget.nueva;
    return AlertDialog(
      title: const Text('Contraseña de la copia'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (nueva)
              const Text(
                'Protege la copia con una contraseña de al menos 12 '
                'caracteres. Guárdala en lugar seguro: sin ella no se '
                'puede recuperar la copia.',
                style: TextStyle(fontSize: 13),
              ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('contrasena_copia'),
              controller: _a,
              obscureText: !_ver,
              autofillHints: [
                nueva ? AutofillHints.newPassword : AutofillHints.password,
              ],
              decoration: InputDecoration(
                labelText: 'Contraseña',
                suffixIcon: IconButton(
                  key: const Key('ojo_contrasena_copia'),
                  tooltip: _ver ? 'Ocultar contraseña' : 'Mostrar contraseña',
                  icon: Icon(_ver
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded),
                  onPressed: () => setState(() => _ver = !_ver),
                ),
              ),
            ),
            if (nueva) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('contrasena_copia_2'),
                controller: _b,
                obscureText: !_ver,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Repite la contraseña',
                ),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: const Key('error_contrasena'),
                  style: const TextStyle(color: Color(0xFFC62828)),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('confirmar_contrasena'),
          onPressed: () {
            final e = nueva
                ? widget.validar(_a.text, _b.text)
                : (_a.text.isEmpty ? 'Escribe la contraseña.' : null);
            if (e != null) {
              setState(() => _error = e);
            } else {
              Navigator.pop(context, _a.text);
            }
          },
          child: const Text('Aceptar'),
        ),
      ],
    );
  }
}

import 'dart:async';
import '../widgets/estado_async.dart';
import '../widgets/errores_usuario.dart';

import 'package:material_ui/material_ui.dart';

import '../../application/clinico/servicio_clinico.dart';
import '../../application/informes/servicio_informes.dart';
import '../../application/perfil/interpretacion_imc.dart';
import '../../application/perfil/repositorio_perfil.dart';
import '../../domain/alimentos/alimento.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/motor/calculadora.dart';
import '../../domain/motor/modelos.dart';
import '../../domain/motor/imc.dart';
import '../../domain/perfil/perfil.dart';
import '../tema/carpetas.dart';
import '../../application/evolucion/servicio_evolucion.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/evolucion/medicion.dart';
import '../widgets/estilo.dart';
import 'perfil_paneles.dart';
import '../widgets/panel_imc_ia.dart';
import '../widgets/resumen_clinico.dart';

/// Carpeta 1 — PERFIL NUTRICIONAL: datos, objetivos y preferencias, con
/// guardado explícito y cálculo visible mediante el motor autónomo.
class PantallaPerfil extends StatefulWidget {
  const PantallaPerfil({
    super.key,
    required this.repositorio,
    this.informes,
    this.planVigente,
    this.reloj = DateTime.now,
    this.clinico,
    this.evolucion,
    this.alAbrirEvolucion,
    this.alAbrirInformes,
    this.interpretacionImc,
  });

  final RepositorioPerfil repositorio;

  /// IMC del motor + interpretación contextual de Gemma (opcional).
  final ServicioInterpretacionImc? interpretacionImc;

  /// Mediciones (composición corporal y evolución) y accesos relacionados.
  final ServicioEvolucion? evolucion;
  final VoidCallback? alAbrirEvolucion;
  final VoidCallback? alAbrirInformes;

  /// Resumen de los informes clínicos analizados por la IA.
  final ServicioClinico? clinico;

  /// Informe nutricional completo (botón inferior de la carpeta).
  final ServicioInformes? informes;
  final Future<PlanMensual?> Function()? planVigente;
  final DateTime Function() reloj;

  @override
  State<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends State<PantallaPerfil>
    with WidgetsBindingObserver {
  static const _calc = CalculadoraNutricional();

  final _peso = TextEditingController();
  final _altura = TextEditingController();
  final _edad = TextEditingController();
  final _mlg = TextEditingController();
  final _nuevaInstruccion = TextEditingController();

  PerfilNutricional _perfil = const PerfilNutricional();
  bool _cargando = true;
  bool _cambios = false;
  int _generacionImc = 0;
  String? _errorCarga;

  /// La lectura del perfil guardado falló: NO se guarda nada (un formulario
  /// vacío sobrescribiría los datos reales) hasta que se lea bien.
  bool _cargaFallida = false;

  /// Guardado automático: cada cambio se guarda solo, sin pulsar «Guardar»
  /// (antes se perdía al cambiar de carpeta o si Android cerraba la app en
  /// segundo plano).
  Timer? _autoguardado;
  Future<void>? _guardando;
  bool _desmontado = false;
  double? _pesoRegistrado;
  double? _alturaRegistrada;
  int _pestana = 0;
  TipoInstruccion _tipoNueva = TipoInstruccion.gusto;
  bool _permanenteNueva = true;

  List<Medicion> _mediciones = const [];
  List<DocumentoClinico> _documentos = const [];

  static const _menu = [
    (Icons.person_rounded, 'DATOS GENERALES'),
    (Icons.fact_check_rounded, 'CUESTIONARIO IA'),
    (Icons.folder_rounded, 'DOCUMENTOS'),
    (Icons.track_changes_rounded, 'OBJETIVOS'),
    (Icons.restaurant_rounded, 'PREFERENCIAS'),
    (Icons.chat_bubble_outline_rounded, 'OBSERVACIONES'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cargar();
    _cargarExtra();
  }

  /// Al salir de la app (otra app delante, bloqueo, multitarea) se guarda
  /// al momento: Android puede cerrar el proceso sin avisar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.inactive ||
        estado == AppLifecycleState.hidden) {
      unawaited(_autoguardar(registrarHistorial: true));
    }
  }

  void _programarAutoguardado() {
    if (_cargaFallida || _cargando) return;
    _autoguardado?.cancel();
    _autoguardado = Timer(
      const Duration(milliseconds: 700),
      () => unawaited(_autoguardar()),
    );
  }

  /// Guarda en el dispositivo (cifrado) si hay cambios. Nunca con una carga
  /// fallida. Con [registrarHistorial] además anota peso/altura en EVOLUCIÓN
  /// (solo al salir o al pulsar Guardar, no en cada tecla).
  Future<void> _autoguardar({bool registrarHistorial = false}) async {
    _autoguardado?.cancel();
    if (_cargaFallida || _cargando) return;
    final previo = _guardando;
    if (previo != null) await previo;
    if (_cambios) {
      if (!_desmontado) _sincronizarCampos();
      final perfil = _perfil;
      final tarea = widget.repositorio.guardar(perfil);
      _guardando = tarea;
      try {
        await tarea;
        if (identical(perfil, _perfil)) {
          _cambios = false;
          if (mounted) setState(() {});
        }
      } on Object {
        // Se reintenta en el siguiente cambio; los datos siguen en pantalla.
      } finally {
        _guardando = null;
      }
    }
    if (registrarHistorial) await _registrarHistorial();
  }

  Future<void> _registrarHistorial() async {
    final peso = _perfil.pesoKg, altura = _perfil.alturaCm;
    if (peso == null ||
        (peso == _pesoRegistrado && altura == _alturaRegistrada)) return;
    if (!evaluarImc(pesoKg: peso, alturaCm: altura).calculado) return;
    try {
      await widget.evolucion?.registrarDesdePerfil(
        pesoKg: peso,
        alturaCm: altura,
        fecha: widget.reloj(),
      );
      _pesoRegistrado = peso;
      _alturaRegistrada = altura;
    } on Object {
      // El historial se completará en el siguiente guardado.
    }
  }

  Future<void> _cargarExtra() async {
    try {
      final m = await widget.evolucion?.listar() ?? const <Medicion>[];
      final d =
          await widget.clinico?.documentos() ?? const <DocumentoClinico>[];
      if (!mounted) return;
      setState(() {
        _mediciones = List.of(m)..sort((a, b) => a.fecha.compareTo(b.fecha));
        _documentos = d;
      });
    } on Exception {
      // Sin datos adicionales: los paneles muestran cómo añadirlos.
    }
  }

  Future<void> _cargar() async {
    if (mounted && !_cargando) setState(() => _cargando = true);
    try {
      final p = await widget.repositorio.cargar();
      if (!mounted) return;
      setState(() {
        _cargaFallida = false;
        _errorCarga = null;
        _perfil = p ?? const PerfilNutricional();
        _pesoRegistrado = _perfil.pesoKg;
        _alturaRegistrada = _perfil.alturaCm;
        _edad.text = _perfil.edad?.toString() ?? '';
        _altura.text = _texto(_perfil.alturaCm);
        _peso.text = _texto(_perfil.pesoKg);
        _mlg.text = _texto(_perfil.masaLibreGrasaKg);
        _cargando = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _cargaFallida = true;
        _errorCarga =
            'No se pudo leer tu perfil guardado. Tus datos NO se han borrado: '
            'pulsa «Reintentar». Mientras tanto no se guarda nada para no sobrescribirlos.';
        _cargando = false;
      });
    }
  }

  String _texto(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Al cambiar de carpeta: lo escrito se guarda (sin esperar a la pantalla).
    _autoguardado?.cancel();
    if (!_cargaFallida && !_cargando) _sincronizarCampos();
    _desmontado = true;
    unawaited(_autoguardar(registrarHistorial: true));
    _peso.dispose();
    _altura.dispose();
    _edad.dispose();
    _mlg.dispose();
    _nuevaInstruccion.dispose();
    super.dispose();
  }

  // ARQ-08: «NaN»/«Infinity» parsean como double en Dart; se rechazan
  // como texto inválido (null) para que nunca lleguen al perfil/motor.
  double? _num(TextEditingController c) {
    final n = double.tryParse(c.text.trim().replaceAll(',', '.'));
    return (n != null && n.isFinite) ? n : null;
  }

  void _modificar(PerfilNutricional nuevo) {
    setState(() {
      _perfil = nuevo;
      _cambios = true;
    });
    _programarAutoguardado();
  }

  void _sincronizarCampos() {
    _perfil = _perfil.copiar(
      edad: () => int.tryParse(_edad.text.trim()),
      alturaCm: () => _num(_altura),
      pesoKg: () => _num(_peso),
      masaLibreGrasaKg: () => _mlg.text.trim().isEmpty ? null : _num(_mlg),
    );
  }

  Future<void> _guardar() async {
    if (_cargaFallida) return;
    final mensajero = ScaffoldMessenger.of(context);
    _autoguardado?.cancel();
    final previo = _guardando;
    if (previo != null) await previo;
    if (!mounted) return;
    _sincronizarCampos();
    try {
      await widget.repositorio.guardar(_perfil);
      // El peso y la altura guardados pasan al historial (IMC de cada fecha
      // con su altura): PERFIL, EVOLUCIÓN y la portada leen la misma fuente.
      final peso = _perfil.pesoKg;
      if (peso != null &&
          evaluarImc(pesoKg: peso, alturaCm: _perfil.alturaCm).calculado) {
        await widget.evolucion?.registrarDesdePerfil(
          pesoKg: peso,
          alturaCm: _perfil.alturaCm,
          fecha: widget.reloj(),
        );
        _pesoRegistrado = peso;
        _alturaRegistrada = _perfil.alturaCm;
        final m = await widget.evolucion?.listar();
        if (m != null && mounted) {
          setState(
            () => _mediciones = List.of(m)
              ..sort((a, b) => a.fecha.compareTo(b.fecha)),
          );
        }
      }
      if (!mounted) return;
      setState(() => _cambios = false);
      _generacionImc++;
      mensajero.showSnackBar(
        const SnackBar(
          content: Text(
            'Perfil guardado cifrado en este dispositivo. '
            'Exporta una copia .nutriapp para recuperarlo si pierdes el móvil.',
          ),
        ),
      );
    } on Exception catch (e) {
      mensajero.showSnackBar(
        SnackBar(
            content:
                Text(mensajeErrorUsuario(e, 'No se pudo guardar el perfil'))),
      );
    }
  }

  bool _generandoInforme = false;

  Future<void> _descargarInforme() async {
    final informes = widget.informes;
    if (informes == null) return;
    _sincronizarCampos();
    final mensajero = ScaffoldMessenger.of(context);
    setState(() => _generandoInforme = true);
    try {
      final plan = await widget.planVigente?.call();
      await informes.compartirInformeCompleto(_perfil, plan, widget.reloj());
      mensajero.showSnackBar(
        const SnackBar(
          content: Text('Informe nutricional completo preparado.'),
        ),
      );
    } on Exception catch (e) {
      mensajero.showSnackBar(
        SnackBar(
            content:
                Text(mensajeErrorUsuario(e, 'No se pudo preparar el informe'))),
      );
    } finally {
      if (mounted) setState(() => _generandoInforme = false);
    }
  }

  /// Deslizar a izquierda/derecha cambia de pestaña.
  void _cambiarPestana(int i) {
    unawaited(_autoguardar());
    setState(() => _pestana = i);
  }

  /// Deslizar a izquierda/derecha cambia de pestaña.
  void _deslizar(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v.abs() < 300) return;
    _cambiarPestana((_pestana + (v < 0 ? 1 : -1)).clamp(0, _menu.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const EstadoCarga(mensaje: 'Cargando tu perfil…');
    }
    final error = _errorCarga;
    return Column(
      children: [
        if (error != null)
          MaterialBanner(
            content: Text(error),
            actions: [
              TextButton(
                key: const Key('reintentar_perfil'),
                onPressed: _cargar,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        Expanded(
          child: DisposicionApartado(
            claveMenu: const Key('pestanas_perfil'),
            color: Carpeta.perfil.colorOscuro,
            opciones: _menu,
            seleccion: _pestana,
            alElegir: _cambiarPestana,
            imagen: 'assets/portada/esc_perfil.jpg',
            contenido: GestureDetector(
              key: const Key('deslizar_perfil'),
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: _deslizar,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0.06, 0),
                      end: Offset.zero,
                    ).animate(a),
                    child: child,
                  ),
                ),
                child: ListView(
                  key: ValueKey(_pestana),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_pestana == 0) ..._pestanaDatos(),
                    if (_pestana == 0 && widget.clinico != null) ...[
                      const SizedBox(height: 6),
                      _resumenClinico(widget.clinico!),
                    ],
                    if (_pestana == 1) ..._pestanaCuestionario(),
                    if (_pestana == 2) _panelDocumentos(),
                    if (_pestana == 3) ..._pestanaObjetivos(),
                    if (_pestana == 4) ..._pestanaAlergias(),
                    if (_pestana == 5) ..._pestanaPreferencias(),
                  ],
                ),
              ),
            ),
          ),
        ),
        _barraGuardar(),
      ],
    );
  }

  Widget _barraGuardar() {
    final c = Carpeta.perfil;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: decoracionCristal(c.colorOscuro, radio: 18),
      child: Row(
        children: [
          Icon(
            _cambios ? Icons.edit_note_rounded : Icons.phone_android_rounded,
            color: _cambios ? const Color(0xFFE2780B) : const Color(0xFF1E9E1A),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _cargaFallida
                  ? 'Sin guardar: perfil no leído'
                  : _cambios
                      ? 'Guardando cambios…'
                      : 'Guardado en este dispositivo',
              key: const Key('estado_guardado'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: _cambios ? const Color(0xFF8A4A00) : c.colorOscuro,
              ),
            ),
          ),
          if (widget.informes != null) ...[
            IconButton.filledTonal(
              key: const Key('boton_informe_completo'),
              tooltip: 'Descargar informe nutricional completo (PDF)',
              onPressed: _generandoInforme ? null : _descargarInforme,
              icon: _generandoInforme
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded),
            ),
            const SizedBox(width: 6),
          ],
          FilledButton.icon(
            key: const Key('boton_guardar'),
            onPressed: _cargaFallida ? null : _guardar,
            icon: const Icon(Icons.save_rounded),
            label: const Text('Guardar'),
            style: FilledButton.styleFrom(backgroundColor: c.colorOscuro),
          ),
        ],
      ),
    );
  }

  static Future<(PerfilClinico, (String, DateTime)?)> _datosClinicos(
    ServicioClinico s,
  ) async =>
      (await s.perfil(), await s.narrativa());

  /// Se lee una vez (antes se releía en cada reconstrucción de la pantalla).
  Future<(PerfilClinico, (String, DateTime)?)>? _clinicoFuturo;

  Widget _resumenClinico(
    ServicioClinico s,
  ) =>
      FutureBuilder<(PerfilClinico, (String, DateTime)?)>(
        future: _clinicoFuturo ??= _datosClinicos(s),
        builder: (context, snap) {
          final d = snap.data;
          if (d == null) return const SizedBox.shrink();
          final (pc, n) = d;
          return Column(
            key: const Key('perfil_resumen_clinico'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  '🧬 RESUMEN DE TUS INFORMES CLÍNICOS',
                  style: TextStyle(
                      fontWeight: FontWeight.w900, letterSpacing: 1.0),
                ),
              ),
              if (pc.resultados.isEmpty &&
                  pc.ajustes.isEmpty &&
                  pc.diagnosticos.isEmpty)
                const ResumenClinicoVacio(
                  mensaje:
                      'Adjunta tus analíticas e informes en INFORMES CLÍNICOS: '
                      'la IA los analizará y verás aquí tu resumen, que también '
                      'personaliza tu dieta.',
                )
              else
                ResumenClinicoVisual(perfil: pc, narrativa: n, compacto: true),
            ],
          );
        },
      );

  // ---------- Pestaña DATOS ----------
  List<Widget> _pestanaDatos() {
    final c = Carpeta.perfil;
    final ultima = _mediciones.isEmpty ? null : _mediciones.last;
    // IMC canónico: solo peso y altura (OMS), recalculado al teclear.
    final evalImc = evaluarImc(
      pesoKg: _perfil.pesoKg,
      alturaCm: _perfil.alturaCm,
    );
    final imc = evalImc.resultado?.valor;
    final cat = evalImc.resultado?.categoria;
    final colorImc = switch (cat) {
      CategoriaImc.normopeso => const Color(0xFF1E9E1A),
      CategoriaImc.sobrepeso => const Color(0xFFE2780B),
      CategoriaImc.obesidad => const Color(0xFFD62B3B),
      CategoriaImc.bajoPeso => const Color(0xFF1252C4),
      null => Colors.blueGrey,
    };
    String n(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
    return [
      PanelConfort(
        titulo: 'Datos personales y corporales',
        icono: Icons.badge_rounded,
        color: c.colorOscuro,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Como el diseño: cuatro datos por fila en tableta, dos en el móvil.
            RejillaFichas(
              children: [
                _campo(_edad, 'Edad', 'años', const Key('campo_edad')),
                DropdownButtonFormField<Sexo>(
                  key: const Key('campo_sexo'),
                  isExpanded: true,
                  initialValue: _perfil.sexo,
                  decoration: const InputDecoration(labelText: 'Sexo'),
                  items: const [
                    DropdownMenuItem(value: Sexo.hombre, child: Text('Hombre')),
                    DropdownMenuItem(value: Sexo.mujer, child: Text('Mujer')),
                  ],
                  onChanged: (v) => _modificar(_perfil.copiar(sexo: () => v)),
                ),
                _campo(_altura, 'Altura', 'cm', const Key('campo_altura')),
                _campo(_peso, 'Peso', 'kg', const Key('campo_peso')),
              ],
            ),
            const SizedBox(height: 10),
            _campo(
              _mlg,
              'Masa libre de grasa (opcional)',
              'kg',
              const Key('campo_mlg'),
            ),
            const SizedBox(height: 12),
            RejillaFichas(
              children: [
                FichaDato(
                  icono: Icons.speed_rounded,
                  etiqueta: 'IMC',
                  valor: imc == null ? FichaDato.sinDatos : n(imc),
                  color: c.colorOscuro,
                  estado: cat?.etiqueta ?? evalImc.motivo,
                  colorEstado: colorImc,
                ),
                FichaDato(
                  icono: Icons.water_drop_rounded,
                  etiqueta: 'Grasa corporal',
                  valor: ultima?.grasaPct == null
                      ? FichaDato.sinDatos
                      : '${n(ultima!.grasaPct!)} %',
                  alCompletar: widget.alAbrirEvolucion,
                  color: const Color(0xFFE2A20B),
                ),
                FichaDato(
                  icono: Icons.fitness_center_rounded,
                  etiqueta: 'Masa muscular',
                  valor: ultima?.masaMuscularKg == null
                      ? FichaDato.sinDatos
                      : '${n(ultima!.masaMuscularKg!)} kg',
                  alCompletar: widget.alAbrirEvolucion,
                  color: const Color(0xFF1E9E1A),
                ),
                FichaDato(
                  icono: Icons.monitor_heart_rounded,
                  etiqueta: 'Grasa visceral',
                  valor: ultima?.grasaVisceral == null
                      ? FichaDato.sinDatos
                      : '${ultima!.grasaVisceral}',
                  alCompletar: widget.alAbrirEvolucion,
                  color: const Color(0xFFD9542B),
                  estado: ultima?.grasaVisceral == null
                      ? null
                      : categoriaVisceral(ultima!.grasaVisceral!),
                  colorEstado: (ultima?.grasaVisceral ?? 0) <= 12
                      ? const Color(0xFF1E9E1A)
                      : const Color(0xFFD62B3B),
                ),
              ],
            ),
            if (ultima == null || ultima.grasaPct == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Grasa, masa muscular y grasa visceral salen de tus mediciones (báscula de bioimpedancia): añádelas en Evolución.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF28536A)),
                ),
              ),
          ],
        ),
      ),
      if (widget.interpretacionImc != null)
        PanelImcIa(
          key: ValueKey('imc_$_generacionImc'),
          servicio: widget.interpretacionImc!,
          color: c.colorOscuro,
        ),
      LayoutBuilder(
        builder: (context, r) {
          final comp = PanelComposicion(medicion: ultima, color: c.colorOscuro);
          final evo = PanelEvolucionMini(
            mediciones: _mediciones,
            color: Carpeta.evolucion.colorOscuro,
            alAbrir: widget.alAbrirEvolucion,
          );
          if (r.maxWidth < 620) return Column(children: [comp, evo]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: comp),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: evo),
            ],
          );
        },
      ),
      PanelConfort(
        titulo: 'Cuestionario inteligente (IA)',
        subtitulo: 'Completa tu perfil para una dieta totalmente personalizada',
        icono: Icons.memory_rounded,
        color: c.colorOscuro,
        child: AccesosCuestionario(
          color: c.colorOscuro,
          alElegir: _cambiarPestana,
        ),
      ),
      _panelDocumentos(),
      PanelConfort(
        titulo: 'Observaciones adicionales',
        icono: Icons.edit_note_rounded,
        color: c.colorOscuro,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final i in _perfil.instrucciones.take(3))
              Text('• ${i.texto}', style: const TextStyle(fontSize: 13)),
            TextField(
              key: const Key('campo_observacion_rapida'),
              controller: _nuevaInstruccion,
              decoration: InputDecoration(
                hintText: 'Ej.: No me gustan las alcachofas, evitar leche…',
                suffixIcon: IconButton(
                  tooltip: 'Añadir observación',
                  icon: const Icon(Icons.add_circle_rounded),
                  onPressed: _anadirInstruccion,
                ),
              ),
              onSubmitted: (_) => _anadirInstruccion(),
            ),
          ],
        ),
      ),
      _resultados(),
    ];
  }

  Widget _panelDocumentos() => PanelDocumentos(
        documentos: _documentos,
        color: Carpeta.informes.colorOscuro,
        alAnadir: widget.alAbrirInformes,
      );

  // ---------- Pestaña CUESTIONARIO IA ----------
  List<Widget> _pestanaCuestionario() => [
        _tarjeta(
          titulo: 'DEPORTE Y ACTIVIDAD FÍSICA',
          hijos: [
            DropdownButtonFormField<NivelActividad>(
              key: const Key('campo_actividad'),
              initialValue: _perfil.actividad,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Actividad física diaria',
              ),
              items: [
                for (final a in NivelActividad.values)
                  DropdownMenuItem(value: a, child: Text(a.etiqueta)),
              ],
              onChanged: (v) {
                if (v != null) _modificar(_perfil.copiar(actividad: v));
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        _tarjeta(
          titulo: 'TIPO DE ENTRENAMIENTO',
          hijos: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in TipoEntrenamiento.values)
                  ChoiceChip(
                    key: Key('entreno_${t.name}'),
                    label: Text(t.etiqueta),
                    selected: _perfil.tipoEntrenamiento == t,
                    onSelected: (_) =>
                        _modificar(_perfil.copiar(tipoEntrenamiento: () => t)),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _tarjeta(
          titulo: 'FRECUENCIA Y HÁBITOS',
          hijos: [
            Text('Entrenamiento: ${_perfil.sesionesSemana} sesiones/semana'),
            Slider(
              key: const Key('sesiones_semana'),
              value: _perfil.sesionesSemana.toDouble(),
              min: 0,
              max: 14,
              divisions: 14,
              label: '${_perfil.sesionesSemana}',
              onChanged: (v) =>
                  _modificar(_perfil.copiar(sesionesSemana: v.round())),
            ),
            const Text('Número de comidas al día'),
            const SizedBox(height: 6),
            SegmentedButton<int>(
              key: const Key('numero_comidas'),
              segments: const [
                ButtonSegment(value: 3, label: Text('3')),
                ButtonSegment(value: 4, label: Text('4')),
                ButtonSegment(value: 5, label: Text('5')),
              ],
              selected: {_perfil.numeroComidas},
              showSelectedIcon: false,
              onSelectionChanged: (s) =>
                  _modificar(_perfil.copiar(numeroComidas: s.first)),
            ),
            SwitchListTile(
              key: const Key('turnos_rotatorios'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Trabajo a turnos rotatorios'),
              value: _perfil.turnosRotatorios,
              onChanged: (v) => _modificar(_perfil.copiar(turnosRotatorios: v)),
            ),
            SwitchListTile(
              key: const Key('interes_ayuno'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Interés en ayuno intermitente'),
              subtitle: const Text(
                'Opcional. Se evaluará su seguridad; nunca se impone.',
              ),
              value: _perfil.interesAyuno,
              onChanged: (v) => _modificar(_perfil.copiar(interesAyuno: v)),
            ),
          ],
        ),
      ];

  static const _iconosCampo = {
    'Edad': Icons.calendar_month_rounded,
    'Altura': Icons.straighten_rounded,
    'Peso': Icons.monitor_weight_rounded,
  };

  Widget _campo(
    TextEditingController c,
    String etiqueta,
    String unidad,
    Key clave,
  ) {
    return TextField(
      key: clave,
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        color: Color(0xFF092A43),
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        suffixText: unidad,
        isDense: true,
        prefixIcon: Icon(
          _iconosCampo[etiqueta] ?? Icons.tune_rounded,
          color: Carpeta.perfil.colorOscuro,
          size: 20,
        ),
      ),
      onChanged: (_) {
        setState(() {
          _sincronizarCampos();
          _cambios = true;
        });
        _programarAutoguardado();
      },
    );
  }

  Widget _resultados() {
    final datos = _perfil.datosCorporales;
    if (datos == null) {
      return _tarjeta(
        titulo: 'RESULTADOS',
        hijos: const [
          Text(
            'Introduce edad, sexo, altura y peso para calcular.',
            key: Key('aviso_faltan_datos'),
          ),
        ],
      );
    }
    final tmb = _calc.calcularTmb(datos);
    final valor = tmb.valor;
    if (!tmb.esValido || valor == null) {
      return _tarjeta(
        titulo: 'RESULTADOS',
        hijos: [
          for (final e in tmb.errores)
            Text(
              '• ${e.mensaje}',
              style: const TextStyle(color: Color(0xFF9E1F4B)),
            ),
        ],
      );
    }
    final imc = evaluarImc(
          pesoKg: datos.pesoKg,
          alturaCm: datos.alturaCm,
        ).resultado?.valor ??
        _calc.imc(datos.pesoKg, datos.alturaCm);
    final gastoTotal = _calc.gastoEnergeticoTotal(
      valor.kcal,
      _perfil.actividad,
    );
    return _tarjeta(
      titulo: 'RESULTADOS',
      hijos: [
        _fila(
          'IMC',
          '${imc.toStringAsFixed(1)} · ${_calc.categoriaImc(imc).etiqueta}',
          const Key('resultado_imc'),
        ),
        _fila(
          'Metabolismo basal',
          '${valor.kcal.round()} kcal',
          const Key('resultado_tmb'),
        ),
        _fila(
          'Gasto energético total',
          '${gastoTotal.round()} kcal',
          const Key('resultado_get'),
        ),
        const SizedBox(height: 8),
        Text(
          'Método: ${valor.metodo.nombre}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        for (final s in valor.supuestos)
          Text(
            '• $s',
            style: const TextStyle(
              fontSize: 12,
              color: ColoresApp.textoSecundario,
            ),
          ),
      ],
    );
  }

  // ---------- Pestaña OBJETIVOS ----------
  List<Widget> _pestanaObjetivos() => [
        _tarjeta(
          titulo: 'OBJETIVO',
          hijos: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in Objetivo.values)
                  ChoiceChip(
                    key: Key('objetivo_${o.name}'),
                    label: Text(o.etiqueta),
                    selected: _perfil.objetivo == o,
                    onSelected: (_) =>
                        _modificar(_perfil.copiar(objetivo: () => o)),
                  ),
              ],
            ),
          ],
        ),
      ];

  // ---------- Pestaña PREFERENCIAS ----------
  List<Widget> _pestanaPreferencias() => [
        _tarjeta(
          titulo: 'OBSERVACIONES E INSTRUCCIONES PERSONALES',
          hijos: [
            if (_perfil.instrucciones.isEmpty)
              const Text(
                'Aún no hay instrucciones.',
                key: Key('sin_instrucciones'),
              ),
            for (final i in _perfil.instrucciones)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(i.texto),
                  subtitle: Text(
                    '${i.tipo.etiqueta} · ${i.permanente ? 'Permanente' : 'Temporal'}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Eliminar instrucción',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _confirmarEliminar(i),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('campo_instruccion'),
              controller: _nuevaInstruccion,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Nueva instrucción',
                hintText: 'Ej.: «No me gustan las alcachofas»',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<TipoInstruccion>(
              key: const Key('tipo_instruccion'),
              initialValue: _tipoNueva,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tipo'),
              items: [
                for (final t in TipoInstruccion.values)
                  DropdownMenuItem(value: t, child: Text(t.etiqueta)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _tipoNueva = v);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Permanente'),
              subtitle: const Text('Desactívalo si es temporal'),
              value: _permanenteNueva,
              onChanged: (v) => setState(() => _permanenteNueva = v),
            ),
            FilledButton.tonalIcon(
              key: const Key('boton_anadir_instruccion'),
              onPressed: _anadirInstruccion,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Añadir instrucción'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Las alergias confirmadas se respetarán siempre como restricción estricta.',
              style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario),
            ),
          ],
        ),
      ];

  // ---------- Pestaña ALERGIAS ----------
  List<Widget> _pestanaAlergias() => [
        _tarjeta(
          titulo: 'ALERGIAS CONFIRMADAS',
          hijos: [
            const Text(
              'Restricción estricta: estos alérgenos nunca aparecerán en tus planes.',
              style:
                  TextStyle(fontSize: 12.5, color: ColoresApp.textoSecundario),
            ),
            const SizedBox(height: 8),
            _selectorAlergenos(
              prefijo: 'alergia',
              seleccion: _perfil.alergias,
              alCambiar: (s) => _modificar(_perfil.copiar(alergias: s)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _tarjeta(
          titulo: 'INTOLERANCIAS DIAGNOSTICADAS',
          hijos: [
            const Text(
              'También se excluyen del plan. Por ejemplo, la intolerancia a la lactosa se marca en «Leche».',
              style:
                  TextStyle(fontSize: 12.5, color: ColoresApp.textoSecundario),
            ),
            const SizedBox(height: 8),
            _selectorAlergenos(
              prefijo: 'intolerancia',
              seleccion: _perfil.intolerancias,
              alCambiar: (s) => _modificar(_perfil.copiar(intolerancias: s)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Los 14 alérgenos de declaración obligatoria en la UE. Revisa siempre la etiqueta de cada producto: '
          'un plan no garantiza la ausencia de trazas.',
          style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario),
        ),
      ];

  Widget _selectorAlergenos({
    required String prefijo,
    required Set<Alergeno> seleccion,
    required ValueChanged<Set<Alergeno>> alCambiar,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in Alergeno.values)
          FilterChip(
            key: Key('${prefijo}_${a.name}'),
            label: Text(a.etiqueta),
            selected: seleccion.contains(a),
            onSelected: (marcado) => alCambiar(
              marcado ? {...seleccion, a} : ({...seleccion}..remove(a)),
            ),
          ),
      ],
    );
  }

  void _anadirInstruccion() {
    final texto = _nuevaInstruccion.text.trim();
    if (texto.isEmpty) return;
    final nueva = InstruccionPersonal(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      texto: texto,
      tipo: _tipoNueva,
      permanente: _permanenteNueva,
    );
    _nuevaInstruccion.clear();
    _modificar(
      _perfil.copiar(instrucciones: [..._perfil.instrucciones, nueva]),
    );
  }

  Future<void> _confirmarEliminar(InstruccionPersonal i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar instrucción?'),
        content: Text('«${i.texto}»'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _modificar(
        _perfil.copiar(
          instrucciones: [
            for (final x in _perfil.instrucciones)
              if (x.id != i.id) x,
          ],
        ),
      );
    }
  }

  // ---------- Utilidades de interfaz ----------
  Widget _tarjeta({required String titulo, required List<Widget> hijos}) {
    return PanelConfort(
      titulo: titulo,
      icono: Icons.tune_rounded,
      color: Carpeta.perfil.colorOscuro,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: hijos,
      ),
    );
  }

  Widget _fila(String etiqueta, String valor, Key clave) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(etiqueta)),
          Text(
            valor,
            key: clave,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: Carpeta.perfil.colorOscuro,
            ),
          ),
        ],
      ),
    );
  }
}

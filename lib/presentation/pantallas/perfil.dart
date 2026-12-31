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
import '../../application/cache_futuro.dart';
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
    this.visible = true,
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

  /// ARQ-35: estado conservado; al volver solo se recarga si la
  /// carga inicial falló (nunca se pisa lo tecleado sin guardar).
  final bool visible;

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

  /// ARQ-30: campos con texto inválido (no sobrescriben el valor
  /// guardado) y error del autoguardado, visibles en la barra.
  final Map<String, String> _erroresCampo = {};
  String? _errorGuardado;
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
    unawaited(_cargar());
    unawaited(_cargarExtra());
  }

  @override
  void didUpdateWidget(PantallaPerfil old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible && _cargaFallida) {
      unawaited(_cargar());
      unawaited(_cargarExtra());
    }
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
        _errorGuardado = null;
        if (identical(perfil, _perfil)) {
          _cambios = false;
          if (mounted) setState(() {});
        }
      } on Object catch (e) {
        // ARQ-30: el fallo de autoguardado se ve; la barra ya no
        // dice «Guardado» si no se guardó. Se reintenta al cambiar.
        _errorGuardado = mensajeErrorUsuario(e, 'No se pudo guardar el perfil');
        if (mounted) setState(() {});
      } finally {
        _guardando = null;
      }
    }
    if (registrarHistorial) await _registrarHistorial();
  }

  Future<void> _registrarHistorial() async {
    final peso = _perfil.pesoKg, altura = _perfil.alturaCm;
    if (peso == null ||
        (peso == _pesoRegistrado && altura == _alturaRegistrada)) {
      return;
    }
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
    } on Object {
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
        _edad.text = _perfil.edadEn(widget.reloj())?.toString() ?? '';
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

  /// ARQ-30: un texto inválido («8a», fuera de rango) NO sobrescribe
  /// el valor guardado con null: se conserva el anterior y el campo
  /// muestra el error. Vaciar edad/altura/peso tampoco borra (antes
  /// borrar un dígito persistía null); la MLG opcional sí se puede
  /// vaciar. Con fecha de nacimiento, la edad es derivada (ARQ-17)
  /// y el campo edad solo la muestra.
  void _sincronizarCampos() {
    _erroresCampo.clear();
    int? edad = _perfil.edad;
    if (_perfil.fechaNacimiento != null) {
      edad = _perfil.edadEn(widget.reloj());
    } else if (_edad.text.trim().isNotEmpty) {
      final v = int.tryParse(_edad.text.trim());
      if (v == null || v < 1 || v > 120) {
        _erroresCampo['edad'] = 'Edad entre 1 y 120 años';
      } else {
        edad = v;
      }
    }
    double? campo(
      String clave,
      TextEditingController c,
      double? anterior,
      double min,
      double max,
      String mensaje, {
      bool vaciable = false,
    }) {
      if (c.text.trim().isEmpty) return vaciable ? null : anterior;
      final v = _num(c);
      if (v == null || v < min || v > max) {
        _erroresCampo[clave] = mensaje;
        return anterior;
      }
      return v;
    }

    _perfil = _perfil.copiar(
      edad: () => edad,
      alturaCm: () => campo(
        'altura',
        _altura,
        _perfil.alturaCm,
        50,
        250,
        'Altura entre 50 y 250 cm',
      ),
      pesoKg: () => campo(
        'peso',
        _peso,
        _perfil.pesoKg,
        20,
        400,
        'Peso entre 20 y 400 kg',
      ),
      masaLibreGrasaKg: () => campo(
        'mlg',
        _mlg,
        _perfil.masaLibreGrasaKg,
        10,
        250,
        'Masa libre de grasa entre 10 y 250 kg',
        vaciable: true,
      ),
    );
  }

  /// ARQ-17: elegir fecha de nacimiento fija la edad derivada.
  Future<void> _elegirFechaNacimiento() async {
    final hoy = widget.reloj();
    final elegida = await showDatePicker(
      context: context,
      initialDate: _perfil.fechaNacimiento ?? DateTime(hoy.year - 40),
      firstDate: DateTime(hoy.year - 120),
      lastDate: hoy,
      helpText: 'Fecha de nacimiento',
    );
    if (elegida == null || !mounted) return;
    final nuevo = _perfil.copiar(
      fechaNacimiento: () => elegida,
      edad: () => _perfil.copiar(fechaNacimiento: () => elegida).edadEn(hoy),
    );
    _edad.text = nuevo.edad?.toString() ?? '';
    _modificar(nuevo);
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
      // Guardar basta: sin aviso de éxito (interfaz limpia).
    } on Object catch (e) {
      // ARQ-29: también Error (StateError/TypeError), no solo Exception.
      // UX2-10: error accionable con reintento y tiempo para leerlo.
      mensajero.showSnackBar(
        SnackBar(
          content: Text(mensajeErrorUsuario(e, 'No se pudo guardar el perfil')),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(label: 'Reintentar', onPressed: _guardar),
        ),
      );
    }
  }

  bool _generandoInforme = false;

  Future<void> _descargarInforme() async {
    final informes = widget.informes;
    if (informes == null) return;
    // RA-52: el informe se genera desde el perfil GUARDADO; primero
    // se guarda lo escrito y si falla no se comparte un borrador.
    await _autoguardar();
    if (!mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    if (_errorGuardado != null || _cargaFallida) {
      mensajero.showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo guardar el perfil; el informe no se ha generado.',
          ),
        ),
      );
      return;
    }
    setState(() => _generandoInforme = true);
    try {
      final plan = await widget.planVigente?.call();
      await informes.compartirInformeCompleto(_perfil, plan, widget.reloj());
      mensajero.showSnackBar(
        const SnackBar(
          content: Text('Informe nutricional completo preparado.'),
        ),
      );
    } on Object catch (e) {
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
    // Solo estados accionables ocupan texto: guardar (automático o con
    // el botón) no se anuncia ni reserva espacio.
    final aviso = _cargaFallida
        ? 'Sin guardar: perfil no leído'
        : _errorGuardado != null
            ? 'No se pudo guardar: reintenta'
            : _erroresCampo.isNotEmpty
                ? 'Revisa los campos marcados'
                : null;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: decoracionCristal(c.colorOscuro, radio: 18),
      child: Row(
        children: [
          if (aviso != null) ...[
            const Icon(Icons.error_outline_rounded, color: Color(0xFFE2580B)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                aviso,
                key: const Key('estado_guardado'),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: c.colorOscuro,
                ),
              ),
            ),
          ] else
            const Spacer(),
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

  /// Se lee una vez; si falla no queda cacheado (ARQ-33).
  final _clinicoFuturo = CacheFuturo<(PerfilClinico, (String, DateTime)?)>();

  Widget _resumenClinico(
    ServicioClinico s,
  ) =>
      FutureBuilder<(PerfilClinico, (String, DateTime)?)>(
        future: _clinicoFuturo.obtener('clinico', () => _datosClinicos(s)),
        builder: (context, snap) {
          // UX2-03: error/carga no se disfrazan de «sin informes».
          if (snap.hasError) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No se pudo cargar el resumen de tus informes.',
                key: Key('error_resumen_clinico_perfil'),
              ),
            );
          }
          final d = snap.data;
          if (d == null) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Cargando el resumen de tus informes…'),
            );
          }
          final (pc, n) = d;
          return Column(
            key: const Key('perfil_resumen_clinico'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'RESUMEN DE TUS INFORMES CLÍNICOS',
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
                _campo(_edad, 'Edad', 'años', const Key('campo_edad'),
                    errorClave: 'edad'),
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
                _campo(_altura, 'Altura', 'cm', const Key('campo_altura'),
                    errorClave: 'altura'),
                _campo(_peso, 'Peso', 'kg', const Key('campo_peso'),
                    errorClave: 'peso'),
              ],
            ),
            const SizedBox(height: 10),
            // ARQ-17: fecha de nacimiento; la edad se deriva y
            // envejece sola (TMB y referencias EFSA al día).
            ListTile(
              key: const Key('campo_fecha_nacimiento'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_rounded),
              title: const Text('Fecha de nacimiento'),
              subtitle: Text(
                _perfil.fechaNacimiento == null
                    ? 'Sin indicar: se usa la edad escrita, que no envejece sola'
                    : '${_perfil.fechaNacimiento!.day.toString().padLeft(2, '0')}/'
                        '${_perfil.fechaNacimiento!.month.toString().padLeft(2, '0')}/'
                        '${_perfil.fechaNacimiento!.year} · '
                        '${_perfil.edadEn(widget.reloj())} años',
              ),
              trailing: const Icon(Icons.edit_calendar_rounded),
              onTap: _elegirFechaNacimiento,
            ),
            _campo(
              _mlg,
              'Masa libre de grasa (opcional)',
              'kg',
              const Key('campo_mlg'),
              errorClave: 'mlg',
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
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Grasa, masa muscular y grasa visceral salen de tus mediciones (báscula de bioimpedancia): añádelas en Evolución.',
                  style: TextStyle(
                      fontSize: 11.5, color: colorTextoPanelSecundario),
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
              value: _perfil.sesionesSemana.clamp(0, 14).toDouble(),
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
              selected: {_perfil.numeroComidas.clamp(3, 5)},
              showSelectedIcon: false,
              onSelectionChanged: (s) =>
                  _modificar(_perfil.copiar(numeroComidas: s.first)),
            ),
            // ARQ-16: incoherencia actividad/sesiones visible aquí,
            // no solo en el plan generado.
            if (CalculadoraNutricional.nivelPorSesiones(
                          _perfil.sesionesSemana,
                        ).index -
                        _perfil.actividad.index >=
                    2 ||
                _perfil.actividad.index -
                        CalculadoraNutricional.nivelPorSesiones(
                          _perfil.sesionesSemana,
                        ).index >=
                    2)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Tu actividad declarada y tus sesiones/semana no '
                  'coinciden: el gasto se calculará con un factor '
                  'medio reconciliado. Revisa ambos datos.',
                  key: Key('aviso_actividad_sesiones'),
                  style: TextStyle(fontSize: 12, color: Color(0xFFB45F00)),
                ),
              ),
            const Text(
              'Los turnos y el ayuno no cambian las calorías objetivo: '
              'cambian horarios y ventana de comidas.',
              style: TextStyle(fontSize: 12),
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
            // RA-10: cribado embarazo/lactancia. Con alguno activo no
            // se aplica déficit calórico ni ayuno.
            SwitchListTile(
              key: const Key('embarazo'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Embarazo'),
              subtitle: const Text(
                'Sin déficit calórico ni ayuno; supervisión profesional.',
              ),
              value: _perfil.embarazo,
              onChanged: (v) => _modificar(_perfil.copiar(embarazo: v)),
            ),
            SwitchListTile(
              key: const Key('lactancia'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Lactancia'),
              subtitle: const Text(
                'Sin déficit calórico ni ayuno; supervisión profesional.',
              ),
              value: _perfil.lactancia,
              onChanged: (v) => _modificar(_perfil.copiar(lactancia: v)),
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
    Key clave, {
    String? errorClave,
  }) {
    return TextField(
      key: clave,
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: TextStyle(
        fontWeight: FontWeight.w800,
        color: colorTextoPanel,
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        suffixText: unidad,
        isDense: true,
        // ARQ-30: error visible; el valor guardado no se sobrescribe.
        errorText: errorClave == null ? null : _erroresCampo[errorClave],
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
              style: TextStyle(color: acentoTexto(const Color(0xFF9E1F4B))),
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
          '${imc.toStringAsFixed(1).replaceAll('.', ',')} · ${_calc.categoriaImc(imc).etiqueta}',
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
            style: TextStyle(
              fontSize: 12,
              color: colorTextoPanelSecundario,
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
            Text(
              'Las alergias confirmadas se respetarán siempre como restricción estricta.',
              style: TextStyle(fontSize: 12, color: colorTextoPanelSecundario),
            ),
          ],
        ),
      ];

  // ---------- Pestaña ALERGIAS ----------
  List<Widget> _pestanaAlergias() => [
        _tarjeta(
          titulo: 'ALERGIAS CONFIRMADAS',
          hijos: [
            Text(
              'Restricción estricta: estos alérgenos nunca aparecerán en tus planes.',
              style:
                  TextStyle(fontSize: 12.5, color: colorTextoPanelSecundario),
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
            Text(
              'También se excluyen del plan. Por ejemplo, la intolerancia a la lactosa se marca en «Leche».',
              style:
                  TextStyle(fontSize: 12.5, color: colorTextoPanelSecundario),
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
        Text(
          'Los 14 alérgenos de declaración obligatoria en la UE. Revisa siempre la etiqueta de cada producto: '
          'un plan no garantiza la ausencia de trazas.',
          style: TextStyle(fontSize: 12, color: colorTextoPanelSecundario),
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

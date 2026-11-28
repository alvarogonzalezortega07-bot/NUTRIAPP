import 'package:material_ui/material_ui.dart';

import '../../application/clinico/servicio_clinico.dart';
import '../../application/informes/servicio_informes.dart';
import '../../application/evolucion/servicio_evolucion.dart';
import '../../application/perfil/repositorio_perfil.dart';
import '../../domain/alimentos/alimento.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/motor/calculadora.dart';
import '../../domain/motor/modelos.dart';
import '../../domain/perfil/perfil.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/resumen_clinico.dart';
import '../widgets/icono_carpeta.dart';
import '../widgets/superficies.dart';
import 'evolucion.dart';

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
    this.alAbrir,
  });

  final RepositorioPerfil repositorio;
  final ServicioEvolucion? evolucion;
  final ValueChanged<Carpeta>? alAbrir;

  /// Resumen de los informes clínicos analizados por la IA.
  final ServicioClinico? clinico;

  /// Informe nutricional completo (botón inferior de la carpeta).
  final ServicioInformes? informes;
  final Future<PlanMensual?> Function()? planVigente;
  final DateTime Function() reloj;

  @override
  State<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends State<PantallaPerfil> {
  late final _mediciones = widget.evolucion?.listar();
  static const _calc = CalculadoraNutricional();

  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _deporte = TextEditingController();
  final _peso = TextEditingController();
  final _altura = TextEditingController();
  final _edad = TextEditingController();
  final _mlg = TextEditingController();
  final _nuevaInstruccion = TextEditingController();

  PerfilNutricional _perfil = const PerfilNutricional();
  bool _cargando = true;
  bool _cambios = false;
  String? _errorCarga;
  int _pestana = 0;
  TipoInstruccion _tipoNueva = TipoInstruccion.gusto;
  bool _permanenteNueva = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final p = await widget.repositorio.cargar();
      if (!mounted) return;
      setState(() {
        _perfil = p ?? const PerfilNutricional();
        _nombre.text = _perfil.nombre;
        _correo.text = _perfil.correoContacto;
        _deporte.text = _perfil.deporte;
        _edad.text = _perfil.edad?.toString() ?? '';
        _altura.text = _texto(_perfil.alturaCm);
        _peso.text = _texto(_perfil.pesoKg);
        _mlg.text = _texto(_perfil.masaLibreGrasaKg);
        _cargando = false;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarga = 'No se pudo leer el perfil guardado: $e';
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
    _nombre.dispose();
    _correo.dispose();
    _deporte.dispose();
    _peso.dispose();
    _altura.dispose();
    _edad.dispose();
    _mlg.dispose();
    _nuevaInstruccion.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _modificar(PerfilNutricional nuevo) => setState(() {
        _perfil = nuevo;
        _cambios = true;
      });

  void _sincronizarCampos() {
    _perfil = _perfil.copiar(
      nombre: _nombre.text.trim(),
      correoContacto: _correo.text.trim(),
      deporte: _deporte.text.trim(),
      edad: () => int.tryParse(_edad.text.trim()),
      alturaCm: () => _num(_altura),
      pesoKg: () => _num(_peso),
      masaLibreGrasaKg: () => _mlg.text.trim().isEmpty ? null : _num(_mlg),
    );
  }

  Future<void> _guardar() async {
    _sincronizarCampos();
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await widget.repositorio.guardar(_perfil);
      if (!mounted) return;
      setState(() => _cambios = false);
      mensajero.showSnackBar(
          const SnackBar(content: Text('Perfil guardado de forma cifrada.')));
    } on Exception catch (e) {
      mensajero.showSnackBar(
          SnackBar(content: Text('No se pudo guardar el perfil: $e')));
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
      mensajero.showSnackBar(const SnackBar(
          content: Text('Informe nutricional completo preparado.')));
    } on Exception catch (e) {
      mensajero.showSnackBar(
          SnackBar(content: Text('No se pudo preparar el informe: $e')));
    } finally {
      if (mounted) setState(() => _generandoInforme = false);
    }
  }

  /// Deslizar a izquierda/derecha cambia de pestaña.
  void _deslizar(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v.abs() < 300) return;
    setState(() => _pestana = (_pestana + (v < 0 ? 1 : -1)).clamp(0, 3));
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = _errorCarga;
    return FondoNutriapp(
      child: LayoutBuilder(builder: (context, limites) {
        final amplia = limites.maxWidth >= 700;
        final contenido = _contenidoPerfil(amplia);
        return Column(
          children: [
            if (error != null)
              MaterialBanner(
                content: Text(error),
                actions: [
                  TextButton(
                    onPressed: () => setState(() => _errorCarga = null),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
            if (!amplia) _navegacionPerfil(false),
            Expanded(
              child: amplia
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: 204, child: _navegacionPerfil(true)),
                        Expanded(child: contenido),
                      ],
                    )
                  : contenido,
            ),
            _barraGuardar(),
            if (widget.informes != null) _botonInforme(),
          ],
        );
      }),
    );
  }

  static const _secciones = [
    (Icons.person_outline, 'Datos'),
    (Icons.flag_outlined, 'Objetivos'),
    (Icons.restaurant_outlined, 'Preferencias'),
    (Icons.health_and_safety_outlined, 'Alergias'),
  ];

  Widget _navegacionPerfil(bool amplia) {
    if (!amplia) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<int>(
            key: const Key('pestanas_perfil'),
            style: SegmentedButton.styleFrom(
              backgroundColor: const Color(0xFFE3F5FE),
              selectedBackgroundColor: const Color(0xFFB1E7FC),
            ),
            segments: [
              for (var i = 0; i < _secciones.length; i++)
                ButtonSegment(value: i, label: Text(_secciones[i].$2)),
            ],
            selected: {_pestana},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _pestana = s.first),
          ),
        ),
      );
    }
    return ListView(
      key: const Key('pestanas_perfil'),
      padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
      children: [
        Container(
          decoration: marcoLuminoso(
            context: context,
          ),
          padding: const EdgeInsets.all(14),
          child: const Center(
              child: IconoCarpeta(carpeta: Carpeta.perfil, tamano: 112)),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _secciones.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: DecoratedBox(
              decoration: marcoLuminoso(
                  context: context, claro: i != _pestana, radio: 12),
              child: ListTile(
                dense: true,
                selected: i == _pestana,
                selectedColor: Colors.white,
                leading: Icon(_secciones[i].$1),
                title: Text(_secciones[i].$2),
                onTap: () => setState(() => _pestana = i),
              ),
            ),
          ),
        if (widget.alAbrir != null)
          FilledButton.tonalIcon(
            onPressed: () => widget.alAbrir!(Carpeta.informes),
            icon: const Icon(Icons.folder_open_outlined),
            label: const Text('Documentos'),
          ),
      ],
    );
  }

  Widget _contenidoPerfil(bool amplia) => GestureDetector(
        key: const Key('deslizar_perfil'),
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: _deslizar,
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          child: ListView(
            key: ValueKey(_pestana),
            padding: const EdgeInsets.all(14),
            children: [
              if (_pestana == 0) ...[
                if (!amplia) ...[
                  Aparicion(orden: 0, child: _cabeceraPerfil()),
                  const SizedBox(height: 12),
                ],
                ..._pestanaDatos(amplia),
                const SizedBox(height: 12),
                PanelClaro(
                  titulo: 'CUESTIONARIO NUTRICIONAL',
                  icono: Icons.fact_check_outlined,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (i, seccion) in _secciones.indexed.skip(1))
                        FilledButton.tonalIcon(
                          onPressed: () => setState(() => _pestana = i),
                          icon: Icon(seccion.$1),
                          label: Text(switch (i) {
                            1 => 'Entrenamiento y objetivos',
                            2 => 'Preferencias y observaciones',
                            _ => 'Alergias e intolerancias',
                          }),
                        ),
                    ],
                  ),
                ),
                if (widget.clinico != null) ...[
                  const SizedBox(height: 12),
                  PanelClaro(
                    titulo: 'DOCUMENTACIÓN CLÍNICA',
                    icono: Icons.folder_open_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _resumenClinico(widget.clinico!),
                        if (widget.alAbrir != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton.tonalIcon(
                              onPressed: () =>
                                  widget.alAbrir!(Carpeta.informes),
                              icon: const Icon(Icons.folder_open_outlined),
                              label: const Text('Abrir informes clínicos'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
              if (_pestana == 1) ..._pestanaObjetivos(),
              if (_pestana == 2) ..._pestanaPreferencias(),
              if (_pestana == 3) ..._pestanaAlergias(),
            ],
          ),
        ),
      );

  Widget _panelEvolucion() => PanelClaro(
        titulo: 'EVOLUCIÓN Y COMPOSICIÓN CORPORAL',
        icono: Icons.show_chart_rounded,
        child: FutureBuilder<List<Medicion>>(
          future: _mediciones,
          builder: (context, estado) {
            if (estado.hasError) {
              return const Text('No se pudieron cargar las mediciones.');
            }
            final mediciones = estado.data;
            if (mediciones == null) return const LinearProgressIndicator();
            final ultima = mediciones.firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mediciones.isEmpty)
                  const Text('Aún no hay mediciones registradas.'),
                if (ultima != null) _ComposicionMedida(medicion: ultima),
                if (mediciones.length > 1) GraficaPeso(mediciones: mediciones),
                if (widget.alAbrir != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () => widget.alAbrir!(Carpeta.evolucion),
                      icon: const Icon(Icons.insights_outlined),
                      label: const Text('Ver evolución'),
                    ),
                  ),
              ],
            );
          },
        ),
      );

  Widget _barraGuardar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _cambios ? 'Cambios sin guardar' : 'Todo guardado',
              key: const Key('estado_guardado'),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: _cambios
                    ? const Color(0xFF8A4A00)
                    : Carpeta.perfil.colorOscuro,
              ),
            ),
          ),
          FilledButton.icon(
            key: const Key('boton_guardar'),
            onPressed: _guardar,
            icon: const Icon(Icons.save_rounded),
            label: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Widget _cabeceraPerfil() {
    final d = _perfil.datosCorporales;
    final chips = <Widget>[
      if (d != null)
        ChipCabecera(
            icono: Icons.monitor_weight_rounded,
            texto:
                'IMC ${_calc.imc(d.pesoKg, d.alturaCm).toStringAsFixed(1).replaceAll('.', ',')}',
            carpeta: Carpeta.perfil),
      if (_perfil.objetivo != null)
        ChipCabecera(
            icono: Icons.flag_rounded,
            texto: _perfil.objetivo!.etiqueta,
            carpeta: Carpeta.perfil),
      if (_perfil.alergenosExcluidos.isNotEmpty)
        ChipCabecera(
            icono: Icons.health_and_safety_rounded,
            texto: '${_perfil.alergenosExcluidos.length} exclusiones',
            carpeta: Carpeta.perfil),
    ];
    return CabeceraCarpeta(
      carpeta: Carpeta.perfil,
      subtitulo: d == null
          ? 'Completa tus datos para calcular tu energía y tu dieta'
          : 'Desliza a los lados para cambiar de pestaña',
      pie: chips.isEmpty
          ? null
          : Wrap(spacing: 8, runSpacing: 8, children: chips),
    );
  }

  static Future<(PerfilClinico, (String, DateTime)?)> _datosClinicos(
          ServicioClinico s) async =>
      (await s.perfil(), await s.narrativa());

  Widget _resumenClinico(ServicioClinico s) =>
      FutureBuilder<(PerfilClinico, (String, DateTime)?)>(
        future: _datosClinicos(s),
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
                child: Text('🧬 RESUMEN DE TUS INFORMES CLÍNICOS',
                    style: TextStyle(
                        fontWeight: FontWeight.w900, letterSpacing: 1.0)),
              ),
              if (pc.resultados.isEmpty &&
                  pc.ajustes.isEmpty &&
                  pc.diagnosticos.isEmpty)
                const ResumenClinicoVacio(
                    mensaje:
                        'Adjunta tus analíticas e informes en INFORMES CLÍNICOS: '
                        'la IA los analizará y verás aquí tu resumen, que también '
                        'personaliza tu dieta.')
              else
                ResumenClinicoVisual(perfil: pc, narrativa: n, compacto: true),
            ],
          );
        },
      );

  Widget _botonInforme() {
    final c = Carpeta.perfil;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: c.degradado,
          boxShadow: [
            BoxShadow(
                color: c.colorOscuro.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 5)),
          ],
        ),
        child: TextButton.icon(
          key: const Key('boton_informe_completo'),
          onPressed: _generandoInforme ? null : _descargarInforme,
          icon: _generandoInforme
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white))
              : const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
          label: const Text('DESCARGAR INFORME NUTRICIONAL COMPLETO',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 0.4)),
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
      ),
    );
  }

  // ---------- Pestaña DATOS ----------
  List<Widget> _pestanaDatos(bool amplia) {
    final cuerpo = [
      _campo(_edad, 'Edad', 'años', const Key('campo_edad')),
      DropdownButtonFormField<Sexo>(
        key: const Key('campo_sexo'),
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
    ];
    final actividad = DropdownButtonFormField<NivelActividad>(
      key: const Key('campo_actividad'),
      initialValue: _perfil.actividad,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Actividad física'),
      items: [
        for (final a in NivelActividad.values)
          DropdownMenuItem(value: a, child: Text(a.etiqueta)),
      ],
      onChanged: (v) {
        if (v != null) _modificar(_perfil.copiar(actividad: v));
      },
    );
    final masa = _campo(
        _mlg, 'Masa libre de grasa (opcional)', 'kg', const Key('campo_mlg'));
    return [
      _tarjeta(titulo: 'DATOS PERSONALES Y CORPORALES', hijos: [
        if (amplia)
          _filaCampos(cuerpo)
        else ...[
          _filaCampos(cuerpo.take(2)),
          const SizedBox(height: 10),
          _filaCampos(cuerpo.skip(2)),
        ],
        const SizedBox(height: 10),
        if (amplia)
          _filaCampos([masa, actividad])
        else ...[masa, const SizedBox(height: 10), actividad],
        const SizedBox(height: 6),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Nombre y correo de contacto'),
          children: [
            _campoPersonal(_nombre, 'Nombre', Icons.person_outline),
            const SizedBox(height: 8),
            _campoPersonal(_correo, 'Correo de contacto', Icons.mail_outline,
                teclado: TextInputType.emailAddress),
          ],
        ),
      ]),
      const SizedBox(height: 12),
      if (amplia && widget.evolucion != null)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _resultados()),
            const SizedBox(width: 12),
            Expanded(child: _panelEvolucion()),
          ],
        )
      else ...[
        _resultados(),
        if (widget.evolucion != null) ...[
          const SizedBox(height: 12),
          _panelEvolucion(),
        ],
      ],
    ];
  }

  Widget _campoPersonal(
    TextEditingController controlador,
    String etiqueta,
    IconData icono, {
    TextInputType? teclado,
  }) =>
      TextField(
        controller: controlador,
        keyboardType: teclado,
        maxLength: 120,
        decoration: InputDecoration(
            labelText: etiqueta, prefixIcon: Icon(icono), counterText: ''),
        onChanged: (_) => setState(() => _cambios = true),
      );

  Widget _filaCampos(Iterable<Widget> campos) => Row(
        children: [
          for (final (i, campo) in campos.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: campo),
          ],
        ],
      );

  Widget _campo(
      TextEditingController c, String etiqueta, String unidad, Key clave) {
    return TextField(
      key: clave,
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: etiqueta, suffixText: unidad),
      onChanged: (_) => setState(() {
        _sincronizarCampos();
        _cambios = true;
      }),
    );
  }

  Widget _resultados() {
    final datos = _perfil.datosCorporales;
    if (datos == null) {
      return _tarjeta(titulo: 'RESULTADOS', hijos: const [
        Text('Introduce edad, sexo, altura y peso para calcular.',
            key: Key('aviso_faltan_datos')),
      ]);
    }
    final tmb = _calc.calcularTmb(datos);
    final valor = tmb.valor;
    if (!tmb.esValido || valor == null) {
      return _tarjeta(titulo: 'RESULTADOS', hijos: [
        for (final e in tmb.errores)
          Text('• ${e.mensaje}',
              style: const TextStyle(color: Color(0xFF9E1F4B))),
      ]);
    }
    final imc = _calc.imc(datos.pesoKg, datos.alturaCm);
    final gastoTotal =
        _calc.gastoEnergeticoTotal(valor.kcal, _perfil.actividad);
    return _tarjeta(titulo: 'RESULTADOS', hijos: [
      _fila(
          'IMC',
          '${imc.toStringAsFixed(1)} · ${_calc.categoriaImc(imc).etiqueta}',
          const Key('resultado_imc')),
      _fila('Metabolismo basal', '${valor.kcal.round()} kcal',
          const Key('resultado_tmb')),
      _fila('Gasto energético total', '${gastoTotal.round()} kcal',
          const Key('resultado_get')),
      const SizedBox(height: 8),
      Text('Método: ${valor.metodo.nombre}',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      for (final s in valor.supuestos)
        Text('• $s',
            style: const TextStyle(
                fontSize: 12, color: ColoresApp.textoSecundario)),
    ]);
  }

  // ---------- Pestaña OBJETIVOS ----------
  List<Widget> _pestanaObjetivos() => [
        _tarjeta(titulo: 'OBJETIVO', hijos: [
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
        ]),
        const SizedBox(height: 12),
        _tarjeta(titulo: 'CUESTIONARIO NUTRICIONAL', hijos: [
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
          const SizedBox(height: 14),
          _campoPersonal(_deporte, 'Deporte o tipo de entrenamiento',
              Icons.sports_outlined),
          const SizedBox(height: 10),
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
                'Opcional. Se evaluará su seguridad; nunca se impone.'),
            value: _perfil.interesAyuno,
            onChanged: (v) => _modificar(_perfil.copiar(interesAyuno: v)),
          ),
        ]),
      ];

  // ---------- Pestaña PREFERENCIAS ----------
  List<Widget> _pestanaPreferencias() => [
        _tarjeta(titulo: 'PREFERENCIAS E INSTRUCCIONES PERSONALES', hijos: [
          if (_perfil.instrucciones.isEmpty)
            const Text('Aún no hay instrucciones.',
                key: Key('sin_instrucciones')),
          for (final i in _perfil.instrucciones)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(i.texto),
                subtitle: Text(
                    '${i.tipo.etiqueta} · ${i.permanente ? 'Permanente' : 'Temporal'}'),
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
        ]),
      ];

  // ---------- Pestaña ALERGIAS ----------
  List<Widget> _pestanaAlergias() => [
        _tarjeta(titulo: 'ALERGIAS CONFIRMADAS', hijos: [
          const Text(
              'Restricción estricta: estos alérgenos nunca aparecerán en tus planes.',
              style:
                  TextStyle(fontSize: 12.5, color: ColoresApp.textoSecundario)),
          const SizedBox(height: 8),
          _selectorAlergenos(
            prefijo: 'alergia',
            seleccion: _perfil.alergias,
            alCambiar: (s) => _modificar(_perfil.copiar(alergias: s)),
          ),
        ]),
        const SizedBox(height: 12),
        _tarjeta(titulo: 'INTOLERANCIAS DIAGNOSTICADAS', hijos: [
          const Text(
              'También se excluyen del plan. Por ejemplo, la intolerancia a la lactosa se marca en «Leche».',
              style:
                  TextStyle(fontSize: 12.5, color: ColoresApp.textoSecundario)),
          const SizedBox(height: 8),
          _selectorAlergenos(
            prefijo: 'intolerancia',
            seleccion: _perfil.intolerancias,
            alCambiar: (s) => _modificar(_perfil.copiar(intolerancias: s)),
          ),
        ]),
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
                marcado ? {...seleccion, a} : ({...seleccion}..remove(a))),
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
        _perfil.copiar(instrucciones: [..._perfil.instrucciones, nueva]));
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
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) {
      _modificar(_perfil.copiar(instrucciones: [
        for (final x in _perfil.instrucciones)
          if (x.id != i.id) x,
      ]));
    }
  }

  // ---------- Utilidades de interfaz ----------
  Widget _tarjeta({required String titulo, required List<Widget> hijos}) {
    return PanelClaro(
      titulo: titulo,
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
          Text(valor,
              key: clave,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Carpeta.perfil.colorOscuro)),
        ],
      ),
    );
  }
}

class _ComposicionMedida extends StatelessWidget {
  const _ComposicionMedida({required this.medicion});

  final Medicion medicion;

  @override
  Widget build(BuildContext context) {
    final grasa = medicion.grasaPct;
    final muscular = medicion.masaMuscularKg;
    final esqueletico = medicion.musculoEsqueleticoKg;
    final visceral = medicion.indiceGrasaVisceral;
    String numero(double valor) =>
        valor.toStringAsFixed(1).replaceAll('.', ',');
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (grasa != null && grasa.isFinite && grasa >= 0 && grasa <= 100)
          SizedBox.square(
            dimension: 88,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: grasa / 100,
                    strokeWidth: 8,
                    backgroundColor: const Color(0xFF9ED7ED),
                    color: const Color(0xFF7740BA),
                    semanticsLabel: 'Porcentaje de grasa corporal',
                  ),
                ),
                Text('${numero(grasa)} %',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Peso registrado · ${numero(medicion.pesoKg)} kg'),
            if (grasa != null) Text('Grasa corporal · ${numero(grasa)} %'),
            if (muscular != null)
              Text('Masa muscular · ${numero(muscular)} kg'),
            if (esqueletico != null)
              Text('Músculo esquelético · ${numero(esqueletico)} kg'),
            if (visceral != null)
              Text('Grasa visceral · índice ${numero(visceral)}'),
          ],
        ),
      ],
    );
  }
}

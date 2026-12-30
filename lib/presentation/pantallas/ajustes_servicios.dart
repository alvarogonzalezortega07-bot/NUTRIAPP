import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../widgets/errores_usuario.dart';

import '../../application/ajustes/servicio_ajustes.dart';
import '../../application/avisos/servicio_avisos.dart';
import '../../application/copias/instantaneas.dart';
import '../../application/salud/servicio_salud.dart';
import '../../domain/dieta/plan.dart';
import '../widgets/estilo.dart';

const _azul = Color(0xFF1252C4);
const _verde = Color(0xFF1E9E1A);
const _naranja = Color(0xFFE2580B);
const _gris = Color(0xFF28536A);

String fechaCorta(DateTime f) {
  String d(int n) => n.toString().padLeft(2, '0');
  return '${d(f.day)}/${d(f.month)}/${f.year} ${d(f.hour)}:${d(f.minute)}';
}

Widget _filaCristal({
  required IconData icono,
  required Widget titulo,
  Widget? derecha,
  Key? key,
  VoidCallback? alPulsar,
}) =>
    InkWell(
      key: key,
      onTap: alPulsar,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: decoracionCristal(neonCian, radio: 12),
        child: Row(
          children: [
            Icon(icono, color: _azul, size: 20),
            const SizedBox(width: 10),
            Expanded(child: titulo),
            if (derecha != null) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Align(alignment: Alignment.centerRight, child: derecha),
              ),
            ],
          ],
        ),
      ),
    );

/// COPIA DE SEGURIDAD — instantáneas diarias verificadas (además de la copia
/// cifrada exportable con contraseña, que sigue en el panel principal).
class PanelInstantaneas extends StatefulWidget {
  const PanelInstantaneas({
    super.key,
    required this.servicio,
    required this.registro,
    this.alRestaurado,
    this.ajustes,
  });

  final ServicioInstantaneas servicio;

  /// Interruptor real de la copia automática diaria.
  final ServicioAjustes? ajustes;
  final RegistroCambios registro;
  final VoidCallback? alRestaurado;

  @override
  State<PanelInstantaneas> createState() => _PanelInstantaneasState();
}

class _PanelInstantaneasState extends State<PanelInstantaneas> {
  List<Instantanea> _lista = const [];
  EstadoInstantaneas _estado = const EstadoInstantaneas();
  bool _ocupado = false;
  bool _verTodas = false;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    try {
      final l = await widget.servicio.lista();
      final e = await widget.servicio.estado();
      if (mounted) {
        setState(() {
          _lista = l;
          _estado = e;
        });
      }
    } on Object {
      // Sin almacén disponible.
    }
  }

  Future<void> _ahora() async {
    final m = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    try {
      final i = await widget.servicio.crear(motivo: 'manual');
      m.showSnackBar(
        SnackBar(
          content: Text(
            'Copia creada y verificada: ${i.documentos.length} documentos · huella ${i.sha256.substring(0, 12)}…',
          ),
        ),
      );
    } on Object catch (e) {
      m.showSnackBar(
        SnackBar(
            content:
                Text(mensajeErrorUsuario(e, 'No se pudo completar la copia'))),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
      await _cargar();
    }
  }

  Future<void> _verificar(Instantanea i) async {
    final m = ScaffoldMessenger.of(context);
    final ok = await widget.servicio.verificar(i.id);
    m.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Copia del ${fechaCorta(i.creada)} íntegra y restaurable.'
              : 'La copia del ${fechaCorta(i.creada)} está dañada: no la restaures.',
        ),
      ),
    );
  }

  Future<void> _restaurar(Instantanea i) async {
    final m = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Restaurar esta copia?'),
        content: Text(
          'Copia del ${fechaCorta(i.creada)} con ${i.documentos.length} documentos.\n\n'
          'Antes de restaurar se guarda automáticamente una copia del estado actual, '
          'así que no se pierde nada y puedes volver atrás.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_restaurar_instantanea'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _ocupado = true);
    try {
      final n = await widget.servicio.restaurar(i.id);
      m.showSnackBar(
        SnackBar(
          content: Text(
            'Restaurados $n documentos de la copia del ${fechaCorta(i.creada)}.',
          ),
        ),
      );
      widget.alRestaurado?.call();
    } on Object catch (e) {
      m.showSnackBar(SnackBar(
          content: Text(mensajeErrorUsuario(e, 'No se pudo restaurar'))));
    } finally {
      if (mounted) setState(() => _ocupado = false);
      await _cargar();
    }
  }

  Future<void> _historial() async {
    final cambios = await widget.registro.registroCambios(maximo: 200);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.7,
          child: cambios.isEmpty
              ? const Center(
                  child: Text(
                    'Aún no hay cambios registrados en este dispositivo.',
                  ),
                )
              : ListView.separated(
                  key: const Key('lista_registro_cambios'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: cambios.length + 1,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Historial de cambios (auditoría): cada modificación conserva la versión anterior '
                          'en el historial cifrado del dispositivo.',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      );
                    }
                    final c = cambios[i - 1];
                    final f = DateTime.tryParse('${c['fecha']}');
                    return ListTile(
                      dense: true,
                      leading: Icon(switch (c['tipo']) {
                        'creado' => Icons.add_circle_outline_rounded,
                        'eliminado' => Icons.delete_outline_rounded,
                        _ => Icons.edit_note_rounded,
                      }),
                      title: Text('${c['documento']}'),
                      subtitle: Text(
                        '${c['tipo']} · ${f == null ? '' : fechaCorta(f)}'
                        '${c['version_anterior'] == null ? '' : ' · versión anterior conservada'}',
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  String _motivo(String m) => switch (m) {
        'diaria' => 'Diaria automática',
        'antes_restaurar' => 'Antes de restaurar',
        _ => 'Manual',
      };

  @override
  Widget build(BuildContext context) {
    final ultima = _lista.isEmpty ? null : _lista.first;
    final visibles = _verTodas ? _lista : _lista.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filaCristal(
          icono: Icons.cloud_rounded,
          titulo: const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Copia de seguridad automática\n',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                TextSpan(
                  text:
                      'Guarda tus datos, dietas, informes y progreso: una copia fechada y verificada '
                      'cada día que usas la app (30 días + una por mes durante 12 meses).',
                  style: TextStyle(fontSize: 11.5, color: _gris),
                ),
              ],
            ),
          ),
          derecha: widget.ajustes == null
              ? const Icon(Icons.check_circle_rounded, color: _verde)
              : ValueListenableBuilder<PreferenciasGenerales>(
                  valueListenable: widget.ajustes!.general,
                  builder: (context, g, _) => Switch(
                    key: const Key('interruptor_copia_diaria'),
                    value: g.copiaDiaria,
                    onChanged: (v) => widget.ajustes!.cambiarGeneral(
                      g.copiar(copiaDiaria: v),
                    ),
                  ),
                ),
        ),
        Container(
          key: const Key('estado_instantaneas'),
          padding: const EdgeInsets.all(10),
          decoration: decoracionCristal(neonCian, radio: 12),
          child: Row(
            children: [
              Icon(
                _estado.ok
                    ? (ultima == null
                        ? Icons.info_outline_rounded
                        : Icons.verified_rounded)
                    : Icons.error_rounded,
                color: _estado.ok
                    ? (ultima == null ? _gris : _verde)
                    : const Color(0xFFC62828),
                size: 30,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ultima == null
                      ? 'Todavía no hay copias en este dispositivo.'
                      : 'Última copia: ${fechaCorta(ultima.creada)}\n'
                          'Estado: ${_estado.ok ? (ultima.verificada ? 'verificada' : 'sin verificar') : 'error'}'
                          '${_estado.ok ? '' : ' — ${_estado.error ?? ''}'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('boton_copia_ahora'),
          onPressed: _ocupado ? null : _ahora,
          icon: const Icon(Icons.cloud_upload_rounded),
          label: Text(_estado.ok ? 'REALIZAR COPIA AHORA' : 'REINTENTAR COPIA'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            backgroundColor: _azul,
          ),
        ),
        if (_ocupado)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(),
          ),
        if (_lista.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'Copias guardadas (inmutables)',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
          const SizedBox(height: 4),
          for (final i in visibles)
            _filaCristal(
              key: Key('instantanea_${i.id}'),
              icono: i.verificada
                  ? Icons.verified_user_rounded
                  : Icons.gpp_maybe_rounded,
              titulo: Text(
                '${fechaCorta(i.creada)} · ${_motivo(i.motivo)}\n'
                '${i.documentos.length} documentos',
              ),
              derecha: PopupMenuButton<String>(
                tooltip: 'Acciones de la copia',
                onSelected: (a) =>
                    a == 'verificar' ? _verificar(i) : _restaurar(i),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'verificar',
                    child: Text('Verificar integridad'),
                  ),
                  PopupMenuItem(
                    value: 'restaurar',
                    child: Text('Restaurar esta copia'),
                  ),
                ],
              ),
            ),
          if (_lista.length > 3)
            TextButton(
              onPressed: () => setState(() => _verTodas = !_verTodas),
              child: Text(
                _verTodas ? 'Ver menos' : 'Ver las ${_lista.length} copias',
              ),
            ),
        ],
        TextButton.icon(
          key: const Key('boton_historial_cambios'),
          onPressed: _historial,
          icon: const Icon(Icons.history_rounded),
          label: const Text('Historial de cambios'),
        ),
      ],
    );
  }
}

/// INTEGRACIONES — Health Connect (lectura) y Fitdays a través de él.
class PanelSalud extends StatefulWidget {
  const PanelSalud({super.key, required this.servicio});
  final ServicioSalud servicio;

  @override
  State<PanelSalud> createState() => _PanelSaludState();
}

class _PanelSaludState extends State<PanelSalud> {
  EstadoSalud? _estado;
  bool _ocupado = false;
  String? _resultado;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final e = await widget.servicio.estado();
    if (mounted) setState(() => _estado = e);
  }

  Future<void> _conectar() async {
    final e = _estado;
    if (e == null) return;
    if (e.disponibilidad == 'actualizar' ||
        e.disponibilidad == 'no_disponible') {
      await widget.servicio.fuente.instalar();
      return;
    }
    setState(() => _ocupado = true);
    try {
      await widget.servicio.fuente.pedirPermisos();
      await _cargar();
      if (_estado?.conectada == true) await _importar();
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _importar() async {
    setState(() => _ocupado = true);
    try {
      final r = await widget.servicio.importar();
      if (mounted) {
        setState(
          () => _resultado = r.nuevas == 0
              ? 'Sin mediciones nuevas (${r.leidas} lecturas revisadas).'
              : '${r.nuevas} mediciones nuevas añadidas a Evolución.${r.alturaActualizada ? ' Altura añadida al perfil.' : ''}',
        );
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() => _resultado =
            mensajeErrorUsuario(e, 'No se pudo leer Health Connect'));
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Widget _estadoTexto(String t, Color c, {IconData? icono}) => Text.rich(
        TextSpan(
          children: [
            if (icono != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(icono, color: c, size: 16),
              ),
            if (icono != null) const TextSpan(text: ' '),
            TextSpan(text: t),
          ],
        ),
        textAlign: TextAlign.right,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c),
      );

  @override
  Widget build(BuildContext context) {
    final e = _estado;
    final conectada = e?.conectada ?? false;
    final hc = switch (e?.disponibilidad) {
      null => _estadoTexto('Comprobando…', _gris),
      'sin_plataforma' => _estadoTexto('Solo en Android', _gris),
      'no_disponible' => _estadoTexto('No instalado', _naranja),
      'actualizar' => _estadoTexto('Requiere actualizar', _naranja),
      _ => conectada
          ? _estadoTexto(
              e!.completa ? 'Conectada' : 'Conectada (parcial)',
              _verde,
              icono: Icons.check_circle_rounded,
            )
          : _estadoTexto('No conectada', _naranja),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filaCristal(
          key: const Key('integracion_health_connect'),
          icono: Icons.favorite_rounded,
          titulo: const Text(
            'Health Connect',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          derecha: hc,
        ),
        _filaCristal(
          icono: Icons.monitor_weight_rounded,
          titulo: const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Fitdays (Xiaomi y básculas)\n',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                TextSpan(
                  text:
                      'Activa en Fitdays «Health Connect» para que su peso y grasa lleguen aquí.',
                  style: TextStyle(fontSize: 11, color: _gris),
                ),
              ],
            ),
          ),
          derecha: conectada
              ? _estadoTexto(
                  'Vía Health Connect',
                  _verde,
                  icono: Icons.link_rounded,
                )
              : _estadoTexto('No conectada', _gris),
        ),
        if (e != null && e.disponibilidad != 'sin_plataforma') ...[
          const SizedBox(height: 4),
          if (!e.completa)
            FilledButton.icon(
              key: const Key('boton_conectar_salud'),
              onPressed: _ocupado ? null : _conectar,
              icon: const Icon(Icons.link_rounded),
              label: Text(
                e.disponibilidad == 'disponible'
                    ? 'CONECTAR HEALTH CONNECT'
                    : 'INSTALAR HEALTH CONNECT',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: _azul,
              ),
            ),
          if (conectada)
            OutlinedButton.icon(
              key: const Key('boton_importar_salud'),
              onPressed: _ocupado ? null : _importar,
              icon: const Icon(Icons.download_rounded),
              label: const Text('IMPORTAR MEDICIONES AHORA'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          if (conectada)
            TextButton(
              onPressed: () => widget.servicio.fuente.abrirAjustes(),
              child: const Text('Gestionar permisos en Health Connect'),
            ),
        ],
        if (_ocupado) const LinearProgressIndicator(),
        if (_resultado != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _resultado!,
              key: const Key('resultado_salud'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        const Text(
          'Solo lectura de peso, grasa corporal y altura. Si lo conectas, se importa al abrir la app y al volver a ella. NUTRIAPP no escribe en Health Connect ni sobrescribe tus mediciones manuales. Puedes revocar el permiso en Health Connect.',
          style: TextStyle(fontSize: 11, color: _gris),
        ),
      ],
    );
  }
}

/// NOTIFICACIONES — interruptores reales: piden el permiso de Android,
/// guardan la preferencia y programan los avisos al momento.
class PanelNotificaciones extends StatefulWidget {
  const PanelNotificaciones({
    super.key,
    required this.avisos,
    required this.ajustes,
  });
  final ServicioAvisos avisos;
  final ServicioAjustes ajustes;

  @override
  State<PanelNotificaciones> createState() => _PanelNotificacionesState();
}

class _PanelNotificacionesState extends State<PanelNotificaciones> {
  bool? _permiso;
  int? _programados;

  @override
  void initState() {
    super.initState();
    unawaited(widget.avisos.permiso().then((p) {
      if (mounted) setState(() => _permiso = p);
    }));
  }

  Future<void> _cambiar(
    PreferenciasGenerales Function(PreferenciasGenerales) f, {
    bool activa = false,
  }) async {
    final m = ScaffoldMessenger.of(context);
    if (activa) {
      var ok = await widget.avisos.permiso();
      if (!ok) ok = await widget.avisos.pedirPermiso();
      if (mounted) setState(() => _permiso = ok);
      if (!ok) {
        m.showSnackBar(
          const SnackBar(
            content: Text(
              'Sin permiso de notificaciones de Android no se pueden enviar avisos. '
              'Actívalo en Ajustes del sistema → Notificaciones → NUTRIAPP.',
            ),
          ),
        );
        return;
      }
    }
    await widget.ajustes.cambiarGeneral(f(widget.ajustes.general.value));
    final n = await widget.avisos.sincronizar();
    if (mounted) setState(() => _programados = n);
  }

  Future<void> _hora(
    String tipo,
    String actual,
    void Function(String) guardar,
  ) async {
    final (h, mi) = PreferenciasGenerales.horaDe(actual);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h, minute: mi),
    );
    if (t == null) return;
    String d(int n) => n.toString().padLeft(2, '0');
    guardar('${d(t.hour)}:${d(t.minute)}');
  }

  static const _dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];

  @override
  Widget build(BuildContext context) {
    final g = widget.ajustes.general.value;
    Widget interruptor(
      Key k,
      IconData i,
      String t,
      bool v,
      PreferenciasGenerales Function(bool) c, {
      Color? color,
    }) =>
        pildora(
          SwitchListTile(
            key: k,
            contentPadding: EdgeInsets.zero,
            secondary: Icon(i, color: color ?? const Color(0xFF0E4FB8)),
            title: Text(t),
            value: v,
            onChanged: (x) => _cambiar((_) => c(x), activa: x),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_permiso == false)
          _filaCristal(
            key: const Key('permiso_avisos'),
            icono: Icons.notifications_off_rounded,
            titulo: const Text(
              'Android no permite notificaciones a NUTRIAPP.',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
            derecha: const Text(
              'Permitir',
              style: TextStyle(color: _azul, fontWeight: FontWeight.w900),
            ),
            alPulsar: () async {
              final ok = await widget.avisos.pedirPermiso();
              if (mounted) setState(() => _permiso = ok);
              if (ok) {
                final n = await widget.avisos.sincronizar();
                if (mounted) setState(() => _programados = n);
              }
            },
          ),
        interruptor(
          const Key('aviso_comidas'),
          Icons.room_service_rounded,
          'Recordatorios de comidas',
          g.avisoComidas,
          (x) => g.copiar(avisoComidas: x),
        ),
        if (g.avisoComidas)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in TipoComida.values)
                ActionChip(
                  key: Key('hora_${t.name}'),
                  avatar: const Icon(Icons.schedule_rounded, size: 16),
                  label: Text('${t.etiqueta} ${g.horaComida(t.name)}'),
                  onPressed: () => _hora(t.name, g.horaComida(t.name), (v) {
                    unawaited(_cambiar(
                      (p) => p.copiar(
                        horasComidas: {...p.horasComidas, t.name: v},
                      ),
                    ));
                  }),
                ),
            ],
          ),
        interruptor(
          const Key('aviso_progreso'),
          Icons.bar_chart_rounded,
          'Seguimiento y progreso',
          g.avisoProgreso,
          (x) => g.copiar(avisoProgreso: x),
        ),
        if (g.avisoProgreso)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              DropdownButton<int>(
                key: const Key('dia_progreso'),
                value: g.diaProgreso,
                items: [
                  for (var i = 1; i <= 7; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text('Cada ${_dias[i - 1]}'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    unawaited(_cambiar((p) => p.copiar(diaProgreso: v)));
                  }
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.schedule_rounded, size: 16),
                label: Text('a las ${g.horaProgreso}'),
                onPressed: () => _hora(
                  'progreso',
                  g.horaProgreso,
                  (v) => _cambiar((p) => p.copiar(horaProgreso: v)),
                ),
              ),
            ],
          ),
        interruptor(
          const Key('aviso_dietas'),
          Icons.star_rounded,
          'Nuevas dietas y recomendaciones',
          g.avisoDietas,
          (x) => g.copiar(avisoDietas: x),
          color: const Color(0xFFFFB627),
        ),
        if (_programados != null)
          Text(
            '$_programados avisos programados.',
            key: const Key('avisos_programados'),
            style: const TextStyle(fontWeight: FontWeight.w800, color: _verde),
          ),
      ],
    );
  }
}

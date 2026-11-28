import 'package:material_ui/material_ui.dart';

import '../../application/recordatorios/servicio_recordatorios.dart';
import '../widgets/superficies.dart';

class PantallaRecordatorios extends StatefulWidget {
  const PantallaRecordatorios({super.key, required this.programador});

  final ProgramadorRecordatorios? programador;

  @override
  State<PantallaRecordatorios> createState() => _PantallaRecordatoriosState();
}

class _PantallaRecordatoriosState extends State<PantallaRecordatorios>
    with WidgetsBindingObserver {
  bool _permiso = false;
  List<Recordatorio>? _recordatorios;
  String? _error;
  bool _guardando = false;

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _leer();
  }

  Future<void> _leer() async {
    final programador = widget.programador;
    if (programador == null) return;
    try {
      final permiso = await programador.permiso();
      final recordatorios = await programador.listar();
      if (!mounted) return;
      setState(() {
        _permiso = permiso;
        _recordatorios = recordatorios;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudieron consultar los recordatorios.');
      }
    }
  }

  Future<void> _guardar(Recordatorio recordatorio) async {
    setState(() => _guardando = true);
    try {
      await widget.programador!.guardar(recordatorio);
      await _leer();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Android no pudo guardar el recordatorio.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _hora(Recordatorio r) async {
    final nueva = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: r.hora, minute: r.minuto),
    );
    if (nueva != null && mounted) {
      await _guardar(r.copiar(hora: nueva.hour, minuto: nueva.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final recordatorios = _recordatorios;
    return Scaffold(
      appBar: AppBar(title: const Text('Notificaciones')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PanelClaro(
            titulo: 'RECORDATORIOS NUTRICIONALES',
            icono: Icons.notifications_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.programador == null)
                  const Text(
                      'La programación de recordatorios está disponible en Android.')
                else if (recordatorios == null && _error == null)
                  const LinearProgressIndicator()
                else ...[
                  if (!_permiso)
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          await widget.programador!.abrirPermisos();
                        } catch (_) {
                          if (mounted) {
                            setState(() => _error =
                                'No se pudieron abrir los permisos de Android.');
                          }
                        }
                      },
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Permitir notificaciones en Android'),
                    ),
                  for (final r in recordatorios ?? <Recordatorio>[])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.tipo.etiqueta),
                      subtitle: Text(
                          r.tipo.mensual ? 'El día 1 de cada mes' : 'Cada día'),
                      leading: TextButton(
                        onPressed: _guardando ? null : () => _hora(r),
                        child: Text(TimeOfDay(hour: r.hora, minute: r.minuto)
                            .format(context)),
                      ),
                      trailing: Switch(
                        key: Key('recordatorio_${r.tipo.name}'),
                        value: r.activo,
                        onChanged: _guardando
                            ? null
                            : (activo) => _guardar(r.copiar(activo: activo)),
                      ),
                    ),
                ],
                if (_error case final mensaje?) Text(mensaje),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

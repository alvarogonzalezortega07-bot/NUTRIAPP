import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../widgets/estado_async.dart';

import '../../application/sistema/servicio_sistema.dart';
import '../widgets/estilo.dart';

/// Preparación opcional del sistema: Android requiere el permiso para instalar
/// actualizaciones descargadas por NUTRIAPP. Las comprobaciones en
/// segundo plano son automáticas; no se exige desactivar el ahorro de
/// batería ni autorizar inicio automático. La IA local se descarga sola.
class PantallaPreparacion extends StatefulWidget {
  const PantallaPreparacion({super.key, required this.sistema});

  final ServicioSistema sistema;

  /// La pantalla solo aparece si falta el permiso necesario para instalar APK.
  static Future<bool> faltaAlgo(ServicioSistema s) async {
    try {
      final e = await s.estado();
      return !e.permisoInstalar;
    } on Object {
      return false;
    }
  }

  @override
  State<PantallaPreparacion> createState() => _PantallaPreparacionState();
}

class _PantallaPreparacionState extends State<PantallaPreparacion>
    with WidgetsBindingObserver {
  EstadoSistema? _e;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_leer());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) unawaited(_leer());
  }

  Future<void> _leer() async {
    try {
      final e = await widget.sistema.estado();
      if (mounted) {
        setState(() {
          _e = e;
          _error = null;
        });
      }
    } on Object catch (e) {
      // RA3-UX-03: error visible con reintento y salida; antes _e
      // quedaba null y el spinner no terminaba nunca.
      if (mounted) setState(() => _error = e);
    }
  }

  Widget _fila(
    String emoji,
    String titulo,
    String texto,
    bool hecho,
    VoidCallback alPulsar,
    Key k,
  ) =>
      Container(
        key: k,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorSuperficieFicha,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: hecho ? const Color(0xFF14A05A) : const Color(0xFFF08C00),
            width: 1.4,
          ),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorTextoPanelSecundario,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            hecho
                ? const ExcludeSemantics(
                    child: Text('✅', style: TextStyle(fontSize: 22)))
                : FilledButton(
                    onPressed: alPulsar, child: const Text('ACTIVAR')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final todo = e?.permisoInstalar == true;
    return Scaffold(
      appBar: AppBar(title: const Text('ACTUALIZACIONES AUTOMÁTICAS')),
      body: e == null
          ? (_error != null
              ? EstadoError(
                  accion: 'No se pudieron comprobar los permisos',
                  error: _error,
                  alReintentar: () {
                    setState(() => _error = null);
                    unawaited(_leer());
                  },
                  alSalir: () => Navigator.of(context).pop(),
                  etiquetaSalir: 'Continuar sin comprobar',
                )
              : const EstadoCarga(mensaje: 'Comprobando permisos…'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Android necesita este permiso para que NUTRIAPP instale sus actualizaciones. '
                  'Las comprobaciones en segundo plano son automáticas; la IA local se descarga sola '
                  'al entrar en la app.',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 14),
                _fila(
                  '🔐',
                  'Actualizaciones automáticas',
                  'Permitir que NUTRIAPP instale sus versiones nuevas.',
                  e.permisoInstalar,
                  widget.sistema.pedirInstalar,
                  const Key('prep_instalar'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('prep_listo'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: Text(todo ? 'PERMISO ACTIVADO' : 'CONTINUAR'),
                ),
              ],
            ),
    );
  }
}

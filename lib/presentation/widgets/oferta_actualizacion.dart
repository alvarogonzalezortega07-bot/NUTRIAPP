import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../application/actualizacion/servicio_actualizacion.dart';

/// ACT-07: requisito de Álvaro (2027-01-01). Nada más entrar, si la
/// comprobación de arranque encuentra una versión publicada más nueva y
/// ya accionable, la app se la ofrece ahí mismo con «Actualizar ahora»,
/// sin obligarle a buscarla en Ajustes ni esperar a salir para que se
/// instale en silencio. Una oferta por versión y sesión: si dice «Ahora
/// no», no se le persigue hasta la próxima entrada.
class OfertaActualizacionAlEntrar extends StatefulWidget {
  const OfertaActualizacionAlEntrar({
    super.key,
    required this.servicio,
    required this.child,
  });

  final ServicioActualizacion servicio;
  final Widget child;

  @override
  State<OfertaActualizacionAlEntrar> createState() =>
      _OfertaActualizacionAlEntrarState();
}

class _OfertaActualizacionAlEntrarState
    extends State<OfertaActualizacionAlEntrar> {
  StreamSubscription<void>? _sub;
  int? _ofrecida;
  bool _abierta = false;

  @override
  void initState() {
    super.initState();
    _escuchar();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ofrecerSiToca());
  }

  @override
  void didUpdateWidget(OfertaActualizacionAlEntrar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.servicio != widget.servicio) {
      unawaited(_sub?.cancel() ?? Future<void>.value());
      _ofrecida = null;
      _escuchar();
      WidgetsBinding.instance.addPostFrameCallback((_) => _ofrecerSiToca());
    }
  }

  void _escuchar() {
    _sub = widget.servicio.cambios.listen((_) => _ofrecerSiToca());
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  void _ofrecerSiToca() {
    if (!mounted || _abierta) return;
    final s = widget.servicio;
    if (s.fase != FaseActualizacion.lista &&
        s.fase != FaseActualizacion.requiereToque) {
      return;
    }
    final build = s.disponible?.build ?? s.ultimaPublicada;
    if (build == null || build <= s.buildInstalado || build == _ofrecida) {
      return;
    }
    _ofrecida = build;
    _abierta = true;
    final version = s.disponible?.version ?? '0.1.$build';
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _abierta = false;
        return;
      }
      final actualizar = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          key: const Key('oferta_actualizacion'),
          title: const Text('Actualización disponible'),
          content: Text(
            'Hay una versión nueva de NUTRIAPP ($version). '
            '¿Quieres actualizar ahora a la última versión?',
          ),
          actions: [
            TextButton(
              key: const Key('actualizacion_ahora_no'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Ahora no'),
            ),
            FilledButton(
              key: const Key('actualizacion_actualizar_ahora'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Actualizar ahora'),
            ),
          ],
        ),
      );
      _abierta = false;
      if (actualizar == true) {
        try {
          await s.actualizarAhora();
        } on Object {
          // El estado y el reintento quedan en el servicio/Ajustes; nunca
          // se muestra un error crudo al entrar.
        }
      }
      // Si mientras tanto apareció una versión aún más nueva, se ofrece.
      _ofrecerSiToca();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

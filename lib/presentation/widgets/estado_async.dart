import 'package:material_ui/material_ui.dart';

import 'errores_usuario.dart';
import 'estilo.dart';

/// UX-04/UX-19: estados asíncronos con salida siempre.
///
/// Ningún flujo queda en un spinner infinito: la carga se anuncia a
/// TalkBack (liveRegion), el error ofrece reintento y el vacío ofrece
/// la acción siguiente. Objetivos táctiles ≥48 dp.
class EstadoCarga extends StatelessWidget {
  const EstadoCarga({super.key, this.mensaje = 'Cargando…'});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: mensaje,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorTextoPanel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Error con reintento (y salida opcional). [error] nunca se muestra
/// en bruto: pasa por [mensajeErrorUsuario] (UX-05).
class EstadoError extends StatelessWidget {
  const EstadoError({
    super.key,
    required this.accion,
    this.error,
    this.alReintentar,
    this.alSalir,
    this.etiquetaSalir = 'Volver',
  });

  /// Qué no se pudo hacer, p. ej. «No se pudo cargar la lista».
  final String accion;
  final Object? error;
  final VoidCallback? alReintentar;
  final VoidCallback? alSalir;
  final String etiquetaSalir;

  @override
  Widget build(BuildContext context) {
    final mensaje = error == null
        ? '$accion. Vuelve a intentarlo.'
        : mensajeErrorUsuario(error!, accion);
    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: colorTextoPanel,
              ),
              const SizedBox(height: 12),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorTextoPanel),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (alReintentar != null)
                    FilledButton.icon(
                      onPressed: alReintentar,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  if (alSalir != null)
                    OutlinedButton(
                      onPressed: alSalir,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text(etiquetaSalir),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vacío con acción siguiente (UX-04): nunca un callejón sin salida.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.mensaje,
    this.etiquetaAccion,
    this.alAccionar,
    this.icono = Icons.inbox_rounded,
  });

  final String mensaje;
  final String? etiquetaAccion;
  final VoidCallback? alAccionar;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 40, color: colorTextoPanel),
            const SizedBox(height: 12),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(color: colorTextoPanel),
            ),
            if (etiquetaAccion != null && alAccionar != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: alAccionar,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: Text(etiquetaAccion!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

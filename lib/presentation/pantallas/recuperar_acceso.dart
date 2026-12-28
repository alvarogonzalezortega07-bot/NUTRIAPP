import 'package:material_ui/material_ui.dart';
import '../widgets/estado_async.dart';

import '../../application/copias/gestor_clave.dart';
import '../tema/carpetas.dart';

/// Arranque: si hay datos cifrados y falta la clave del Keystore, pide la
/// contraseña de copias. En modo local Auto Backup no restaura esos datos.
class Arranque extends StatefulWidget {
  const Arranque({
    super.key,
    required this.gestor,
    required this.app,
    this.esGoogle = false,
    this.alCerrarSesion,
  });

  final GestorClave gestor;
  final Widget app;

  /// SEG-19: si la sesión es Google, la recuperación se guía también
  /// hacia Drive/cerrar sesión, no solo hacia la contraseña local.
  final bool esGoogle;
  final Future<void> Function()? alCerrarSesion;

  @override
  State<Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<Arranque> {
  late Future<EstadoClave> _estado = widget.gestor.estado();
  final _pw = TextEditingController();
  String? _error;
  bool _ocupado = false;
  bool _ver = false;

  @override
  void dispose() {
    _pw.clear(); // SEG-14
    _pw.dispose();
    super.dispose();
  }

  Future<void> _recuperar() async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final ok = await widget.gestor.recuperar(_pw.text);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      if (ok) {
        _estado = widget.gestor.estado();
      } else {
        _error = 'Contraseña incorrecta.';
      }
    });
  }

  Future<void> _empezarDeCero() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Empezar sin estos datos?'),
        content: const Text(
          'Los datos no se borran: se apartan en una carpeta '
          'interna por si recuperas la contraseña más adelante.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_empezar_cero'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Empezar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.gestor.empezarDeCero();
    if (mounted) setState(() => _estado = widget.gestor.estado());
  }

  Future<void> _borrarDefinitivamente() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar definitivamente?'),
        content: const Text(
          'Se borrarán los datos cifrados de esta sesión en este '
          'dispositivo, su historial, instantáneas y apartados. No se '
          'puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_borrar_definitivamente'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.gestor.borrarDefinitivamente();
    if (mounted) setState(() => _estado = widget.gestor.estado());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EstadoClave>(
      future: _estado,
      builder: (context, s) {
        // UX2-01: error del futuro ≠ spinner infinito sin salida.
        if (s.hasError) {
          return Scaffold(
            body: EstadoError(
              key: const Key('error_recuperar_acceso'),
              accion: 'No se pudo comprobar tus datos protegidos',
              error: s.error,
              alReintentar: () {
                setState(() {
                  _estado = widget.gestor.estado();
                });
              },
            ),
          );
        }
        final e = s.data;
        if (e == null) {
          return const Scaffold(
            body: EstadoCarga(mensaje: 'Comprobando tus datos protegidos…'),
          );
        }
        if (e == EstadoClave.lista ||
            e == EstadoClave.sinDatos ||
            e == EstadoClave.bloqueadaPorContrasena) {
          return widget.app;
        }
        final c = Carpeta.perfil;
        final requiere = e == EstadoClave.requiereContrasena;
        final temporal = e == EstadoClave.errorTemporal;
        return Scaffold(
          backgroundColor: c.fondoInterior,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 24),
                Icon(
                  requiere ? Icons.cloud_done_rounded : Icons.lock_rounded,
                  size: 72,
                  color: c.colorOscuro,
                ),
                const SizedBox(height: 16),
                Text(
                  requiere
                      ? 'Recupera tus datos'
                      : temporal
                          ? 'No se pudo abrir la clave'
                          : 'Datos protegidos',
                  key: const Key('titulo_recuperar'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  requiere
                      ? 'Hay datos cifrados protegidos con la contraseña de tus copias. '
                          'Escríbela para abrirlos en este dispositivo.'
                      : temporal
                          ? 'El almacén seguro del dispositivo no respondió. Tus '
                              'datos están intactos y no se ha creado ninguna '
                              'clave nueva. Reinténtalo.'
                          : 'Hay datos cifrados de una instalación anterior, pero no hay '
                              'clave ni copia de la clave en este dispositivo. Si tienes una '
                              'copia .nutriapp, restáurala desde Ajustes tras empezar.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                if (requiere) ...[
                  TextField(
                    key: const Key('contrasena_recuperar'),
                    controller: _pw,
                    obscureText: !_ver,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Contraseña de la copia exportada',
                      errorText: _error,
                      suffixIcon: IconButton(
                        key: const Key('ojo_recuperar'),
                        tooltip:
                            _ver ? 'Ocultar contraseña' : 'Mostrar contraseña',
                        icon: Icon(_ver
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                        onPressed: () => setState(() => _ver = !_ver),
                      ),
                    ),
                    onSubmitted: (_) => _recuperar(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('boton_recuperar'),
                    onPressed: _ocupado ? null : _recuperar,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: c.colorOscuro,
                    ),
                    child: _ocupado
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text('RECUPERAR MIS DATOS'),
                  ),
                ],
                if (temporal) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('boton_reintentar_clave'),
                    onPressed: _ocupado
                        ? null
                        : () => setState(
                              () => _estado = widget.gestor.estado(),
                            ),
                    child: const Text('Reintentar'),
                  ),
                ],
                if (widget.esGoogle) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Estás en tu cuenta Google: si tienes copia en Drive, '
                    'puedes empezar y restaurarla desde Ajustes → Copia de '
                    'seguridad. Cerrar sesión no borra la copia de Drive.',
                    key: Key('guia_recuperacion_google'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5),
                  ),
                  if (widget.alCerrarSesion != null)
                    TextButton(
                      key: const Key('cerrar_sesion_recuperacion'),
                      onPressed: _ocupado
                          ? null
                          : () async {
                              await widget.alCerrarSesion!();
                              if (mounted) {
                                setState(
                                    () => _estado = widget.gestor.estado());
                              }
                            },
                      child: const Text('Cerrar sesión de Google'),
                    ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Si empiezas sin estos datos, se apartan durante 30 días '
                  'y luego se borran. También puedes borrarlos ahora '
                  'definitivamente.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5),
                ),
                TextButton(
                  key: const Key('boton_empezar_cero'),
                  onPressed: _ocupado ? null : _empezarDeCero,
                  child: const Text('Empezar sin estos datos'),
                ),
                TextButton(
                  key: const Key('boton_borrar_definitivamente'),
                  onPressed: _ocupado ? null : _borrarDefinitivamente,
                  child: const Text('Borrar estos datos definitivamente'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';
import '../widgets/estado_async.dart';
import '../widgets/errores_usuario.dart';

import '../../application/identidad/servicio_acceso_local.dart';
import '../../application/identidad/servicio_cuenta.dart';
import '../tema/carpetas.dart';
import 'privacidad.dart';

/// Puerta de acceso: usuario y contraseña locales, o Continuar con Google.
class PantallaAccesoLocal extends StatefulWidget {
  const PantallaAccesoLocal({
    super.key,
    required this.acceso,
    required this.crear,
    this.cuenta,
    this.avisoGoogle,
    required this.alEntrar,
  });

  final ServicioAccesoLocal acceso;
  final bool crear;
  final ServicioCuenta? cuenta;
  final String? avisoGoogle;
  final VoidCallback alEntrar;

  @override
  State<PantallaAccesoLocal> createState() => _PantallaAccesoLocalState();
}

class _PantallaAccesoLocalState extends State<PantallaAccesoLocal> {
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();
  String? _error;
  bool _ocupado = false;

  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    _confirmacion.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      if (widget.crear) {
        if (_contrasena.text != _confirmacion.text) {
          setState(() => _error = 'Las contraseñas no coinciden.');
          return;
        }
        try {
          await widget.acceso.crear(_usuario.text, _contrasena.text);
        } on DatosExistentesSinCredencial {
          if (!mounted) return;
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Ya hay datos en este dispositivo'),
              content: const Text(
                'No tenían contraseña de acceso local. Si son tus datos, '
                'la contraseña que acabas de escribir pasará a proteger '
                'su clave de cifrado. Sin ella no podrás abrirlos y no '
                'habrá recuperación.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  key: const Key('confirmar_crear_sobre_datos'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Son mis datos'),
                ),
              ],
            ),
          );
          if (ok != true) return;
          await widget.acceso.crear(
            _usuario.text,
            _contrasena.text,
            confirmarDatosExistentes: true,
          );
        }
        _contrasena.clear();
        _confirmacion.clear();
        widget.alEntrar();
        return;
      }
      final ok = await widget.acceso.entrar(_usuario.text, _contrasena.text);
      if (!ok) {
        setState(() => _error = 'Usuario o contraseña incorrectos.');
        return;
      }
      _contrasena.clear();
      widget.alEntrar();
    } on ArgumentError catch (e) {
      setState(() => _error = mensajeErrorUsuario(e, 'Datos no válidos'));
    } on Object catch (e) {
      setState(() =>
          _error = mensajeErrorUsuario(e, 'No se pudo completar el acceso'));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _google() async {
    final cuenta = widget.cuenta;
    if (cuenta == null) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      if (!await cuenta.googleDisponible()) {
        setState(
          () => _error =
              'El acceso con Google no está configurado en esta instalación. '
                  'Puedes entrar con usuario y contraseña, sin conexión.',
        );
        return;
      }
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Continuar con Google'),
          content: const Text(
            'Se abrirá tu sesión con Firebase Authentication: Google y '
            'Firebase reciben tu identificador, correo y nombre, no tus '
            'datos de salud. No se pide permiso de Drive ahora; la copia '
            'en Drive es opcional y se activa después en Ajustes, con '
            'tu frase de copia. Tus datos locales no se mezclan con los '
            'de la cuenta.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('confirmar_google'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await cuenta.continuarConGoogle();
      widget.alEntrar();
    } on Object catch (e) {
      setState(() =>
          _error = mensajeErrorUsuario(e, 'No se pudo completar el acceso'));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Carpeta.perfil;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  widget.crear
                      ? 'Crea tu usuario y contraseña'
                      : 'Entra en NUTRIAPP',
                  key: const Key('titulo_acceso_local'),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: c.colorOscuro,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.crear
                      ? 'El modo local guarda tus datos cifrados en este dispositivo. '
                          'La contraseña envuelve la clave de cifrado: sin ella no '
                          'se pueden abrir tus datos y no hay recuperación.'
                      : 'Introduce el usuario y la contraseña de este dispositivo. '
                          'La contraseña abre la clave de cifrado de tus datos locales.',
                  style: const TextStyle(fontSize: 13.5, height: 1.35),
                ),
                if (widget.avisoGoogle != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    widget.avisoGoogle!,
                    key: const Key('aviso_google_no_restaurado'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF8A3B12),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  key: const Key('campo_usuario_local'),
                  controller: _usuario,
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Usuario'),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('campo_contrasena_local'),
                  controller: _contrasena,
                  autofillHints: const [AutofillHints.password],
                  obscureText: true,
                  textInputAction: widget.crear
                      ? TextInputAction.next
                      : TextInputAction.done,
                  decoration: const InputDecoration(labelText: 'Contraseña'),
                ),
                if (widget.crear) ...[
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('campo_confirmacion_local'),
                    controller: _confirmacion,
                    autofillHints: const [AutofillHints.newPassword],
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Repite la contraseña',
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    key: const Key('error_acceso_local'),
                    style: const TextStyle(
                      color: Color(0xFFB3261E),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('boton_acceso_local'),
                  onPressed: _ocupado ? null : _enviar,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: c.colorOscuro,
                  ),
                  child: Text(widget.crear ? 'Crear acceso local' : 'Entrar'),
                ),
                TextButton(
                  key: const Key('ver_privacidad'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PantallaPrivacidad(),
                    ),
                  ),
                  child: const Text('Privacidad y tus datos'),
                ),
                if (widget.cuenta != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('acceso_continuar_google'),
                    onPressed: _ocupado ? null : _google,
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Continuar con Google'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Decide si hay que pedir el acceso local antes de abrir el armazón.
class PuertaAcceso extends StatefulWidget {
  const PuertaAcceso({
    super.key,
    required this.app,
    this.acceso,
    this.cuenta,
    this.omitir = false,
  });

  final Widget app;
  final ServicioAccesoLocal? acceso;
  final ServicioCuenta? cuenta;
  final bool omitir;

  @override
  State<PuertaAcceso> createState() => _PuertaAccesoState();
}

class _PuertaAccesoState extends State<PuertaAcceso>
    with WidgetsBindingObserver {
  bool _cargando = true;
  bool _listo = false;
  bool _crear = false;
  String? _avisoGoogle;
  String? _error;
  DateTime? _enSegundoPlano;

  static const rebloqueo = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.cuenta?.sesionNotifier.addListener(_resolver);
    widget.acceso?.estadoDesbloqueo.addListener(_resolver);
    _resolver();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.cuenta?.sesionNotifier.removeListener(_resolver);
    widget.acceso?.estadoDesbloqueo.removeListener(_resolver);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.hidden) {
      _enSegundoPlano = DateTime.now();
    }
    if (estado == AppLifecycleState.resumed) {
      final desde = _enSegundoPlano;
      _enSegundoPlano = null;
      final cuenta = widget.cuenta;
      if (desde != null &&
          DateTime.now().difference(desde) >= rebloqueo &&
          (cuenta == null || !cuenta.sesion.esGoogle)) {
        widget.acceso?.bloquear();
      }
    }
  }

  Future<void> _resolver() async {
    try {
      await _resolverInterno();
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = mensajeErrorUsuario(e, 'No se pudo completar el acceso');
          _cargando = false;
          _listo = false;
        });
      }
    }
  }

  Future<void> _resolverInterno() async {
    if (widget.omitir || widget.acceso == null) {
      if (mounted) {
        setState(() {
          _listo = true;
          _cargando = false;
        });
      }
      return;
    }
    final cuenta = widget.cuenta;
    if (cuenta != null) {
      final sesion = await cuenta.iniciar();
      if (sesion.esGoogle) {
        if (mounted) {
          setState(() {
            _listo = true;
            _cargando = false;
          });
        }
        return;
      }
      if (cuenta.googleNoRestaurado) {
        _avisoGoogle =
            'No se pudo restaurar la sesión de Google. Tus datos de esa cuenta '
            'siguen guardados. Entra en modo local o reintenta cuando Firebase esté disponible.';
      }
    }
    await widget.acceso!.prepararArranque();
    final hay = await widget.acceso!.hayCredencial();
    if (!mounted) return;
    if (hay && widget.acceso!.desbloqueado) {
      setState(() {
        _listo = true;
        _cargando = false;
      });
      return;
    }
    setState(() {
      _crear = !hay;
      _listo = false;
      _cargando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_listo) return widget.app;
    final acceso = widget.acceso;
    if (_error != null) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_error!, key: const Key('error_puerta_acceso')),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('reintentar_puerta'),
                  onPressed: () {
                    setState(() {
                      _error = null;
                      _cargando = true;
                    });
                    _resolver();
                  },
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_cargando || acceso == null) {
      return const Scaffold(
          body: EstadoCarga(mensaje: 'Comprobando tu acceso…'));
    }
    return PantallaAccesoLocal(
      acceso: acceso,
      crear: _crear,
      cuenta: widget.cuenta,
      avisoGoogle: _avisoGoogle,
      alEntrar: () => setState(() => _listo = true),
    );
  }
}

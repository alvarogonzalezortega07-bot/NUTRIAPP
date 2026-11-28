import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../application/actualizacion/servicio_actualizacion.dart';
import '../../application/copias/servicio_copias.dart';
import '../tema/carpetas.dart';
import '../tema/version.dart';
import 'ajustes_extra.dart';
import 'preparacion.dart';
import '../../application/sistema/servicio_sistema.dart';
import '../../application/ajustes/servicio_ajustes.dart';
import '../../application/clinico/servicio_clinico.dart';

/// Ajustes. Incluye las copias de seguridad cifradas (crear, verificar y
/// restaurar). Devuelve `true` al cerrarse si se han restaurado datos.
class PantallaAjustes extends StatefulWidget {
  const PantallaAjustes(
      {super.key, required this.copias, this.actualizacion, this.ajustes, this.clinico, this.sistema});

  final ServicioCopias copias;
  final ServicioAjustes? ajustes;
  final ServicioClinico? clinico;
  final ServicioSistema? sistema;

  /// Diagnóstico de las actualizaciones automáticas (sin avisos en la app).
  final ServicioActualizacion? actualizacion;

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  DateTime? _ultima;
  bool? _automatica;
  bool _ocupado = false;
  bool _restaurado = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final u = await widget.copias.ultimaCopia();
    final a = await widget.copias.gestor?.protegida();
    if (mounted) {
      setState(() {
        _ultima = u;
        _automatica = a;
      });
    }
  }

  String _fecha(DateTime f) {
    String d(int n) => n.toString().padLeft(2, '0');
    return '${d(f.day)}/${d(f.month)}/${f.year} a las ${d(f.hour)}:${d(f.minute)}';
  }

  Future<String?> _pedirContrasena({required bool nueva}) {
    final a = TextEditingController();
    final b = TextEditingController();
    String? error;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(nueva ? 'Contraseña de la copia' : 'Contraseña de la copia'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (nueva)
                const Text(
                    'Protege la copia con una contraseña. Guárdala en lugar '
                    'seguro: sin ella no se puede recuperar la copia.',
                    style: TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              TextField(
                key: const Key('contrasena_copia'),
                controller: a,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña'),
              ),
              if (nueva) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const Key('contrasena_copia_2'),
                  controller: b,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Repite la contraseña'),
                ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!,
                      key: const Key('error_contrasena'),
                      style: const TextStyle(color: Color(0xFFC62828))),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              key: const Key('confirmar_contrasena'),
              onPressed: () {
                final e = nueva
                    ? widget.copias.validarContrasena(a.text, b.text)
                    : (a.text.isEmpty ? 'Escribe la contraseña.' : null);
                if (e != null) {
                  set(() => error = e);
                } else {
                  Navigator.pop(ctx, a.text);
                }
              },
              child: const Text('Aceptar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _crear() async {
    final pw = await _pedirContrasena(nueva: true);
    if (pw == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    try {
      final r = await widget.copias.crearYExportar(pw);
      m.showSnackBar(SnackBar(
          content: Text(r.esValido
              ? 'Copia verificada: ${r.valor}. Guárdala en Google Drive o en otro lugar seguro.'
              : r.errores.first.mensaje)));
      await _cargar();
    } on Exception catch (e) {
      m.showSnackBar(SnackBar(content: Text('No se pudo crear la copia: $e')));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _restaurar() async {
    final m = ScaffoldMessenger.of(context);
    final bytes = await widget.copias.canal.importar();
    if (bytes == null || !mounted) return;
    final pw = await _pedirContrasena(nueva: false);
    if (pw == null || !mounted) return;
    setState(() => _ocupado = true);
    final r = await widget.copias.abrir(bytes, pw);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!r.esValido) {
      m.showSnackBar(SnackBar(content: Text(r.errores.first.mensaje)));
      return;
    }
    final c = r.valor!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Restaurar esta copia?'),
        content: Text('Copia del ${_fecha(c.creada)} con '
            '${c.documentos.length} documentos. Los datos con el mismo nombre '
            'en este dispositivo se reemplazarán por los de la copia; el resto '
            'se conserva.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              key: const Key('confirmar_restaurar'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restaurar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final n = await widget.copias.restaurar(c);
    _restaurado = true;
    m.showSnackBar(SnackBar(content: Text('Restaurados $n documentos.')));
  }

  @override
  Widget build(BuildContext context) {
    final c = Carpeta.perfil;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _restaurado);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFEAF6FC),
        appBar: AppBar(title: const Text('AJUSTES'), backgroundColor: const Color(0xFF082E50), foregroundColor: Colors.white),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              key: const Key('seccion_copias'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(colors: [Color(0xFF176B91), Color(0xFF082E50)]),
                border: Border.all(color: const Color(0xFF75EFFF), width: 1.5),
                boxShadow: [
                  BoxShadow(
                      color: c.colorOscuro.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 8)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(children: [
                    Icon(Icons.shield_rounded, color: Colors.white, size: 30),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('COPIAS DE SEGURIDAD',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 17)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (_automatica != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _automatica!
                                ? '☁️ Copia automática: ACTIVA'
                                : '☁️ Copia automática: INACTIVA',
                            key: const Key('estado_copia_auto'),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'No tienes que hacer nada: cada cambio guarda al '
                            'instante una versión cifrada de tus datos en el '
                            'dispositivo (se conservan las 10 últimas de cada '
                            'apartado). Además, Android sube la carpeta cifrada '
                            'a tu cuenta de Google automáticamente (con Wi-Fi y '
                            'cargando) y, al instalar la app en una tablet nueva '
                            'con la misma cuenta, tus datos vuelven solos.',
                            style: TextStyle(color: Colors.white, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    _ultima == null
                        ? 'Aún no has hecho ninguna copia.'
                        : 'Última copia: ${_fecha(_ultima!)}',
                    key: const Key('estado_copia'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Incluye todos tus datos: perfil, todas las versiones de tus '
                    'dietas, marcas de la compra y lo que añadas en el futuro. Se '
                    'cifra con tu contraseña (AES-256) y puedes guardarla en '
                    'Google Drive, en Archivos o enviártela por correo.',
                    style: TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  if (kIsWeb)
                    const Text('No disponible en la vista previa web (no guarda datos).',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))
                  else ...[
                    FilledButton.icon(
                      key: const Key('boton_crear_copia'),
                      onPressed: _ocupado ? null : _crear,
                      icon: const Icon(Icons.backup_rounded),
                      label: const Text('CREAR COPIA CIFRADA'),
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: c.colorOscuro,
                          minimumSize: const Size.fromHeight(50)),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('boton_restaurar_copia'),
                      onPressed: _ocupado ? null : _restaurar,
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('RESTAURAR UNA COPIA'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white, width: 1.6),
                          minimumSize: const Size.fromHeight(50)),
                    ),
                  ],
                  if (_ocupado)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(color: Colors.white),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const ListTile(
              key: Key('version_instalada'),
              leading: Icon(Icons.info_rounded),
              title: Text('Versión instalada'),
              subtitle: Text('NUTRIAPP $versionApp · iconos 3D propios (Blender)'),
            ),
            if (widget.actualizacion != null)
              _DiagnosticoActualizacion(servicio: widget.actualizacion!),
            if (widget.sistema != null && widget.ajustes != null)
              ListTile(
                key: const Key('ajuste_preparacion'),
                leading: const Icon(Icons.rocket_launch_rounded),
                title: const Text('Preparación automática'),
                subtitle: const Text('Actualizarse sola y Gemma lista en segundo plano'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => PantallaPreparacion(
                        sistema: widget.sistema!, ajustes: widget.ajustes!, clinico: widget.clinico))),
              ),
            if (widget.ajustes != null)
              ListTile(
                key: const Key('ajuste_texto'),
                leading: const Icon(Icons.text_fields_rounded),
                title: const Text('Tamaño de texto'),
                subtitle: const Text('Accesibilidad: se aplica en toda la app'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => PantallaTamanoTexto(ajustes: widget.ajustes!))),
              ),
            if (widget.clinico != null)
              ListTile(
                key: const Key('ajuste_ia'),
                leading: const Icon(Icons.memory_rounded),
                title: const Text('IA local (Gemma 4)'),
                subtitle: const Text('Estado, descarga y prueba de rendimiento'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => PantallaIaLocal(clinico: widget.clinico!))),
              ),
            ListTile(
              key: const Key('ajuste_diagnostico'),
              leading: const Icon(Icons.bug_report_rounded),
              title: const Text('Diagnóstico'),
              subtitle: const Text('Informe técnico para copiar y enviar'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => PantallaDiagnostico(
                      clinico: widget.clinico, actualizacion: widget.actualizacion))),
            ),
          ],
        ),
      ),
    );
  }
}


/// Estado de las actualizaciones automáticas, en letra pequeña (solo aquí).
class _DiagnosticoActualizacion extends StatefulWidget {
  const _DiagnosticoActualizacion({required this.servicio});
  final ServicioActualizacion servicio;

  @override
  State<_DiagnosticoActualizacion> createState() => _DiagnosticoActualizacionState();
}

class _DiagnosticoActualizacionState extends State<_DiagnosticoActualizacion>
    with WidgetsBindingObserver {
  String? _sistema;
  bool? _permiso;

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

  // Al volver de la pantalla de Android se refresca el estado del permiso.
  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed) _leer();
  }

  Future<void> _leer() async {
    final i = widget.servicio.instalador;
    try {
      final d = await i.diagnostico();
      final p = await i.permisoConcedido();
      if (mounted) {
        setState(() {
          _sistema = d;
          _permiso = p;
        });
      }
    } on Object {
      // Web o pruebas: sin diagnóstico del sistema.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servicio;
    final h = s.ultimaComprobacion;
    String dos(int n) => n.toString().padLeft(2, '0');
    final lineas = [
      if (!s.instalador.nativo) ...[
        'Estado: ${switch (s.fase) {
          FaseActualizacion.desactivada => 'desactivadas en esta compilación',
          FaseActualizacion.alDia => 'al día',
          FaseActualizacion.descargando => 'descargando v${s.disponible?.build} (${s.progreso ?? 0} %)',
          FaseActualizacion.lista => 'v${s.disponible?.build} lista: se instala al salir',
          FaseActualizacion.requiereToque => 'v${s.disponible?.build}: Android pide confirmar',
          FaseActualizacion.error => 'incidencia',
        }}',
        if (h != null) 'Última comprobación: ${dos(h.hour)}:${dos(h.minute)} · publicada: v${s.ultimaPublicada ?? '?'}',
      ],
      if (s.ultimoError != null) 'Detalle: ${s.ultimoError}',
      if (_sistema != null) _sistema!,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
        key: const Key('diagnostico_actualizacion'),
        leading: Icon(_permiso == false ? Icons.gpp_maybe_rounded : Icons.verified_user_rounded,
            color: _permiso == false ? const Color(0xFFE5384F) : const Color(0xFF14A05A)),
        title: Text(_permiso == false
            ? 'Actualizaciones automáticas: falta 1 permiso'
            : 'Actualizaciones automáticas: activas'),
        subtitle: Text(lineas.join('\n'), style: const TextStyle(fontSize: 11.5)),
      ),
      if (_permiso == false)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: FilledButton.icon(
            key: const Key('boton_permiso_actualizar'),
            onPressed: () => s.instalador.pedirPermiso(),
            icon: const Icon(Icons.security_update_good_rounded),
            label: const Text('ACTIVAR: «PERMITIR DE ESTA FUENTE»'),
          ),
        ),
    ]);
  }
}

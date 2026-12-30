import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ai/errores_ia.dart';
import '../../ai/motor_analisis.dart';
import '../../application/actualizacion/servicio_actualizacion.dart';
import '../../application/ajustes/servicio_ajustes.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../tema/version.dart';
import '../widgets/estilo.dart';

/// Tamaño de texto (accesibilidad): se aplica al instante y se guarda.
class PantallaTamanoTexto extends StatelessWidget {
  const PantallaTamanoTexto({super.key, required this.ajustes});
  final ServicioAjustes ajustes;

  static final _nombres = <double, String>{
    0.9: 'Pequeño',
    1.0: 'Normal',
    1.15: 'Grande',
    1.3: 'Muy grande',
    1.4: 'Máximo',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TAMAÑO DE TEXTO')),
      body: ValueListenableBuilder<double>(
        valueListenable: ajustes.escalaTexto,
        builder: (context, e, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorSuperficieFicha,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vista previa',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Desayuno · Avena con yogur natural y fresas (350 kcal).',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Texto secundario de ejemplo',
                    style: TextStyle(color: colorTextoPanelSecundario),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final x in ServicioAjustes.escalas)
              Card(
                color: colorSuperficieFicha,
                child: ListTile(
                  key: Key('escala_$x'),
                  leading: Icon(
                    e == x
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: const Color(0xFF14A05A),
                  ),
                  title: Text(
                    _nombres[x]!,
                    style: TextStyle(fontSize: 16 * x / e),
                  ),
                  trailing: Text('${(x * 100).round()} %'),
                  onTap: () => ajustes.cambiarEscala(x),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Estado de Gemma 4 en el dispositivo y prueba de rendimiento real.
class PantallaIaLocal extends StatefulWidget {
  const PantallaIaLocal({super.key, required this.clinico});
  final ServicioClinico clinico;

  @override
  State<PantallaIaLocal> createState() => _PantallaIaLocalState();
}

class _PantallaIaLocalState extends State<PantallaIaLocal> {
  InfoIa? _info;
  Timer? _t;
  bool _probando = false;
  String? _prueba;

  @override
  void initState() {
    super.initState();
    unawaited(_leer());
    _programarSondeo();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  int _sondeosSinCambio = 0;
  String? _huellaInfo;

  /// UX-20: sondeo con backoff (2 s → 30 s) mientras nada cambia;
  /// vuelve a 2 s en cuanto el estado se mueve.
  void _programarSondeo() {
    _t?.cancel();
    final espera = switch (_sondeosSinCambio) {
      0 || 1 => const Duration(seconds: 2),
      2 || 3 => const Duration(seconds: 5),
      4 || 5 => const Duration(seconds: 10),
      _ => const Duration(seconds: 30),
    };
    _t = Timer(espera, () async {
      await _leer();
      if (mounted) _programarSondeo();
    });
  }

  Future<void> _leer() async {
    try {
      final i = await widget.clinico.ia.info();
      final huella = '${i.estado}|${i.progreso}|${i.modelo}';
      if (huella == _huellaInfo) {
        _sondeosSinCambio++;
      } else {
        _huellaInfo = huella;
        _sondeosSinCambio = 0;
      }
      if (mounted) setState(() => _info = i);
    } on Object {
      _sondeosSinCambio++;
      // Plataforma sin IA local.
    }
  }

  Future<void> _probar() async {
    setState(() {
      _probando = true;
      _prueba = null;
    });
    final r = Stopwatch()..start();
    try {
      final t = await widget.clinico.ia.redactar(
        'Responde en una sola frase corta en español: ¿estás lista para analizar informes clínicos?',
      );
      r.stop();
      _prueba =
          'Respuesta en ${(r.elapsedMilliseconds / 1000).toStringAsFixed(1).replaceAll('.', ',')} s:\n«${t.trim()}»';
    } on Object catch (e) {
      _prueba = 'No se pudo completar la prueba: ${mensajeIaParaUsuario(e)}';
    }
    if (mounted) setState(() => _probando = false);
  }

  @override
  Widget build(BuildContext context) {
    final i = _info;
    final prep = widget.clinico.preparacionIa;
    final (icono, estado) = switch (i?.estado) {
      EstadoIa.lista => (
          Icons.psychology_rounded,
          'Lista y comprobada; se libera tras 3 min sin uso',
        ),
      EstadoIa.disponible => (
          Icons.psychology_rounded,
          'Descarga comprobada; falta la prueba de arranque',
        ),
      EstadoIa.descargando => (
          Icons.download_rounded,
          'Descargando la IA local (${i?.progreso ?? prep ?? 0} %)',
        ),
      EstadoIa.noInstalada => (
          Icons.download_rounded,
          'La descarga empieza sola al entrar en la app',
        ),
      EstadoIa.verificando => (
          Icons.verified_rounded,
          'Comprobando que la descarga es auténtica',
        ),
      EstadoIa.cargando => (
          Icons.hourglass_top_rounded,
          'Preparando la IA local',
        ),
      EstadoIa.sinConexion => (
          Icons.signal_cellular_alt_rounded,
          'Sin conexión: la descarga se reanudará sola donde se quedó',
        ),
      EstadoIa.sinEspacio => (
          Icons.storage_rounded,
          i?.detalle ?? 'Espacio insuficiente para la IA local',
        ),
      EstadoIa.error => (
          Icons.warning_amber_rounded,
          i?.detalle ?? 'Incidencia: se reintenta sola'
        ),
      EstadoIa.enPausa => (
          Icons.pause_circle_rounded,
          'Descarga en pausa; continúa donde se quedó',
        ),
      EstadoIa.noDisponible => (
          Icons.block_rounded,
          'No disponible en este dispositivo'
        ),
      null => (Icons.hourglass_top_rounded, 'Consultando…'),
    };
    final lista = i?.estado == EstadoIa.lista;
    final pct = i?.estado == EstadoIa.descargando
        ? (i?.progreso ?? prep ?? 0) / 100
        : (lista ? 1.0 : null);
    return Scaffold(
      appBar: AppBar(title: const Text('IA LOCAL · GEMMA 4')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            key: const Key('estado_gemma'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2F46D6), Color(0xFF7B2FF7)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icono, size: 34, color: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i?.modelo ?? 'Gemma 4',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            estado,
                            style: const TextStyle(color: Colors.white),
                          ),
                          if ((i?.estado == EstadoIa.descargando ||
                                  i?.estado == EstadoIa.sinConexion) &&
                              i?.detalle != null)
                            Text(
                              i!.detalle!,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (pct != null) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: pct,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.white,
                    backgroundColor: Colors.white24,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Dato(
            Icons.storage_rounded,
            'Tamaño del modelo',
            i?.tamanoGb == null
                ? '—'
                : '${i!.tamanoGb!.toStringAsFixed(2).replaceAll('.', ',')} GB',
          ),
          const _Dato(
            Icons.download_rounded,
            'Descarga',
            'La descarga (unos 3,66 GB) se hace en segundo plano, se reanuda tras cortes y se comprueba que es auténtica. Con datos móviles puede consumir tu tarifa.',
          ),
          const _Dato(
            Icons.push_pin_rounded,
            'Versión del modelo',
            'Versión fijada y comprobada. Se conserva al actualizar NUTRIAPP; puede volver a descargarse si cambias de variante o reinstalas.',
          ),
          _Dato(
              Icons.timer_rounded,
              'Tiempos medidos en este dispositivo',
              switch (i?.medicion) {
                null => 'Se miden en el primer uso real.',
                final m =>
                  'Carga ${(m.cargaMs / 1000).toStringAsFixed(1).replaceAll('.', ',')} s · primera respuesta '
                      '${(m.pruebaMs / 1000).toStringAsFixed(1).replaceAll('.', ',')} s',
              }),
          const _Dato(
            Icons.bolt_rounded,
            'Arranque',
            'La descarga empieza sola al entrar. Se conserva en el dispositivo y se libera de memoria tras 3 min sin uso.',
          ),
          if (i?.datosMoviles == true)
            const _Dato(
              Icons.signal_cellular_alt_rounded,
              'Datos móviles',
              'Estás usando datos móviles: la descarga ocupa unos 3,66 GB.',
            ),
          if (i?.restante != null)
            _Dato(
              Icons.timer_rounded,
              'Tiempo restante',
              '${i!.restante!.inMinutes} min aprox.',
            ),
          const _Dato(
            Icons.verified_rounded,
            'Lectura rápida',
            'Las analíticas se leen al instante; la IA local analiza lo clínico.',
          ),
          const _Dato(
            Icons.lock_rounded,
            'Privacidad',
            'El análisis es local: tus documentos no se envían a un servidor de IA. Solo salen del dispositivo si activas la copia en Drive o exportas/compartes un archivo.',
          ),
          const SizedBox(height: 6),
          FilledButton.icon(
            key: const Key('boton_probar_gemma'),
            onPressed: lista && !_probando ? _probar : null,
            icon: _probando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : const Icon(Icons.bolt_rounded),
            label: Text(
              _probando ? 'GEMMA ESTÁ RESPONDIENDO…' : 'PROBAR GEMMA AHORA',
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          if (i?.estado == EstadoIa.descargando)
            OutlinedButton(
              key: const Key('pausar_descarga_ajustes'),
              onPressed: () => unawaited(widget.clinico.ia.pausarDescarga()),
              child: const Text('PAUSAR DESCARGA'),
            ),
          if (i?.estado == EstadoIa.enPausa)
            FilledButton(
              key: const Key('reanudar_descarga_ajustes'),
              onPressed: () => unawaited(widget.clinico.ia.reanudarDescarga()),
              child: const Text('REANUDAR DESCARGA'),
            ),
          if (!lista)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'La prueba se activa cuando la IA local esté lista (descargada y comprobada).',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: colorTextoPanelSecundario,
                ),
              ),
            ),
          if (_prueba != null)
            Container(
              key: const Key('resultado_prueba_gemma'),
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: fondoSuave(const Color(0xFFF3EEFF)),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(_prueba!),
            ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.titulo, this.texto);
  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colorTextoPanelSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

/// SEG-13: el diagnóstico copiable no lleva nombres de archivo
/// clínicos, correos, rutas ni errores crudos. Se sustituyen por
/// marcadores antes de mostrar/copiar.
String sanitizarDiagnostico(String texto) {
  var t = texto;
  t = t.replaceAll(
    RegExp(r'[\w.\- ]+\.(pdf|jpe?g|png|webp|docx?|xlsx?|csv|txt|nutriapp)',
        caseSensitive: false),
    '[archivo]',
  );
  t = t.replaceAll(
    RegExp(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}'),
    '[correo]',
  );
  t = t.replaceAll(RegExp(r'(/[^\s:]+)+'), '[ruta]');
  return t;
}

/// Informe técnico (sin datos sanitarios) para copiar y enviar.
class PantallaDiagnostico extends StatefulWidget {
  const PantallaDiagnostico({super.key, this.clinico, this.actualizacion});
  final ServicioClinico? clinico;
  final ServicioActualizacion? actualizacion;

  @override
  State<PantallaDiagnostico> createState() => _PantallaDiagnosticoState();
}

class _PantallaDiagnosticoState extends State<PantallaDiagnostico> {
  String? _texto;

  @override
  void initState() {
    super.initState();
    unawaited(_generar());
  }

  Future<void> _generar() async {
    final l = <String>[
      'NUTRIAPP $versionApp',
      'Fecha: ${DateTime.now().toIso8601String()}',
    ];
    final a = widget.actualizacion;
    if (a != null) {
      try {
        l.add(
          '— Actualizaciones —\n${await a.instalador.diagnostico() ?? 'sin datos'}',
        );
      } on Object {
        l.add('— Actualizaciones — error al leer el estado.');
      }
    }
    final c = widget.clinico;
    if (c != null) {
      try {
        final i = await c.ia.info();
        final docs = await c.documentos();
        final m = i.medicion;
        l.add(
          '— IA local —\nModelo: ${i.modelo} · estado: ${i.estado.name} (${i.rotulo})'
          '${i.progreso == null ? '' : ' · ${i.progreso} %'}'
          '${m == null ? '' : '\nCarga: ${m.cargaMs} ms · comprobación: ${m.pruebaMs} ms · ${m.motor}'}',
        );
        l.add(
          '— Informes —\nDocumentos: ${docs.length} · '
          'analizados: ${docs.where((d) => d.completo).length}',
        );
        if (c.avisos.isNotEmpty) {
          l.add('Avisos: ${c.avisos.length} (sin detalle clínico)');
        }
      } on Object {
        l.add('— IA local — error al leer el estado.');
      }
    }
    if (mounted) {
      setState(() => _texto = sanitizarDiagnostico(l.join('\n\n')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _texto;
    return Scaffold(
      appBar: AppBar(title: const Text('DIAGNÓSTICO')),
      body: t == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  key: const Key('texto_diagnostico'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorSuperficieFicha,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SelectableText(
                    t,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('boton_copiar_diagnostico'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: t));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Diagnóstico copiado')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('COPIAR PARA ENVIAR'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sin datos sanitarios ni nombres de archivo. Revísalo antes de enviarlo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorTextoPanelSecundario,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Avatar de la cuenta en Ajustes (extraído de ajustes.dart, QA-22).
class AvatarCuenta extends StatelessWidget {
  const AvatarCuenta({super.key, required this.nombre, required this.alPulsar});
  final String nombre;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final partes =
        nombre.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final ini = partes.isEmpty
        ? ''
        : partes.take(2).map((x) => x[0].toUpperCase()).join();
    return Semantics(
      button: true,
      label: 'Perfil de la cuenta',
      excludeSemantics: true,
      onTap: alPulsar,
      child: InkWell(
        key: const Key('boton_cuenta'),
        onTap: alPulsar,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF0E3478), Color(0xFF1252C4)],
            ),
            border: Border.all(color: neonCian, width: 2),
            boxShadow: [
              BoxShadow(color: neonCian.withValues(alpha: 0.5), blurRadius: 10),
            ],
          ),
          child: ini.isEmpty
              ? const Icon(Icons.person_rounded, color: Colors.white)
              : Text(
                  ini,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
        ),
      ),
    );
  }
}

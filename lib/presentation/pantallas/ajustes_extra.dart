import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ai/errores_ia.dart';
import '../../ai/motor_analisis.dart';
import '../../application/actualizacion/servicio_actualizacion.dart';
import '../../application/ajustes/servicio_ajustes.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../tema/carpetas.dart';
import '../tema/version.dart';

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
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vista previa',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Desayuno · Avena con yogur natural y fresas (350 kcal).',
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Texto secundario de ejemplo',
                    style: TextStyle(color: ColoresApp.textoSecundario),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final x in ServicioAjustes.escalas)
              Card(
                color: Colors.white,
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
    _leer();
    _t = Timer.periodic(const Duration(seconds: 2), (_) => _leer());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _leer() async {
    try {
      final i = await widget.clinico.ia.info();
      if (mounted) setState(() => _info = i);
    } on Object {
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
          '✅ Respuesta en ${(r.elapsedMilliseconds / 1000).toStringAsFixed(1)} s:\n«${t.trim()}»';
    } on Object catch (e) {
      _prueba = '⚠️ No se pudo completar la prueba: ${mensajeIaParaUsuario(e)}';
    }
    if (mounted) setState(() => _probando = false);
  }

  @override
  Widget build(BuildContext context) {
    final i = _info;
    final prep = widget.clinico.preparacionIa;
    final (emoji, estado) = switch (i?.estado) {
      EstadoIa.lista => (
          '🧠',
          'Lista: descargada y comprobada; se libera tras 3 min sin uso',
        ),
      EstadoIa.disponible => (
          '🧠',
          'Archivo verificado; falta la inferencia de comprobación',
        ),
      EstadoIa.descargando => (
          '📥',
          'Descargando el modelo (${i?.progreso ?? prep ?? 0} %)',
        ),
      EstadoIa.noInstalada => (
          '📥',
          'La descarga empieza sola al entrar en la app',
        ),
      EstadoIa.verificando => (
          '🔎',
          'Verificando la huella SHA-256 del modelo',
        ),
      EstadoIa.cargando => (
          '⏳',
          'Cargando el modelo para la comprobación o una tarea',
        ),
      EstadoIa.sinConexion => (
          '📶',
          'Sin conexión: la descarga se reanudará sola donde se quedó',
        ),
      EstadoIa.sinEspacio => (
          '💾',
          i?.detalle ?? 'Espacio insuficiente para el modelo',
        ),
      EstadoIa.error => ('⚠️', i?.detalle ?? 'Incidencia: se reintenta sola'),
      EstadoIa.enPausa => (
          '⏸️',
          'Descarga en pausa; los bytes recibidos se conservan',
        ),
      EstadoIa.noDisponible => ('🚫', 'No disponible en este dispositivo'),
      null => ('⏳', 'Consultando…'),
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
                    Text(emoji, style: const TextStyle(fontSize: 34)),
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
            '💾',
            'Tamaño del modelo',
            i?.tamanoGb == null
                ? '—'
                : '${i!.tamanoGb!.toStringAsFixed(2)} GB desde Hugging Face',
          ),
          const _Dato(
            '📥',
            'Descarga',
            'Se descarga desde Hugging Face (unos 3,66 GB). Android la hace en segundo plano, se reanuda tras cortes y se verifica con SHA-256. Con datos móviles puede consumir tu tarifa.',
          ),
          const _Dato(
            '📌',
            'Versión del modelo',
            'Revisión fijada y huella SHA-256 comprobada. Se conserva al actualizar NUTRIAPP; puede volver a descargarse si cambias de variante o reinstalas.',
          ),
          _Dato(
              '⏱️',
              'Tiempos medidos en este dispositivo',
              switch (i?.medicion) {
                null => 'Se miden en el primer uso real.',
                final m =>
                  'Carga ${(m.cargaMs / 1000).toStringAsFixed(1)} s · primera inferencia '
                      '${(m.pruebaMs / 1000).toStringAsFixed(1)} s · ${m.motor}',
              }),
          _Dato(
            '⚡',
            'Arranque',
            'La descarga empieza sola al entrar. Variante activa: ${i?.modelo ?? 'Gemma 4 E4B'}. El archivo permanece en disco y la RAM se libera tras 3 min sin uso.',
          ),
          if (i?.datosMoviles == true)
            const _Dato(
              '📶',
              'Datos móviles',
              'Estás usando datos móviles: la descarga de Gemma ocupa unos 3,66 GB.',
            ),
          if (i?.restante != null)
            _Dato(
              '⏱️',
              'Tiempo restante',
              '${i!.restante!.inMinutes} min aprox.',
            ),
          const _Dato(
            '🔎',
            'Lectura rápida',
            'Las analíticas se leen al instante con el motor; Gemma solo analiza lo clínico.',
          ),
          const _Dato(
            '🔒',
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
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'La prueba se activa cuando Gemma esté Lista (descargada y comprobada).',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: ColoresApp.textoSecundario,
                ),
              ),
            ),
          if (_prueba != null)
            Container(
              key: const Key('resultado_prueba_gemma'),
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF3EEFF),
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
  const _Dato(this.emoji, this.titulo, this.texto);
  final String emoji;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: ColoresApp.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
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
    _generar();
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
      } on Object catch (e) {
        l.add('— Actualizaciones — error: $e');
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
          '${i.progreso == null ? '' : ' · ${i.progreso} %'}${i.detalle == null ? '' : '\nDetalle: ${i.detalle}'}'
          '${m == null ? '' : '\nCarga: ${m.cargaMs} ms · comprobación: ${m.pruebaMs} ms · ${m.motor}'}',
        );
        l.add(
          '— Informes —\nDocumentos: ${docs.length} · '
          'analizados: ${docs.where((d) => d.completo).length}',
        );
        if (c.avisos.isNotEmpty) l.add('Avisos:\n${c.avisos.join('\n')}');
      } on Object catch (e) {
        l.add('— IA local — error: $e');
      }
    }
    if (mounted) setState(() => _texto = l.join('\n\n'));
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
                    color: Colors.white,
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
                        const SnackBar(content: Text('Diagnóstico copiado ✅')),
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
                const Text(
                  'Revísalo antes de enviarlo: es estado técnico, pero puede contener nombres de archivo o avisos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: ColoresApp.textoSecundario,
                  ),
                ),
              ],
            ),
    );
  }
}

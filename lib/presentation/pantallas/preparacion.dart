import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ai/motor_analisis.dart';
import '../../application/ajustes/servicio_ajustes.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../../application/sistema/servicio_sistema.dart';
import '../tema/carpetas.dart';

/// Preparación única del sistema: lo que Android (y sobre todo HyperOS de
/// Xiaomi) exige para que NUTRIAPP se actualice sola y deje Gemma lista en
/// segundo plano. Cada fila abre la pantalla del sistema correspondiente.
class PantallaPreparacion extends StatefulWidget {
  const PantallaPreparacion({super.key, required this.sistema, required this.ajustes, this.clinico});

  final ServicioSistema sistema;
  final ServicioAjustes ajustes;
  final ServicioClinico? clinico;

  /// ¿Falta algo por activar? (para mostrarla al abrir la app).
  static Future<bool> faltaAlgo(ServicioSistema s, ServicioAjustes a) async {
    try {
      final e = await s.estado();
      return !e.permisoInstalar || !e.bateriaLibre || (e.esXiaomi && !a.inicioAutomaticoHecho.value);
    } on Object {
      return false;
    }
  }

  @override
  State<PantallaPreparacion> createState() => _PantallaPreparacionState();
}

class _PantallaPreparacionState extends State<PantallaPreparacion> with WidgetsBindingObserver {
  EstadoSistema? _e;
  InfoIa? _ia;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _leer();
    _t = Timer.periodic(const Duration(seconds: 2), (_) => _leer());
  }

  @override
  void dispose() {
    _t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _leer();
  }

  Future<void> _leer() async {
    try {
      final e = await widget.sistema.estado();
      final ia = await widget.clinico?.ia.info();
      if (mounted) {
        setState(() {
          _e = e;
          _ia = ia;
        });
      }
    } on Object {
      // Plataforma sin requisitos del sistema.
    }
  }

  Widget _fila(String emoji, String titulo, String texto, bool hecho, VoidCallback alPulsar, Key k) => Container(
        key: k,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: hecho ? const Color(0xFF14A05A) : const Color(0xFFF08C00), width: 1.4),
        ),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w900)),
              Text(texto, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
            ]),
          ),
          const SizedBox(width: 8),
          hecho
              ? const Text('✅', style: TextStyle(fontSize: 22))
              : FilledButton(onPressed: alPulsar, child: const Text('ACTIVAR')),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final ia = _ia;
    final inicioHecho = widget.ajustes.inicioAutomaticoHecho.value;
    final todo = e != null && e.permisoInstalar && e.bateriaLibre && (!e.esXiaomi || inicioHecho);
    return Scaffold(
      appBar: AppBar(title: const Text('PREPARACIÓN AUTOMÁTICA')),
      body: e == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              const Text(
                'Solo una vez: así NUTRIAPP se actualiza sola y deja Gemma descargada y '
                'lista en segundo plano, sin que tengas que esperar al entrar.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 14),
              _fila('🔐', 'Actualizaciones automáticas', 'Permitir que NUTRIAPP instale sus versiones nuevas.',
                  e.permisoInstalar, widget.sistema.pedirInstalar, const Key('prep_instalar')),
              _fila('🔋', 'Batería sin restricciones', 'Que Android no pare la descarga de Gemma ni las actualizaciones.',
                  e.bateriaLibre, widget.sistema.pedirBateria, const Key('prep_bateria')),
              if (e.esXiaomi)
                _fila('🚀', 'Inicio automático (Xiaomi)',
                    'Activa NUTRIAPP en la lista y vuelve: permite prepararse aunque la app esté cerrada.',
                    inicioHecho, () async {
                  await widget.sistema.abrirInicioAutomatico();
                  await widget.ajustes.marcarInicioAutomatico();
                }, const Key('prep_inicio')),
              if (ia != null)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF2F46D6), Color(0xFF7B2FF7)]),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    switch (ia.estado) {
                      EstadoIa.lista => '🧠 Gemma 4 lista para analizar',
                      EstadoIa.descargando => '📥 Preparando Gemma 4: ${ia.progreso ?? 0} % (sigue aunque cierres la app)',
                      _ => '📥 Preparando Gemma 4…',
                    },
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('prep_listo'),
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: Text(todo ? 'TODO LISTO ✅' : 'CONTINUAR'),
              ),
            ]),
    );
  }
}

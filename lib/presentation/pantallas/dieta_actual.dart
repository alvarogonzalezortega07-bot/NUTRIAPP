import 'package:material_ui/material_ui.dart';

import '../../application/dieta/servicio_dietas.dart';
import '../../application/informes/servicio_informes.dart';
import '../../domain/alimentos/alimento.dart';
import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/vista_plan.dart';

/// Carpeta central — DIETA ACTUAL: plan del mes local vigente. Al cambiar de
/// mes no muestra planes antiguos como vigentes y espera a GENERAR DIETA.
class PantallaDietaActual extends StatefulWidget {
  const PantallaDietaActual({
    super.key,
    required this.servicio,
    required this.informes,
    required this.reloj,
  });

  final ServicioDietas servicio;
  final ServicioInformes informes;
  final DateTime Function() reloj;

  @override
  State<PantallaDietaActual> createState() => _PantallaDietaActualState();
}

class _PantallaDietaActualState extends State<PantallaDietaActual> {
  bool _cargando = true;
  bool _generando = false;
  PlanMensual? _plan;
  List<String> _pendientes = const [];
  Set<Alergeno> _restricciones = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final plan = await widget.servicio.planDelMes(widget.reloj());
      final pendientes = await widget.servicio.datosPendientes();
      final restricciones = await widget.servicio.restriccionesActivas();
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _pendientes = pendientes;
        _restricciones = restricciones;
        _cargando = false;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo leer el archivo de dietas: $e';
        _cargando = false;
      });
    }
  }

  Future<void> _generar({bool confirmar = false}) async {
    if (confirmar) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Generar una nueva versión?'),
          content: const Text(
              'La versión actual se conservará en MIS DIETAS. Se creará una versión nueva del plan de este mes.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Generar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _generando = true;
      _error = null;
    });
    try {
      final r = await widget.servicio.generar(widget.reloj());
      if (!mounted) return;
      setState(() {
        _generando = false;
        if (r.esValido) {
          _plan = r.valor;
        } else {
          _error = r.errores.map((e) => e.mensaje).join('\n');
        }
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _generando = false;
        _error = 'No se pudo generar el plan: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    final plan = _plan;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null) ...[
          Card(
            color: const Color(0xFFFDE7EE),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error!, key: const Key('error_dieta')),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (plan == null) ..._sinPlan() else ...[
          BotonesPdf(plan: plan, informes: widget.informes),
          const SizedBox(height: 12),
          VistaPlan(plan: plan),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('boton_regenerar'),
            onPressed: _generando ? null : () => _generar(confirmar: true),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Generar nueva versión'),
          ),
        ],
      ],
    );
  }

  List<Widget> _sinPlan() {
    final listo = _pendientes.isEmpty;
    final mes = widget.reloj();
    return [
      Card(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('DIETA - ${mesesTexto[mes.month - 1]} ${mes.year}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 4),
              const Text('Estado: pendiente de generar',
                  key: Key('estado_pendiente'),
                  style: TextStyle(color: ColoresApp.textoSecundario)),
              const SizedBox(height: 12),
              const Text('ESTADO DE PREPARACIÓN',
                  style: TextStyle(
                      fontSize: 11.5,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800,
                      color: ColoresApp.textoSecundario)),
              const SizedBox(height: 6),
              _Comprobacion(
                  listo ? 'Perfil con datos esenciales' : 'Perfil incompleto',
                  listo,
                  listo ? null : 'Falta: ${_pendientes.join(', ')}'),
              _Comprobacion(
                  'Alergias e intolerancias',
                  true,
                  _restricciones.isEmpty
                      ? 'Ninguna registrada'
                      : 'Se excluirán: ${_restricciones.map((a) => a.etiqueta).join(', ')}'),
              const _Comprobacion('Informes clínicos', false,
                  'Opcional en modo autónomo (IA en la Fase 2)'),
              const _Comprobacion(
                  'Base de alimentos USDA (39 alimentos)', true, null),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      _BotonGenerar(
        activo: listo && !_generando,
        generando: _generando,
        alPulsar: () => _generar(),
      ),
      const SizedBox(height: 10),
      const Text(
        'El motor calcula la energía con tus datos y valida cada comida antes de guardar el plan. Nunca se genera automáticamente.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario),
      ),
    ];
  }
}

class _Comprobacion extends StatelessWidget {
  const _Comprobacion(this.texto, this.ok, this.detalle);

  final String texto;
  final bool ok;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              color: ok ? Carpeta.perfil.colorOscuro : const Color(0xFFB26A00),
              size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (detalle != null)
                  Text(detalle!,
                      style: const TextStyle(
                          fontSize: 12, color: ColoresApp.textoSecundario)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BotonGenerar extends StatelessWidget {
  const _BotonGenerar(
      {required this.activo, required this.generando, required this.alPulsar});

  final bool activo;
  final bool generando;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: activo || generando ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
              colors: [ColoresApp.naranjaBoton1, ColoresApp.naranjaBoton2]),
          boxShadow: const [
            BoxShadow(
                color: Color(0x66FF7A1A), blurRadius: 18, offset: Offset(0, 8)),
          ],
        ),
        child: TextButton.icon(
          key: const Key('boton_generar'),
          onPressed: activo ? alPulsar : null,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            foregroundColor: const Color(0xFF2A1200),
            disabledForegroundColor: const Color(0xFF2A1200),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24)),
          ),
          icon: generando
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 3))
              : const Icon(Icons.auto_awesome_rounded, size: 26),
          label: Text(
            generando ? 'GENERANDO…' : 'GENERAR DIETA',
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2),
          ),
        ),
      ),
    );
  }
}

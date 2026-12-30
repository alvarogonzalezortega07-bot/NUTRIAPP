import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'errores_usuario.dart';

import '../../application/informes/contenido_plan.dart';
import '../../application/informes/servicio_informes.dart';
import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import 'icono_carpeta.dart';

const mesesTexto = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

String tituloPlan(PlanMensual p) =>
    'DIETA - ${mesesTexto[p.mes - 1]} ${p.anio}';

String _g(double v) => v.toStringAsFixed(0);

/// Muestra un plan: objetivo diario, macros y comidas con 4 alternativas.
class VistaPlan extends StatefulWidget {
  const VistaPlan({
    super.key,
    required this.plan,
    this.onSustituir,
    this.fecha,
  });

  final PlanMensual plan;

  /// Fecha para preseleccionar la opción de hoy (ARQ-24). Por
  /// defecto, hoy.
  final DateTime? fecha;

  /// Si existe, cada alimento muestra el botón de sustitución
  /// (índices de comida, opción y ración).
  final void Function(int comida, int alternativa, int racion)? onSustituir;

  @override
  State<VistaPlan> createState() => _VistaPlanState();
}

class _VistaPlanState extends State<VistaPlan> {
  final Map<TipoComida, int> _seleccion = {};

  @override
  void initState() {
    super.initState();
    _preseleccionarHoy();
  }

  @override
  void didUpdateWidget(VistaPlan anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.plan.id != widget.plan.id) _preseleccionarHoy();
  }

  /// ARQ-24: la opción preseleccionada es la de hoy según la
  /// rotación por fecha absoluta (la misma de compra/cobertura),
  /// no siempre la opción 1.
  void _preseleccionarHoy() {
    final hoy = widget.fecha ?? DateTime.now();
    _seleccion.clear();
    for (final c in widget.plan.comidas) {
      _seleccion[c.tipo] =
          PlanMensual.opcionEnFecha(hoy, c.alternativas.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final proteina = p.kcalObjetivo * p.pctProteina / 100 / 4;
    final grasa = p.kcalObjetivo * p.pctGrasa / 100 / 9;
    final hidratos = p.kcalObjetivo * p.pctCarbohidratos / 100 / 4;
    // ARQ-03: macros REALES del día con las opciones seleccionadas en
    // cada comida, no solo el objetivo del reparto.
    var kcalReal = 0.0, pReal = 0.0, gReal = 0.0, hReal = 0.0;
    for (final c in p.comidas) {
      if (c.alternativas.isEmpty) continue;
      final sel = (_seleccion[c.tipo] ?? 0).clamp(
        0,
        c.alternativas.length - 1,
      );
      final t = c.alternativas[sel].totales;
      kcalReal += t.kcal;
      pReal += t.proteinaG;
      gReal += t.grasaG;
      hReal += t.carbohidratosG;
    }
    double pctReal(double gramos, double kcalPorGramo) =>
        kcalReal <= 0 ? 0 : gramos * kcalPorGramo / kcalReal * 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const IconoCarpeta(carpeta: Carpeta.dietaActual, tamano: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tituloPlan(p),
                          key: const Key('titulo_plan'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Versión ${p.version} · modo '
                          '${p.modo == 'autonomo' ? 'autónomo' : 'inteligente'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ColoresApp.textoSecundario,
                          ),
                        ),
                        if (p.alergenosExcluidos.isNotEmpty)
                          Text(
                            'Sin: ${p.alergenosExcluidos.map((a) => a.etiqueta).join(', ')}',
                            key: const Key('plan_sin_alergenos'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Carpeta.evolucion.colorOscuro,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (p.alergenosExcluidos.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  ContenidoPlan.avisoEtiquetas,
                  key: const Key('aviso_etiquetas'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Carpeta.evolucion.colorOscuro,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                '${p.kcalObjetivo} kcal/día',
                key: const Key('kcal_plan'),
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Carpeta.dietaActual.colorOscuro,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Día elegido (opciones seleccionadas): '
                '${_g(kcalReal)} kcal reales · '
                'P ${_g(pReal)} g (${_g(pctReal(pReal, 4))} %) · '
                'G ${_g(gReal)} g (${_g(pctReal(gReal, 9))} %) · '
                'HC ${_g(hReal)} g (${_g(pctReal(hReal, 4))} %)',
                key: const Key('macros_reales_dia'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              _BarraMacro(
                'Proteínas',
                p.pctProteina,
                proteina,
                pctReal(pReal, 4),
                pReal,
                Carpeta.perfil.colorOscuro,
              ),
              _BarraMacro(
                'Grasas',
                p.pctGrasa,
                grasa,
                pctReal(gReal, 9),
                gReal,
                Carpeta.dietaActual.colorOscuro,
              ),
              _BarraMacro(
                'Carbohidratos',
                p.pctCarbohidratos,
                hidratos,
                pctReal(hReal, 4),
                hReal,
                Carpeta.informes.colorOscuro,
              ),
            ],
          ),
        ),
        if (p.avisos.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Tarjeta(
            color: const Color(0xFFFFF4E0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Avisos del motor de validación',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                for (final a in p.avisos) Text('• $a'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (p.cambios.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Tarjeta(
            key: const Key('plan_cambios'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sustituciones de esta versión',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                for (final a in p.cambios)
                  Text('• $a', style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        for (final c in p.comidas) ...[_comida(c), const SizedBox(height: 10)],
        const Text(
          'Cómo usar las opciones: cada día se come una opción de cada comida, '
          'rotando por fecha; la preseleccionada es la de hoy. La lista de '
          'la compra sigue esta misma rotación.',
          style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario),
        ),
        const SizedBox(height: 6),
        Text(
          'Datos nutricionales: ${p.fuenteDatos}. Valores orientativos; '
          'no sustituyen la valoración de un profesional.',
          style: const TextStyle(
            fontSize: 11,
            color: ColoresApp.textoSecundario,
          ),
        ),
      ],
    );
  }

  Widget _comida(ComidaPlan c) {
    if (c.alternativas.isEmpty) {
      return _Tarjeta(
        child: Text('${c.tipo.etiqueta}: sin opciones en este plan.'),
      );
    }
    final sel = (_seleccion[c.tipo] ?? 0).clamp(0, c.alternativas.length - 1);
    final alt = c.alternativas[sel];
    final t = alt.totales;
    final pcts = t.kcal <= 0
        ? ''
        : ' (${_g(t.proteinaG * 4 / t.kcal * 100)} % · '
            '${_g(t.grasaG * 9 / t.kcal * 100)} % · '
            '${_g(t.carbohidratosG * 4 / t.kcal * 100)} %)';
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.tipo.etiqueta,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                '${_g(t.kcal)} / ${c.kcalObjetivo} kcal',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ColoresApp.textoSecundario,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (var i = 0; i < c.alternativas.length; i++)
                ChoiceChip(
                  key: Key('alt_${c.tipo.name}_$i'),
                  label: Text('Opción ${i + 1}'),
                  selected: i == sel,
                  onSelected: (_) => setState(() => _seleccion[c.tipo] = i),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var ri = 0; ri < alt.raciones.length; ri++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(alt.raciones[ri].nombre)),
                  Text(
                    '${_g(alt.raciones[ri].gramos)} g',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (widget.onSustituir case final cb?)
                    IconButton(
                      key: Key('sustituir_${c.tipo.name}_$ri'),
                      tooltip: 'Sustituir',
                      icon: Icon(
                        Icons.swap_horiz_rounded,
                        color: Carpeta.dietaActual.colorOscuro,
                      ),
                      onPressed: () =>
                          cb(widget.plan.comidas.indexOf(c), sel, ri),
                    ),
                ],
              ),
            ),
          const Divider(),
          Text(
            'P ${_g(t.proteinaG)} g · G ${_g(t.grasaG)} g · '
            'HC ${_g(t.carbohidratosG)} g$pcts'
            '${t.fibraG == null ? '' : ' · Fibra ${_g(t.fibraG!)} g'}',
            style: const TextStyle(
              fontSize: 12.5,
              color: ColoresApp.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de un macro: objetivo del reparto y valor real del día elegido
/// (ARQ-03: antes solo se mostraba el objetivo como si fuera el plan).
class _BarraMacro extends StatelessWidget {
  const _BarraMacro(
    this.etiqueta,
    this.pctObjetivo,
    this.gramosObjetivo,
    this.pctReal,
    this.gramosReales,
    this.color,
  );

  final String etiqueta;
  final int pctObjetivo;
  final double gramosObjetivo;
  final double pctReal;
  final double gramosReales;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$etiqueta · objetivo $pctObjetivo % · '
                  'real ${_g(pctReal)} %',
                ),
              ),
              Flexible(
                child: Text(
                  '${_g(gramosReales)} g reales / ${_g(gramosObjetivo)} g',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (pctReal / 100).clamp(0.0, 1.0),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({super.key, required this.child, this.color = Colors.white});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    );
  }
}

/// Ver/imprimir y descargar/compartir el PDF mensual del plan.
class BotonesPdf extends StatefulWidget {
  const BotonesPdf({super.key, required this.plan, required this.informes});

  final PlanMensual plan;
  final ServicioInformes informes;

  @override
  State<BotonesPdf> createState() => _BotonesPdfState();
}

class _BotonesPdfState extends State<BotonesPdf> {
  bool _ocupado = false;

  Future<void> _ejecutar(Future<void> Function() accion) async {
    setState(() => _ocupado = true);
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await accion();
    } on Object catch (e) {
      mensajero.showSnackBar(
        snackErrorUsuario(
          e,
          'No se pudo preparar el PDF',
          alReintentar: () {
            unawaited(_ejecutar(accion));
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            key: const Key('boton_ver_pdf'),
            onPressed: _ocupado
                ? null
                : () => _ejecutar(() => widget.informes.verPlan(widget.plan)),
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: const Text('Ver PDF'),
            style: FilledButton.styleFrom(
              backgroundColor: ColoresApp.dietaFondo1,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('boton_compartir_pdf'),
            onPressed: _ocupado
                ? null
                : () async {
                    // RA-52: el PDF lleva datos de salud sin cifrar; se
                    // confirma antes de abrir la hoja de compartir.
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Descargar el plan en PDF'),
                        content: const Text(
                          'El PDF contiene datos de tu dieta y tu salud y '
                          'no va cifrado. Compártelo solo con quien tú '
                          'decidas.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            key: const Key('confirmar_descargar_pdf'),
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Descargar'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true && mounted) {
                      await _ejecutar(
                        () => widget.informes.compartirPlan(widget.plan),
                      );
                    }
                  },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Descargar'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ),
      ],
    );
  }
}

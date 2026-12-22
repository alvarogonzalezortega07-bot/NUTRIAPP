import 'package:material_ui/material_ui.dart';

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
  const VistaPlan({super.key, required this.plan, this.onSustituir});

  final PlanMensual plan;

  /// Si existe, cada alimento muestra el botón de sustitución
  /// (índices de comida, opción y ración).
  final void Function(int comida, int alternativa, int racion)? onSustituir;

  @override
  State<VistaPlan> createState() => _VistaPlanState();
}

class _VistaPlanState extends State<VistaPlan> {
  final Map<TipoComida, int> _seleccion = {};

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final proteina = p.kcalObjetivo * p.pctProteina / 100 / 4;
    final grasa = p.kcalObjetivo * p.pctGrasa / 100 / 9;
    final hidratos = p.kcalObjetivo * p.pctCarbohidratos / 100 / 4;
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
                          'Versión ${p.version} · modo autónomo',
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
              const SizedBox(height: 8),
              _BarraMacro(
                'Proteínas',
                p.pctProteina,
                proteina,
                Carpeta.perfil.colorOscuro,
              ),
              _BarraMacro(
                'Grasas',
                p.pctGrasa,
                grasa,
                Carpeta.dietaActual.colorOscuro,
              ),
              _BarraMacro(
                'Carbohidratos',
                p.pctCarbohidratos,
                hidratos,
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
          'rotando (día 1: opción 1, día 2: opción 2…). La lista de la compra '
          'sigue esta misma rotación.',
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
    final sel = (_seleccion[c.tipo] ?? 0).clamp(0, c.alternativas.length - 1);
    final alt = c.alternativas[sel];
    final t = alt.totales;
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
            'HC ${_g(t.carbohidratosG)} g'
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

class _BarraMacro extends StatelessWidget {
  const _BarraMacro(this.etiqueta, this.pct, this.gramos, this.color);

  final String etiqueta;
  final int pct;
  final double gramos;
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
              Expanded(child: Text('$etiqueta · $pct %')),
              Text(
                '${_g(gramos)} g',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: pct / 100,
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
    } on Exception catch (e) {
      mensajero.showSnackBar(
        SnackBar(content: Text('No se pudo preparar el PDF: $e')),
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
                : () => _ejecutar(
                      () => widget.informes.compartirPlan(widget.plan),
                    ),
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

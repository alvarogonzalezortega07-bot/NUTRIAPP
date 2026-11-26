import 'package:material_ui/material_ui.dart';

import '../../application/compra/servicio_compra.dart';
import '../../domain/compra/lista_compra.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/vista_plan.dart';

/// Carpeta 7 — LISTA DE LA COMPRA: generada solo desde la DIETA ACTUAL del
/// mes vigente, por semanas o mes completo, con casillas de adquirido.
class PantallaCompra extends StatefulWidget {
  const PantallaCompra({super.key, required this.servicio, required this.reloj});

  final ServicioCompra servicio;
  final DateTime Function() reloj;

  @override
  State<PantallaCompra> createState() => _PantallaCompraState();
}

class _PantallaCompraState extends State<PantallaCompra> {
  String _periodo = 'S1';
  ListaCompra? _lista;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    try {
      final l = await widget.servicio.lista(widget.reloj(), _periodo);
      if (!mounted) return;
      setState(() {
        _lista = l;
        _cargando = false;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo calcular la lista: $e';
        _cargando = false;
      });
    }
  }

  Future<void> _marcar(String id, bool valor) async {
    final l = _lista;
    if (l == null) return;
    await widget.servicio.marcar(l, id, valor);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando && _lista == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    final l = _lista;
    if (l == null) {
      final f = widget.reloj();
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'No hay DIETA - ${mesesTexto[f.month - 1]} ${f.year}. '
            'Genera tu plan en DIETA ACTUAL y aquí aparecerá la lista.',
            key: const Key('compra_vacia'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final periodos = PeriodoCompra.delMes(l.plan.anio, l.plan.mes);
    final pendientes =
        l.articulos.where((a) => !l.adquiridos.contains(a.alimentoId)).length;
    final grupos = <String, List<ArticuloCompra>>{};
    for (final a in l.articulos) {
      (grupos[a.grupo.etiqueta] ??= []).add(a);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
          orden: 0,
          child: CabeceraCarpeta(
            carpeta: Carpeta.compra,
            subtitulo: 'Desde ${tituloPlan(l.plan)}',
            pie: Wrap(spacing: 8, runSpacing: 8, children: [
              ChipCabecera(
                  icono: Icons.shopping_cart_rounded,
                  texto: '$pendientes por comprar',
                  carpeta: Carpeta.compra),
              ChipCabecera(
                  icono: Icons.check_circle_rounded,
                  texto: '${l.articulos.length - pendientes} en la cesta',
                  carpeta: Carpeta.compra),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<String>(
            key: const Key('periodos_compra'),
            segments: [
              for (final p in periodos)
                ButtonSegment(value: p.clave, label: Text(p.clave == 'MES' ? 'Mes' : p.clave)),
            ],
            selected: {l.periodo.clave},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              _periodo = s.first;
              _cargar();
            },
          ),
        ),
        const SizedBox(height: 10),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${tituloPlan(l.plan)} · versión ${l.plan.version}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(l.periodo.etiqueta),
                const SizedBox(height: 4),
                Text(
                  '$pendientes pendientes de ${l.articulos.length} · '
                  'Cada día se come una opción por comida (día 1 → opción 1, '
                  'día 2 → opción 2…); la lista suma solo esas cantidades.',
                  key: const Key('resumen_compra'),
                  style: const TextStyle(
                      fontSize: 12, color: ColoresApp.textoSecundario),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final e in grupos.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
            child: Text(e.key.toUpperCase(),
                style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    color: Carpeta.compra.colorOscuro)),
          ),
          Card(
            color: Colors.white,
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final a in e.value)
                  CheckboxListTile(
                    key: Key('compra_${a.alimentoId}'),
                    value: l.adquiridos.contains(a.alimentoId),
                    onChanged: (v) => _marcar(a.alimentoId, v ?? false),
                    title: Text(
                      a.nombre,
                      style: TextStyle(
                        decoration: l.adquiridos.contains(a.alimentoId)
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text([
                      if (a.perecedero) 'Perecedero',
                      if (a.pesoCocinado) 'Peso ya cocinado',
                    ].join(' · ')),
                    secondary: Text(a.cantidadCompra,
                        key: Key('cantidad_${a.alimentoId}'),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Text(
          'Cantidades redondeadas al alza a 50 g. Los alimentos marcados como '
          '«peso ya cocinado» (arroz, pasta, legumbres, patata) aparecen en el '
          'peso del plato preparado.',
          style: TextStyle(fontSize: 11, color: ColoresApp.textoSecundario),
        ),
      ],
    );
  }
}

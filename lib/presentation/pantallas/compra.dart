import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../widgets/estado_async.dart';
import '../widgets/errores_usuario.dart';

import '../../application/compra/servicio_compra.dart';
import '../../domain/alimentos/alimento.dart';
import '../../domain/compra/lista_compra.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/vista_plan.dart';
import '../widgets/estilo.dart';

/// Carpeta 7 — LISTA DE LA COMPRA: generada solo desde la DIETA ACTUAL del
/// mes vigente, por semanas o mes completo, con casillas de adquirido.
class PantallaCompra extends StatefulWidget {
  const PantallaCompra({
    super.key,
    required this.servicio,
    required this.reloj,
    this.visible = true,
    this.alIrDieta,
  });

  final ServicioCompra servicio;
  final DateTime Function() reloj;

  /// ARQ-35: con estado conservado, al volver a verse recarga datos.
  final bool visible;

  /// UX-12: CTA del estado vacío hacia DIETA ACTUAL.
  final VoidCallback? alIrDieta;

  @override
  State<PantallaCompra> createState() => _PantallaCompraState();
}

class _PantallaCompraState extends State<PantallaCompra> {
  String _periodo = 'S1';
  ListaCompra? _lista;
  bool _cargando = true;
  String? _error;

  @override
  void didUpdateWidget(PantallaCompra old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) unawaited(_cargar());
  }

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    // RA3-UX-02: reintentar limpia el error anterior; si la carga
    // tiene éxito no debe seguir mostrándose el fallo viejo.
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final l = await widget.servicio.lista(widget.reloj(), _periodo);
      if (!mounted) return;
      setState(() {
        _lista = l;
        _cargando = false;
        _error = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = mensajeErrorUsuario(e, 'No se pudo calcular la lista');
        _cargando = false;
      });
    }
  }

  Future<void> _marcar(String id, bool valor) async {
    final l = _lista;
    if (l == null) return;
    // UX-12: optimista — la marca se ve al instante, sin recarga
    // completa; si guardar falla, se revierte y se avisa.
    final previos = l.adquiridos;
    final nuevos = {...previos};
    if (valor) {
      nuevos.add(id);
    } else {
      nuevos.remove(id);
    }
    setState(() => _lista = l.conAdquiridos(nuevos));
    try {
      await widget.servicio.marcar(l, id, valor);
      // RA3-UX-02: guardar bien limpia un error de marca anterior.
      if (mounted && _error != null) setState(() => _error = null);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _lista = _lista?.conAdquiridos(previos);
          _error = mensajeErrorUsuario(e, 'No se pudo guardar la marca');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando && _lista == null) {
      return const EstadoCarga(mensaje: 'Calculando tu lista de la compra…');
    }
    // RA3-UX-02: sin lista, error a pantalla completa con reintento;
    // con lista (falló una marca), aviso en línea descartable arriba
    // de la lista, que sigue usable.
    if (_error != null && _lista == null) {
      return EstadoError(
        accion: 'No se pudo calcular la lista',
        error: _error,
        alReintentar: _cargar,
      );
    }
    final l = _lista;
    if (l == null) {
      final f = widget.reloj();
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No hay dieta de ${mesesTexto[f.month - 1]} ${f.year}. '
                'Genera tu plan y aquí aparecerá la lista de la compra.',
                key: const Key('compra_vacia'),
                textAlign: TextAlign.center,
              ),
              if (widget.alIrDieta != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('cta_compra_dieta'),
                  onPressed: widget.alIrDieta,
                  icon: const Icon(Icons.restaurant_rounded),
                  label: const Text('Ir a Dieta actual'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ],
            ],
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
    final total = l.articulos.length;
    final hechos = total - pendientes;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null) ...[
          Semantics(
            liveRegion: true,
            child: Card(
              key: const Key('error_compra'),
              color: fondoSuave(const Color(0xFFFDE7EE)),
              child: ListTile(
                leading: Icon(Icons.error_outline_rounded,
                    color: acentoTexto(const Color(0xFFB3261E))),
                title: Text(_error!),
                trailing: IconButton(
                  key: const Key('descartar_error_compra'),
                  tooltip: 'Descartar aviso',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _error = null),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Aparicion(
          orden: 0,
          child: _Cesta(
            hechos: hechos,
            total: total,
            titulo: tituloPlan(l.plan),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<String>(
            key: const Key('periodos_compra'),
            segments: [
              for (final p in periodos)
                ButtonSegment(
                  value: p.clave,
                  label: Text(p.clave == 'MES'
                      ? 'Mes completo'
                      : 'Semana ${p.clave.substring(1)}'),
                ),
            ],
            selected: {l.periodo.clave},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              _periodo = s.first;
              unawaited(_cargar());
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${l.periodo.etiqueta} · $pendientes por comprar',
          key: const Key('resumen_compra'),
          style: TextStyle(
            fontSize: 12,
            color: colorTextoPanelSecundario,
          ),
        ),
        // RA3-UX-11: fichas como elementos directos de la lista
        // (virtualizadas), no una Column con todas dentro de cada
        // tarjeta de grupo.
        for (final e in grupos.entries) ...[
          const SizedBox(height: 14),
          _GrupoCompra(
            grupo: e.value.first.grupo,
            articulos: e.value,
            adquiridos: l.adquiridos,
          ),
          for (final a in e.value)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
              decoration: BoxDecoration(
                color: colorSuperficieFicha,
                border: Border(
                  left: BorderSide(
                      color: _GrupoCompra.estilo(a.grupo)
                          .$2
                          .withValues(alpha: 0.35)),
                  right: BorderSide(
                      color: _GrupoCompra.estilo(a.grupo)
                          .$2
                          .withValues(alpha: 0.35)),
                ),
              ),
              child: _Ficha(
                a: a,
                color: _GrupoCompra.estilo(a.grupo).$2,
                hecho: l.adquiridos.contains(a.alimentoId),
                alMarcar: _marcar,
              ),
            ),
          Container(
            height: 12,
            decoration: BoxDecoration(
              color: colorSuperficieFicha,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(22)),
              border: Border.all(
                color: _GrupoCompra.estilo(e.value.first.grupo)
                    .$2
                    .withValues(alpha: 0.35),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'Cantidades de compra redondeadas a 50 g. «Peso cocinado» = en el plan se '
          'pesa cocinado/escurrido; la cantidad ya va convertida a peso '
          'de compra (crudo o neto de la conserva). «Perecedero» = consúmelo pronto.',
          style: TextStyle(fontSize: 11.5, color: colorTextoPanelSecundario),
        ),
      ],
    );
  }
}

/// Anillo de progreso de la cesta.
class _Cesta extends StatelessWidget {
  const _Cesta({
    required this.hechos,
    required this.total,
    required this.titulo,
  });
  final int hechos;
  final int total;
  final String titulo;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.compra;
    final v = total == 0 ? 0.0 : hechos / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: c.degradadoAccesible,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: c.colorOscuro.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: v),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, x, _) => SizedBox(
              width: 84,
              height: 84,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: x,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      color: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ExcludeSemantics(
                          child: Text('🛒', style: TextStyle(fontSize: 22))),
                      Text(
                        '${(x * 100).round()} %',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$hechos de $total en la cesta',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Toca un artículo para marcarlo',
                  style: TextStyle(color: Colors.white, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Grupo de alimentos con su color, icono y fichas de artículos.
class _GrupoCompra extends StatelessWidget {
  const _GrupoCompra({
    required this.grupo,
    required this.articulos,
    required this.adquiridos,
  });

  final GrupoAlimento grupo;
  final List<ArticuloCompra> articulos;
  final Set<String> adquiridos;

  static (String, Color) estilo(GrupoAlimento g) => switch (g) {
        GrupoAlimento.verdura => ('🥦', const Color(0xFF2E9E4F)),
        GrupoAlimento.fruta => ('🍊', const Color(0xFFF08C00)),
        GrupoAlimento.proteina => ('🐟', const Color(0xFFD94B4B)),
        GrupoAlimento.legumbre => ('🫘', const Color(0xFF9C6B30)),
        GrupoAlimento.lacteo => ('🥛', const Color(0xFF4FA3FF)),
        GrupoAlimento.cereal => ('🌾', const Color(0xFFD9A400)),
        GrupoAlimento.tuberculo => ('🥔', const Color(0xFFB07A3B)),
        GrupoAlimento.grasa => ('🫒', const Color(0xFF6B8E23)),
        GrupoAlimento.frutosSecos => ('🥜', const Color(0xFF8D5A2B)),
      };

  @override
  Widget build(BuildContext context) {
    final (emoji, color) = estilo(grupo);
    final hechos =
        articulos.where((a) => adquiridos.contains(a.alimentoId)).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: BoxDecoration(
        color: colorSuperficieFicha,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ExcludeSemantics(
              child: Text(emoji, style: const TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              grupo.etiqueta.toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                color: acentoTexto(color),
                fontSize: 12.5,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$hechos/${articulos.length}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ficha extends StatelessWidget {
  const _Ficha({
    required this.a,
    required this.color,
    required this.hecho,
    required this.alMarcar,
  });
  final ArticuloCompra a;
  final Color color;
  final bool hecho;
  final Future<void> Function(String, bool) alMarcar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: hecho
              ? fondoSuave(color.withValues(alpha: 0.18))
              : fondoSuave(const Color(0xFFF8F8F6)),
          borderRadius: BorderRadius.circular(14),
          child: Semantics(
            checked: hecho,
            button: true,
            label:
                '${a.nombre}, ${a.cantidadCompra}, ${hecho ? 'comprado' : 'pendiente de comprar'}',
            child: InkWell(
              key: Key('compra_${a.alimentoId}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => alMarcar(a.alimentoId, !hecho),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: hecho ? color : Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 2),
                        ),
                        child: hecho
                            ? Icon(
                                Icons.check_rounded,
                                key: Key('marcado_${a.alimentoId}'),
                                size: 18,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${a.nombre}${a.perecedero ? ' (perecedero)' : ''}${a.pesoCocinado ? ' (peso cocinado)' : ''}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            decoration:
                                hecho ? TextDecoration.lineThrough : null,
                            color: hecho
                                ? colorTextoPanelSecundario
                                : colorTextoPanel,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          a.cantidadCompra,
                          key: Key('cantidad_${a.alimentoId}'),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: color,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

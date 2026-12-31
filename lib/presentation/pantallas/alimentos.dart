import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../widgets/estado_async.dart';
import '../widgets/errores_usuario.dart';

import '../../domain/alimentos/alimento.dart';
import '../../domain/alimentos/base_completa.dart';
import '../../domain/alimentos/buscador.dart';
import '../../domain/alimentos/valoracion.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/tarjeta_valoracion.dart';
import '../tema/tokens.dart';
import '../widgets/estilo.dart';

/// Buscador de la base nutricional completa (módulo 10) con análisis de
/// cualquier alimento para la cantidad indicada.
class PantallaAlimentos extends StatefulWidget {
  const PantallaAlimentos({
    super.key,
    required this.cargarBase,
    this.cargarBase326,
    this.alergenosPerfil,
  });

  final Future<BuscadorAlimentos> Function() cargarBase;

  /// ARQ-26: base de 326 y alérgenos del perfil para avisar en el
  /// analizador cruzando por fdcId. Sin ellos no se afirma nada.
  final Future<BaseAlimentos> Function()? cargarBase326;
  final Future<Set<Alergeno>> Function()? alergenosPerfil;

  @override
  State<PantallaAlimentos> createState() => _PantallaAlimentosState();
}

class _PantallaAlimentosState extends State<PantallaAlimentos> {
  final _consulta = TextEditingController();
  BuscadorAlimentos? _buscador;
  BaseAlimentos? _base326;
  Set<Alergeno> _alergenos = const {};
  String? _error;
  List<AlimentoCompleto> _resultados = const [];
  Timer? _debounce;

  /// Alérgenos del perfil presentes en [a]; null si no se conocen
  /// (fuera de la base de 326) y el perfil tiene exclusiones.
  Set<Alergeno>? _conflicto(AlimentoCompleto a) {
    if (_alergenos.isEmpty) return const {};
    final base = _base326;
    if (base == null) return null;
    final conocidos = alergenosDeCompleto(a, base);
    if (conocidos == null) return null;
    return conocidos.intersection(_alergenos);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _consulta.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final buscador = await widget.cargarBase();
      final base326 = await widget.cargarBase326?.call();
      final alergenos = await widget.alergenosPerfil?.call() ?? const {};
      if (mounted) {
        setState(() {
          _buscador = buscador;
          _base326 = base326;
          _alergenos = alergenos;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = mensajeErrorUsuario(e, 'No se pudo cargar la base'),
        );
      }
    }
  }

  /// UX-16: debounce — no se busca síncrono en cada tecla.
  void _buscar(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      final b = _buscador;
      if (b == null || !mounted) return;
      setState(() => _resultados = b.buscar(q));
    });
    setState(() {}); // ayuda/resultados según longitud al instante
  }

  @override
  Widget build(BuildContext context) {
    final b = _buscador;
    return Scaffold(
      backgroundColor: esNocturno ? const Color(0xFF071A3A) : ColoresApp.fondo,
      appBar: AppBar(
        title: const Text('ANALIZAR ALIMENTOS'),
        actions: [
          IconButton(
            tooltip: 'Inicio',
            icon: const Icon(Icons.home_rounded),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              key: const Key('campo_buscar_alimento'),
              controller: _consulta,
              enabled: b != null,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                labelText: 'Buscar alimento',
                hintText: b == null
                    ? 'Cargando base nutricional…'
                    : 'Entre ${b.base.alimentos.length} alimentos, en español',
                // UX-16: limpiar en un toque.
                suffixIcon: _consulta.text.isEmpty
                    ? null
                    : IconButton(
                        key: const Key('limpiar_busqueda_alimento'),
                        tooltip: 'Limpiar búsqueda',
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _consulta.clear();
                          _buscar('');
                        },
                      ),
              ),
              onChanged: _buscar,
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: EstadoError(
                accion: 'No se pudo cargar la base',
                error: _error,
                alReintentar: _cargar,
              ),
            ),
          if (b == null && _error == null)
            const Expanded(
                child: EstadoCarga(mensaje: 'Cargando la base de alimentos…')),
          if (b != null)
            Expanded(
              child: _consulta.text.trim().length < 2
                  ? const _Ayuda()
                  : _resultados.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Sin resultados. Prueba con otra palabra en español o con menos letras (por ejemplo, «pollo» o «arroz»).',
                              key: Key('sin_resultados'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                          itemCount: _resultados.length,
                          separatorBuilder: (context, i) =>
                              const SizedBox(height: 6),
                          itemBuilder: (context, i) {
                            final a = _resultados[i];
                            final kcal = b.base.valor(a, 'kcal');
                            final veredicto = valorar(
                              datosDeBaseCompleta(b.base, a),
                            ).veredicto;
                            final conflicto = _conflicto(a);
                            return Card(
                              color: colorSuperficieFicha,
                              margin: EdgeInsets.zero,
                              child: ListTile(
                                key: Key('alimento_${a.fdcId}'),
                                leading: Icon(
                                  veredicto.icono,
                                  color: veredicto.color,
                                  semanticLabel: veredicto.etiqueta,
                                ),
                                title: Text(
                                  a.nombreMostrado,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    a.nombreEs == null
                                        ? a.categoria
                                        : '${a.categoria} · ${a.descripcion}',
                                    if (conflicto == null)
                                      'Alérgenos desconocidos en esta base: revisa la etiqueta'
                                    else if (conflicto.isNotEmpty)
                                      'Contiene ${conflicto.map((x) => x.etiqueta).join(', ')}: excluido en tu perfil',
                                  ].join('\n'),
                                  key: Key('alergeno_${a.fdcId}'),
                                ),
                                trailing: Text(
                                  // UX-16: unidad completa.
                                  kcal == null
                                      ? 'sin dato'
                                      : '${kcal.round()} kcal/100 g',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => PantallaFichaAlimento(
                                      base: b.base,
                                      alimento: a,
                                      conflictoAlergenos: conflicto,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
        ],
      ),
    );
  }
}

class _Ayuda extends StatelessWidget {
  const _Ayuda();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'Escribe al menos dos letras para analizar cualquier alimento: verás '
        'si es recomendable para la salud y por qué, con valores por 100 g. '
        'Busca en español (pollo, arroz integral, judía verde). Los datos '
        'proceden de USDA FoodData Central (SR Legacy, dominio público CC0).',
        textAlign: TextAlign.center,
        style: TextStyle(color: colorTextoPanelSecundario),
      ),
    );
  }
}

/// Análisis nutricional completo de un alimento para cualquier cantidad.
class PantallaFichaAlimento extends StatefulWidget {
  const PantallaFichaAlimento({
    super.key,
    required this.base,
    required this.alimento,
    this.conflictoAlergenos = const {},
  });

  final BaseCompleta base;
  final AlimentoCompleto alimento;

  /// ARQ-26: alérgenos del perfil presentes; null = desconocidos.
  final Set<Alergeno>? conflictoAlergenos;

  @override
  State<PantallaFichaAlimento> createState() => _PantallaFichaAlimentoState();
}

class _PantallaFichaAlimentoState extends State<PantallaFichaAlimento> {
  final _gramos = TextEditingController(text: '100');

  @override
  void dispose() {
    _gramos.dispose();
    super.dispose();
  }

  String _formato(double v) {
    // UX-16/UX-17: coma decimal española.
    if (v >= 100) return formatoDecimalEs(v, 0);
    if (v >= 10) return formatoDecimalEs(v, 1);
    return formatoDecimalEs(v, 2);
  }

  double _ultimaCantidadValida = 100;

  @override
  Widget build(BuildContext context) {
    final a = widget.alimento;
    final base = widget.base;
    final g = double.tryParse(_gramos.text.replaceAll(',', '.'));
    final gramosValidos = g != null && g > 0 && g <= 5000;
    if (gramosValidos) _ultimaCantidadValida = g;
    // UX-16: cantidad inválida avisa pero no oculta los nutrientes:
    // se siguen viendo con la última cantidad válida.
    final cantidad = gramosValidos ? g : _ultimaCantidadValida;
    final grupos = <String, List<DefinicionNutriente>>{};
    for (final clave in base.nutrientes) {
      final d = definicionesNutrientes[clave];
      if (d != null) (grupos[d.grupo] ??= []).add(d);
    }
    return Scaffold(
      backgroundColor: esNocturno ? const Color(0xFF071A3A) : ColoresApp.fondo,
      appBar: AppBar(title: const Text('ANÁLISIS NUTRICIONAL')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            a.nombreMostrado,
            key: const Key('ficha_nombre'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          if (a.nombreEs != null)
            Text(
              a.descripcion,
              style: TextStyle(color: colorTextoPanelSecundario),
            ),
          Text(
            a.categoria,
            style: TextStyle(
              fontSize: 12,
              color: colorTextoPanelSecundario,
            ),
          ),
          if (widget.conflictoAlergenos == null ||
              widget.conflictoAlergenos!.isNotEmpty) ...[
            const SizedBox(height: 12),
            MaterialBanner(
              key: const Key('aviso_alergeno_ficha'),
              content: Text(
                widget.conflictoAlergenos == null
                    ? 'Este alimento no está en la base de 326 con '
                        'alérgenos conocidos: no se puede garantizar '
                        'que sea apto para tus exclusiones. Revisa la '
                        'etiqueta.'
                    : 'Contiene '
                        '${widget.conflictoAlergenos!.map((x) => x.etiqueta).join(', ')}: '
                        'excluido en tu perfil.',
              ),
              actions: const [SizedBox.shrink()],
            ),
          ],
          const SizedBox(height: 12),
          TarjetaValoracion(valoracion: valorar(datosDeBaseCompleta(base, a))),
          Builder(
            builder: (context) {
              final (clave, instruccion) = comentarioAlimento(
                a.nombreMostrado,
                valorar(datosDeBaseCompleta(base, a)),
              );
              return ComentarioIa(clave: clave, instruccion: instruccion);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('campo_gramos'),
            controller: _gramos,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Cantidad',
              suffixText: 'g',
              errorText: gramosValidos ? null : 'Introduce entre 1 y 5.000 g',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          if (!gramosValidos)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Mostrando ${formatoDecimalEs(cantidad, 0)} g (última '
                'cantidad válida).',
                key: const Key('cantidad_no_valida_aviso'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          for (final e in grupos.entries)
            Card(
              color: colorSuperficieFicha,
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      e.key.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w800,
                        color: colorTextoPanelSecundario,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final d in e.value)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(child: Text(d.nombre)),
                            Text(
                              () {
                                final v = base.valorPara(
                                  a,
                                  d.clave,
                                  cantidad,
                                );
                                return v == null
                                    ? 'sin dato'
                                    : '${_formato(v)} ${d.unidad}';
                              }(),
                              key: Key('valor_${d.clave}'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Text(
            'Fuente: ${base.fuente}. «Sin dato» significa que la fuente no lo '
            'aporta; no equivale a cero.',
            style: TextStyle(
              fontSize: 11,
              color: colorTextoPanelSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

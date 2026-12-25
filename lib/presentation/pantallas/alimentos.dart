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

/// Buscador de la base nutricional completa (módulo 10) con análisis de
/// cualquier alimento para la cantidad indicada.
class PantallaAlimentos extends StatefulWidget {
  const PantallaAlimentos({
    super.key,
    required this.cargarBase,
    this.cargarBase326,
    this.alergenosPerfil,
  });

  final Future<BaseCompleta> Function() cargarBase;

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
    _cargar();
  }

  @override
  void dispose() {
    _consulta.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final b = await widget.cargarBase();
      final base326 = await widget.cargarBase326?.call();
      final alergenos = await widget.alergenosPerfil?.call() ?? const {};
      if (mounted) {
        setState(() {
          _buscador = BuscadorAlimentos(b);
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

  void _buscar(String q) {
    final b = _buscador;
    if (b == null) return;
    setState(() => _resultados = b.buscar(q));
  }

  @override
  Widget build(BuildContext context) {
    final b = _buscador;
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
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
                hintText: b == null
                    ? 'Cargando base nutricional…'
                    : 'Buscar entre ${b.base.alimentos.length} alimentos',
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
                              'Sin resultados en la base USDA. Prueba otro nombre o búscalo en inglés.',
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
                              color: Colors.white,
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
                                      '⚠ Alérgenos desconocidos en esta base: revisa la etiqueta'
                                    else if (conflicto.isNotEmpty)
                                      '⚠ Contiene ${conflicto.map((x) => x.etiqueta).join(', ')}: excluido en tu perfil',
                                  ].join('\n'),
                                  key: Key('alergeno_${a.fdcId}'),
                                ),
                                trailing: Text(
                                  kcal == null ? 's/d' : '${kcal.round()} kcal',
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
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Escribe al menos dos letras para analizar cualquier alimento: verás '
        'si es recomendable para la salud y por qué. Puedes buscar en español '
        '(pollo, arroz integral, judía verde) o en inglés. Los datos proceden de '
        'USDA FoodData Central (SR Legacy, dominio público CC0).',
        textAlign: TextAlign.center,
        style: TextStyle(color: ColoresApp.textoSecundario),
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
    if (v >= 100) return v.toStringAsFixed(0);
    if (v >= 10) return v.toStringAsFixed(1);
    return v.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alimento;
    final base = widget.base;
    final g = double.tryParse(_gramos.text.replaceAll(',', '.'));
    final gramosValidos = g != null && g > 0 && g <= 5000;
    final cantidad = g ?? 100;
    final grupos = <String, List<DefinicionNutriente>>{};
    for (final clave in base.nutrientes) {
      final d = definicionesNutrientes[clave];
      if (d != null) (grupos[d.grupo] ??= []).add(d);
    }
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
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
              style: const TextStyle(color: ColoresApp.textoSecundario),
            ),
          Text(
            '${a.categoria} · USDA FDC ${a.fdcId}',
            style: const TextStyle(
              fontSize: 12,
              color: ColoresApp.textoSecundario,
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
          if (gramosValidos)
            for (final e in grupos.entries)
              Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        e.key.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w800,
                          color: ColoresApp.textoSecundario,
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
            style: const TextStyle(
              fontSize: 11,
              color: ColoresApp.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

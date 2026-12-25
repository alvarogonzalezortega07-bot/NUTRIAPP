import '../../domain/alimentos/alimento.dart';
import '../../domain/dieta/plan.dart';

const _meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

String _f(double v) => v.toStringAsFixed(0);

class FilaAlimento {
  const FilaAlimento(this.nombre, this.gramos, this.kcal, this.estado);
  final String nombre;
  final String gramos;
  final String kcal;

  /// «crudo», «cocinado» o vacío (según la descripción del alimento).
  final String estado;
}

class OpcionPdf {
  const OpcionPdf(this.titulo, this.filas, this.totales);
  final String titulo;
  final List<FilaAlimento> filas;
  final String totales;
}

class ComidaPdf {
  const ComidaPdf(this.titulo, this.objetivo, this.opciones);
  final String titulo;
  final String objetivo;
  final List<OpcionPdf> opciones;
}

/// Contenido del PDF mensual, derivado únicamente del plan validado. El
/// PDF se dibuja a partir de aquí, de modo que PDF y datos coinciden.
class ContenidoPlan {
  ContenidoPlan(this.plan)
      : titulo = 'DIETA - ${_meses[plan.mes - 1]} ${plan.anio}',
        nombreArchivo =
            'NUTRIAPP_DIETA_${_meses[plan.mes - 1]}_${plan.anio}_v${plan.version}.pdf';

  final PlanMensual plan;
  final String titulo;
  final String nombreArchivo;

  /// ARQ-24: el modo real del plan (antes siempre «autónomo»).
  String get subtitulo =>
      'Versión ${plan.version} · generado el ${plan.creado.day.toString().padLeft(2, '0')}/'
      '${plan.creado.month.toString().padLeft(2, '0')}/${plan.creado.year} · '
      'modo ${plan.modo == 'autonomo' ? 'autónomo' : 'inteligente'}';

  List<(String, String)> get objetivos {
    final p = plan;
    return [
      ('Energía diaria', '${p.kcalObjetivo} kcal'),
      (
        'Proteínas',
        '${p.pctProteina} % · ${_f(p.kcalObjetivo * p.pctProteina / 100 / 4)} g',
      ),
      (
        'Grasas',
        '${p.pctGrasa} % · ${_f(p.kcalObjetivo * p.pctGrasa / 100 / 9)} g',
      ),
      (
        'Carbohidratos',
        '${p.pctCarbohidratos} % · ${_f(p.kcalObjetivo * p.pctCarbohidratos / 100 / 4)} g',
      ),
      ('Comidas al día', '${p.comidas.length}'),
      (
        'Excluidos (alergias e intolerancias)',
        p.alergenosExcluidos.isEmpty
            ? 'Ninguno'
            : p.alergenosExcluidos.map((a) => a.etiqueta).join(', '),
      ),
    ];
  }

  List<ComidaPdf> get comidas => [
        for (final c in plan.comidas)
          ComidaPdf(
            c.tipo.etiqueta.toUpperCase(),
            'Objetivo: ${c.kcalObjetivo} kcal',
            [
              for (var i = 0; i < c.alternativas.length; i++)
                () {
                  final alt = c.alternativas[i];
                  final t = alt.totales;
                  return OpcionPdf(
                    'Opción ${i + 1}',
                    [
                      for (final r in alt.raciones)
                        FilaAlimento(
                          r.nombre,
                          '${_f(r.gramos)} g',
                          '${_f(r.nutrientes.kcal)} kcal',
                          _estado(r.nombre),
                        ),
                    ],
                    '${_f(t.kcal)} kcal · P ${_f(t.proteinaG)} g · '
                        'G ${_f(t.grasaG)} g · HC ${_f(t.carbohidratosG)} g'
                        '${t.fibraG == null ? '' : ' · Fibra ${_f(t.fibraG!)} g'}',
                  );
                }(),
            ],
          ),
      ];

  static String _estado(String nombre) => EstadoPeso.deNombre(nombre).etiqueta;

  String get rotacion {
    final n = plan.comidas.isEmpty ? 1 : plan.comidas.first.alternativas.length;
    // ARQ-24: rotación por fecha absoluta, igual que vista y compra;
    // se dice la opción de hoy para poder seguirla desde el PDF.
    final hoy = DateTime.now();
    final opcionHoy = PlanMensual.opcionEnFecha(hoy, n) + 1;
    return 'Cada día se come una opción de cada comida, rotando por '
        'fecha (opción 1 a $n y vuelta a empezar). Hoy toca la opción '
        '$opcionHoy. La lista de la compra sigue la misma rotación.';
  }

  List<String> get avisos => [
        ...plan.avisos,
        if (plan.alergenosExcluidos.isNotEmpty) avisoEtiquetas,
      ];

  /// Sustituciones aplicadas en esta versión (historial).
  List<String> get cambios => plan.cambios;

  /// Seguridad alimentaria: la base describe alimentos genéricos; un
  /// producto envasado puede llevar ingredientes añadidos o trazas.
  static const avisoEtiquetas = 'Alergias e intolerancias: comprueba siempre '
      'la etiqueta de los productos envasados (pan, fiambres, conservas, '
      'bebidas vegetales); pueden contener ingredientes añadidos o trazas.';

  String get pie =>
      'Datos nutricionales: ${plan.fuenteDatos}. Plan orientativo generado por el '
      'motor de NUTRIAPP (modo ${plan.modo == 'autonomo' ? 'autónomo' : 'inteligente'}); '
      'no sustituye la valoración de un profesional '
      'sanitario. Revisa siempre la etiqueta de cada producto: el plan no garantiza '
      'la ausencia de trazas de alérgenos.';
}

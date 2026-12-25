import '../../domain/alimentos/alimento.dart';
import '../../domain/dieta/generador.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/motor/calculadora.dart';
import '../../domain/perfil/perfil.dart';

/// Origen de cada dato (módulo 20: distinguir mediciones, cálculos,
/// estimaciones y datos ausentes).
enum OrigenDato {
  usuario('Dato aportado por el usuario'),
  calculo('Cálculo del motor nutricional'),
  plan('Plan validado por el motor'),
  pendiente('Pendiente: sin datos todavía');

  const OrigenDato(this.etiqueta);
  final String etiqueta;
}

class SeccionInforme {
  const SeccionInforme(
    this.titulo,
    this.origen,
    this.filas, {
    this.notas = const [],
  });

  final String titulo;
  final OrigenDato origen;
  final List<(String, String)> filas;
  final List<String> notas;
}

/// Informe nutricional completo (modo autónomo). Sintetiza el perfil, los
/// cálculos y el plan vigente; las carpetas aún sin datos se declaran como
/// pendientes en lugar de inventar contenido. Texto en latín-1 (PDF).
class ContenidoInforme {
  ContenidoInforme(
    this.perfil, {
    required this.fecha,
    this.plan,
    this.sintesisClinica,
    this.suplementacion,
    this.evolucion,
  }) {
    _construir();
  }

  final PerfilNutricional perfil;
  final DateTime fecha;
  final PlanMensual? plan;

  /// Fuentes reales opcionales (ARQ-26): si existen, el informe las
  /// incorpora en vez de dejar la sección «pendiente» para siempre
  /// o contradecir el plan vigente.
  final String? sintesisClinica;
  final String? suplementacion;
  final String? evolucion;
  final List<SeccionInforme> secciones = [];
  final List<String> resumen = [];

  static const _meses = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
    'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  String get titulo => 'INFORME NUTRICIONAL COMPLETO';

  String get fechaTexto =>
      '${fecha.day} de ${_meses[fecha.month - 1]} de ${fecha.year}';

  String get nombreArchivo {
    String d(int n) => n.toString().padLeft(2, '0');
    return 'NUTRIAPP_INFORME_COMPLETO_${fecha.year}-${d(fecha.month)}-${d(fecha.day)}.pdf';
  }

  static String _n(double v, [int dec = 0]) =>
      v.toStringAsFixed(dec).replaceAll('.', ',');

  void _construir() {
    const calc = CalculadoraNutricional();
    final p = perfil;
    secciones.add(
      SeccionInforme('Perfil y objetivos', OrigenDato.usuario, [
        (
          'Edad',
          p.edadEn(fecha) == null ? 'Sin dato' : '${p.edadEn(fecha)} años'
        ),
        (
          'Sexo',
          p.sexo == null
              ? 'Sin dato'
              : (p.sexo!.name == 'hombre' ? 'Hombre' : 'Mujer'),
        ),
        ('Altura', p.alturaCm == null ? 'Sin dato' : '${_n(p.alturaCm!)} cm'),
        ('Peso', p.pesoKg == null ? 'Sin dato' : '${_n(p.pesoKg!, 1)} kg'),
        if (p.masaLibreGrasaKg != null)
          ('Masa libre de grasa', '${_n(p.masaLibreGrasaKg!, 1)} kg'),
        ('Actividad física', p.actividad.etiqueta),
        ('Sesiones de ejercicio', '${p.sesionesSemana} por semana'),
        ('Turnos rotatorios', p.turnosRotatorios ? 'Sí' : 'No'),
        ('Objetivo', p.objetivo?.etiqueta ?? 'Sin definir'),
        ('Comidas al día', '${p.numeroComidas}'),
      ]),
    );

    final datos = p.datosCorporales;
    if (datos == null) {
      secciones.add(
        const SeccionInforme(
          'Cálculos energéticos',
          OrigenDato.pendiente,
          [],
          notas: [
            'Faltan edad, sexo, altura o peso: no se calculan IMC, metabolismo '
                'basal ni objetivo calórico.',
          ],
        ),
      );
      resumen.add(
        'Perfil incompleto: completa edad, sexo, altura y peso para '
        'obtener los cálculos y generar la dieta.',
      );
    } else {
      final imc = calc.imc(datos.pesoKg, datos.alturaCm);
      final cat = calc.categoriaImc(imc);
      final tmb = calc.calcularTmb(datos).valor;
      final filas = <(String, String)>[
        ('IMC', '${_n(imc, 1)} (${cat.etiqueta})'),
      ];
      final notas = <String>[
        'IMC = peso / altura² (OMS). No distingue masa grasa y muscular.',
      ];
      final par = GeneradorDietas(
        BaseAlimentos(fuente: '', alimentos: const []),
      ).parametrosDesdePerfil(p).valor;
      if (tmb != null) {
        // ARQ-16/24: mismo factor reconciliado que el generador.
        final (factor, avisoActividad) =
            calc.factorActividadReconciliado(p.actividad, p.sesionesSemana);
        final get = tmb.kcal * factor;
        filas.addAll([
          (
            'Metabolismo basal',
            '${_n(tmb.kcal)} kcal/día (${tmb.metodo.nombre})',
          ),
          (
            'Gasto energético total',
            '${_n(get)} kcal/día (factor ${_n(factor, 3)})',
          ),
        ]);
        notas.addAll(tmb.supuestos);
        if (avisoActividad != null) notas.add(avisoActividad);
        if (par != null) {
          final ajuste = PoliticaObjetivos.ajustePct(p.objetivo);
          filas.addAll([
            ('Ajuste por objetivo', '${ajuste > 0 ? '+' : ''}${_n(ajuste)} %'),
            ('Objetivo calórico', '${par.kcalDia} kcal/día'),
            (
              'Reparto de macronutrientes',
              'P ${par.reparto.pctProteina} % · G ${par.reparto.pctGrasa} % · '
                  'HC ${par.reparto.pctCarbohidratos} %',
            ),
          ]);
          final m = calc.macros(par.kcalDia.toDouble(), par.reparto).valor;
          if (m != null) {
            filas.add((
              'Gramos diarios',
              'Proteínas ${_n(m.proteinaG)} g · Grasas ${_n(m.grasaG)} g · '
                  'Carbohidratos ${_n(m.carbohidratosG)} g',
            ));
          }
          notas.add(
            'El objetivo nunca se fija por debajo del metabolismo basal.',
          );
          resumen.add(
            'Objetivo calórico: ${par.kcalDia} kcal/día '
            '(${p.objetivo?.etiqueta.toLowerCase() ?? 'mantenimiento'}).',
          );
        }
      }
      resumen.insert(0, 'IMC ${_n(imc, 1)}: ${cat.etiqueta.toLowerCase()}.');
      secciones.add(
        SeccionInforme(
          'Cálculos energéticos',
          OrigenDato.calculo,
          filas,
          notas: notas,
        ),
      );
    }

    final alergias = p.alergias.map((a) => a.etiqueta).join(', ');
    final intolerancias = p.intolerancias.map((a) => a.etiqueta).join(', ');
    secciones.add(
      SeccionInforme(
        'Alergias, intolerancias y preferencias',
        OrigenDato.usuario,
        [
          ('Alergias', alergias.isEmpty ? 'Ninguna registrada' : alergias),
          (
            'Intolerancias',
            intolerancias.isEmpty ? 'Ninguna registrada' : intolerancias,
          ),
          for (final i in p.instrucciones)
            (
              i.tipo.etiqueta,
              '${i.texto} (${i.permanente ? 'permanente' : 'temporal'})',
            ),
        ],
        notas: [
          if (p.alergenosExcluidos.isNotEmpty)
            // ARQ-26: afirmación exacta. El analizador cruza por
            // fdcId con la base de 326 y avisa; los alimentos fuera
            // de esa base no tienen alérgenos conocidos.
            'Estos alérgenos se excluyen siempre del generador y las '
                'sustituciones. En el analizador se avisa cuando el alimento '
                'está en la base de 326 con alérgenos conocidos; fuera de '
                'ella no hay dato de alérgenos. Revisa también la etiqueta '
                'de los envasados.',
        ],
      ),
    );
    if (p.alergenosExcluidos.isNotEmpty) {
      resumen.add(
        'Exclusiones activas: ${p.alergenosExcluidos.map((a) => a.etiqueta).join(', ')}.',
      );
    }

    final pl = plan;
    if (pl == null) {
      secciones.add(
        const SeccionInforme(
          'Plan nutricional vigente',
          OrigenDato.pendiente,
          [],
          notas: [
            'No hay plan generado para el mes en curso. Pulsa GENERAR '
                'DIETA en DIETA ACTUAL.',
          ],
        ),
      );
    } else {
      secciones.add(
        SeccionInforme(
          'Plan nutricional vigente',
          OrigenDato.plan,
          [
            (
              'Plan',
              '${pl.id.replaceAll('_', ' ')} · modo ${pl.modo == 'autonomo' ? 'autónomo' : 'inteligente'}',
            ),
            ('Objetivo diario', '${pl.kcalObjetivo} kcal'),
            for (final c in pl.comidas)
              (
                c.tipo.etiqueta,
                '${c.kcalObjetivo} kcal · ${c.alternativas.length} opciones',
              ),
            if (pl.cambios.isNotEmpty)
              ('Sustituciones', '${pl.cambios.length}'),
          ],
          notas: ['Datos nutricionales: ${pl.fuenteDatos}.'],
        ),
      );
      resumen.add(
        'Plan vigente: versión ${pl.version}, ${pl.kcalObjetivo} kcal/día.',
      );
    }

    // ARQ-26: con fuente real la sección deja de ser «pendiente».
    for (final (t, fuente, pendiente) in [
      (
        'Síntesis de informes clínicos',
        sintesisClinica,
        'Se incorporará cuando se analicen documentos en INFORMES CLÍNICOS PERSONALES.',
      ),
      (
        'Suplementación',
        suplementacion,
        'Sin evaluación de suplementación registrada.',
      ),
      (
        'Evolución y progreso',
        evolucion,
        'Sin mediciones históricas registradas.',
      ),
    ]) {
      secciones.add(
        fuente == null
            ? SeccionInforme(t, OrigenDato.pendiente, const [], notas: [
                pendiente,
              ])
            : SeccionInforme(t, OrigenDato.calculo, const [], notas: [
                fuente,
              ]),
      );
    }
  }

  static const advertencias = [
    'Informe orientativo generado en el dispositivo por el motor autónomo de '
        'NUTRIAPP. No contiene diagnósticos ni sustituye la valoración de un '
        'profesional sanitario.',
    'Fórmulas: IMC (OMS); metabolismo basal Mifflin-St Jeor, Harris-Benedict '
        'revisada o Cunningham; factores de actividad de referencia. Datos de '
        'alimentos: USDA FoodData Central (CC0).',
  ];
}

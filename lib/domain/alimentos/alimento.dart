/// Base de alimentos (módulo 10). Valores por 100 g procedentes de USDA
/// FoodData Central (SR Legacy, CC0). Un nutriente desconocido es null.
library;

enum GrupoAlimento {
  proteina('Proteínas'),
  legumbre('Legumbres'),
  lacteo('Lácteos'),
  cereal('Cereales'),
  tuberculo('Tubérculos'),
  fruta('Frutas'),
  verdura('Verduras'),
  grasa('Grasas saludables'),
  frutosSecos('Frutos secos');

  const GrupoAlimento(this.etiqueta);
  final String etiqueta;

  static GrupoAlimento deClave(String c) => switch (c) {
        'frutos_secos' => GrupoAlimento.frutosSecos,
        _ => GrupoAlimento.values.byName(c),
      };
}

/// Los 14 alérgenos de declaración obligatoria en la UE
/// (Reglamento (UE) n.º 1169/2011, anexo II).
enum Alergeno {
  gluten('Gluten'),
  crustaceos('Crustáceos'),
  huevo('Huevo'),
  pescado('Pescado'),
  cacahuete('Cacahuete'),
  soja('Soja'),
  leche('Leche (incl. lactosa)'),
  frutosDeCascara('Frutos de cáscara'),
  apio('Apio'),
  mostaza('Mostaza'),
  sesamo('Sésamo'),
  sulfitos('Sulfitos'),
  altramuces('Altramuces'),
  moluscos('Moluscos');

  const Alergeno(this.etiqueta);
  final String etiqueta;

  static Alergeno deClave(String c) => switch (c) {
        'frutos_de_cascara' => Alergeno.frutosDeCascara,
        _ => Alergeno.values.byName(c),
      };
}

/// Papel culinario de un alimento dentro de las plantillas de comida
/// (reglas culinarias por categoría del generador).
enum RolCulinario {
  desayunoProteina('desayuno_proteina'),
  desayunoCereal('desayuno_cereal'),
  fruta('fruta'),
  frutoSeco('fruto_seco'),
  lacteoTentempie('lacteo_tentempie'),
  principalComida('principal_comida'),
  principalCena('principal_cena'),
  guarnicionComida('guarnicion_comida'),
  guarnicionCena('guarnicion_cena'),
  verdura('verdura'),
  grasa('grasa');

  const RolCulinario(this.clave);
  final String clave;

  static RolCulinario deClave(String c) =>
      values.firstWhere((r) => r.clave == c);
}

/// Estado en que se pesa el alimento (módulo 05): distingue peso crudo,
/// cocinado, escurrido y congelado a partir del nombre verificado.
enum EstadoPeso {
  crudo('crudo'),
  cocinado('cocinado'),
  escurrido('escurrido'),
  congelado('congelado'),
  tal('');

  const EstadoPeso(this.etiqueta);
  final String etiqueta;

  static EstadoPeso deNombre(String nombre) {
    final n = nombre.toLowerCase();
    if (n.contains('congelad')) return EstadoPeso.congelado;
    if (n.contains('escurrid')) return EstadoPeso.escurrido;
    if (n.contains('cocid') ||
        n.contains('asad') ||
        n.contains('tostad') ||
        n.contains('cocinad')) {
      return EstadoPeso.cocinado;
    }
    if (n.contains('crud')) return EstadoPeso.crudo;
    return EstadoPeso.tal;
  }
}

class Nutrientes {
  const Nutrientes({
    required this.kcal,
    required this.proteinaG,
    required this.grasaG,
    required this.carbohidratosG,
    this.fibraG,
  });

  static const cero = Nutrientes(
    kcal: 0,
    proteinaG: 0,
    grasaG: 0,
    carbohidratosG: 0,
    fibraG: 0,
  );

  final double kcal;
  final double proteinaG;
  final double grasaG;
  final double carbohidratosG;

  /// null = sin dato en la fuente.
  final double? fibraG;

  Nutrientes escalar(double factor) => Nutrientes(
        kcal: kcal * factor,
        proteinaG: proteinaG * factor,
        grasaG: grasaG * factor,
        carbohidratosG: carbohidratosG * factor,
        fibraG: fibraG == null ? null : fibraG! * factor,
      );

  Nutrientes operator +(Nutrientes o) => Nutrientes(
        kcal: kcal + o.kcal,
        proteinaG: proteinaG + o.proteinaG,
        grasaG: grasaG + o.grasaG,
        carbohidratosG: carbohidratosG + o.carbohidratosG,
        fibraG:
            (fibraG == null || o.fibraG == null) ? null : fibraG! + o.fibraG!,
      );

  Map<String, Object?> aJson() => {
        'kcal': kcal,
        'proteina_g': proteinaG,
        'grasa_g': grasaG,
        'carbohidratos_g': carbohidratosG,
        'fibra_g': fibraG,
      };

  static Nutrientes deJson(Map<String, Object?> j) => Nutrientes(
        kcal: (j['kcal']! as num).toDouble(),
        proteinaG: (j['proteina_g']! as num).toDouble(),
        grasaG: (j['grasa_g']! as num).toDouble(),
        carbohidratosG: (j['carbohidratos_g']! as num).toDouble(),
        fibraG: (j['fibra_g'] as num?)?.toDouble(),
      );
}

class Alimento {
  const Alimento({
    required this.id,
    required this.nombre,
    required this.grupo,
    required this.alergenos,
    required this.fdcId,
    required this.por100g,
    this.roles = const {},
    this.racionMinG,
    this.racionMaxG,
    this.frecuencia = 2,
    this.micros = const {},
  });

  final String id;
  final String nombre;
  final GrupoAlimento grupo;
  final Set<Alergeno> alergenos;
  final int fdcId;
  final Nutrientes por100g;

  /// Momentos de comida en los que el generador puede usarlo. Vacío = solo
  /// consulta y análisis.
  final Set<RolCulinario> roles;

  /// Ración realista (g) cuando difiere de la del hueco de la plantilla.
  final double? racionMinG;
  final double? racionMaxG;

  /// 3 = habitual en la dieta mediterránea española, 2 = frecuente,
  /// 1 = ocasional. Pondera la rotación del generador.
  final int frecuencia;

  /// Resto de nutrientes por 100 g (vitaminas, minerales, sodio…), con su
  /// clave USDA en español (p. ej. «calcio_mg»). null = sin dato.
  final Map<String, double?> micros;

  Nutrientes paraGramos(double g) => por100g.escalar(g / 100);
}

class BaseAlimentos {
  BaseAlimentos({required this.fuente, required this.alimentos})
      : _porId = {for (final a in alimentos) a.id: a};

  final String fuente;
  final List<Alimento> alimentos;
  final Map<String, Alimento> _porId;

  Alimento? porId(String id) => _porId[id];

  List<Alimento> delGrupo(GrupoAlimento g) => [
        for (final a in alimentos)
          if (a.grupo == g) a,
      ];

  static BaseAlimentos deJson(Map<String, Object?> j) {
    final lista = (j['alimentos']! as List<Object?>).map(
      (e) => (e! as Map<Object?, Object?>).cast<String, Object?>(),
    );
    return BaseAlimentos(
      fuente: '${j['fuente']} · ${j['licencia']}',
      alimentos: [
        for (final a in lista)
          Alimento(
            id: a['id']! as String,
            nombre: a['nombre']! as String,
            grupo: GrupoAlimento.deClave(a['grupo']! as String),
            alergenos: {
              for (final x in (a['alergenos']! as List<Object?>))
                Alergeno.deClave(x! as String),
            },
            fdcId: (a['fdc_id']! as num).toInt(),
            por100g: Nutrientes.deJson(
              (a['por_100g']! as Map<Object?, Object?>).cast<String, Object?>(),
            ),
            roles: {
              for (final r in (a['roles'] as List<Object?>? ?? const []))
                RolCulinario.deClave(r! as String),
            },
            racionMinG: _racion(a['racion_g'], 0),
            racionMaxG: _racion(a['racion_g'], 1),
            frecuencia: (a['frecuencia'] as num?)?.toInt() ?? 2,
            micros: {
              for (final e in (a['por_100g']! as Map<Object?, Object?>).entries)
                if (!_macros.contains(e.key))
                  e.key! as String: (e.value as num?)?.toDouble(),
            },
          ),
      ],
    );
  }

  static const _macros = {'kcal', 'proteina_g', 'grasa_g', 'carbohidratos_g'};

  static double? _racion(Object? r, int i) =>
      r is List<Object?> ? (r[i]! as num).toDouble() : null;
}

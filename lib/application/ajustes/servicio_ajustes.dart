import 'package:flutter/foundation.dart';

/// Almacén de los ajustes del usuario.
abstract interface class RepositorioAjustes {
  Future<Map<String, Object?>> cargar();
  Future<void> guardar(Map<String, Object?> datos);
}

class RepositorioAjustesMemoria implements RepositorioAjustes {
  Map<String, Object?> _d = {};
  @override
  Future<Map<String, Object?>> cargar() async => Map.of(_d);
  @override
  Future<void> guardar(Map<String, Object?> datos) async => _d = Map.of(datos);
}

/// Ajustes persistentes (cifrados en el dispositivo). Se aplican al
/// instante en toda la app.
class ServicioAjustes {
  ServicioAjustes(this._repo);

  final RepositorioAjustes _repo;

  /// Escala del texto (accesibilidad): 0,9 – 1,4.
  final escalaTexto = ValueNotifier<double>(1.0);

  static const escalas = [0.9, 1.0, 1.15, 1.3, 1.4];

  /// El usuario abrió el «Inicio automático» de Xiaomi (no se puede leer).
  final inicioAutomaticoHecho = ValueNotifier<bool>(false);

  /// Última vez que se mostró la preparación automática (ms).
  int preparacionMostrada = 0;

  /// Preferencias visuales y generales (pantalla Ajustes del diseño).
  final visual = ValueNotifier<PreferenciasVisuales>(
    const PreferenciasVisuales(),
  );
  final general = ValueNotifier<PreferenciasGenerales>(
    const PreferenciasGenerales(),
  );

  Future<void> cambiarVisual(PreferenciasVisuales v) async {
    visual.value = v;
    final d = await _repo.cargar();
    d['visual'] = v.aJson();
    await _repo.guardar(d);
  }

  Future<void> cambiarGeneral(PreferenciasGenerales g) async {
    general.value = g;
    final d = await _repo.cargar();
    d['general'] = g.aJson();
    await _repo.guardar(d);
  }

  Future<void> marcarInicioAutomatico() async {
    inicioAutomaticoHecho.value = true;
    final d = await _repo.cargar();
    d['inicio_automatico'] = true;
    await _repo.guardar(d);
  }

  Future<void> marcarPreparacionMostrada(int ms) async {
    preparacionMostrada = ms;
    final d = await _repo.cargar();
    d['preparacion_mostrada'] = ms;
    await _repo.guardar(d);
  }

  Future<void> cargar() async {
    try {
      final d = await _repo.cargar();
      final e = (d['escala_texto'] as num?)?.toDouble();
      if (e != null && e >= 0.9 && e <= 1.4) escalaTexto.value = e;
      inicioAutomaticoHecho.value = d['inicio_automatico'] == true;
      preparacionMostrada = (d['preparacion_mostrada'] as num?)?.toInt() ?? 0;
      final v = d['visual'];
      if (v is Map) {
        visual.value = PreferenciasVisuales.deJson(v.cast<String, Object?>());
      }
      final g = d['general'];
      if (g is Map) {
        general.value = PreferenciasGenerales.deJson(g.cast<String, Object?>());
      }
    } on Object {
      // Sin ajustes guardados: valores por defecto.
    }
  }

  Future<void> cambiarEscala(double e) async {
    escalaTexto.value = e.clamp(0.9, 1.4);
    final d = await _repo.cargar();
    d['escala_texto'] = escalaTexto.value;
    await _repo.guardar(d);
  }
}

/// Modo visual de la app (Ajustes → Apariencia y visualización).
enum ModoVisual {
  futurista('MODO\nFUTURISTA'),
  confort('MODO\nCONFORT VISUAL'),
  nocturno('MODO\nNOCTURNO');

  const ModoVisual(this.etiqueta);
  final String etiqueta;
}

class PreferenciasVisuales {
  const PreferenciasVisuales({
    this.modo = ModoVisual.futurista,
    this.intensidad = 0.75,
    this.animaciones = true,
    this.resplandor = true,
    this.altoContraste = false,
    this.privacidadVisual = false,
  });

  final ModoVisual modo;

  /// Intensidad de los efectos luminosos (0 suave – 1 intenso).
  final double intensidad;
  final bool animaciones;
  final bool resplandor;
  final bool altoContraste;

  /// SEG-14: FLAG_SECURE (sin capturas ni miniatura en recientes).
  final bool privacidadVisual;

  PreferenciasVisuales copiar({
    ModoVisual? modo,
    double? intensidad,
    bool? animaciones,
    bool? resplandor,
    bool? altoContraste,
    bool? privacidadVisual,
  }) =>
      PreferenciasVisuales(
        modo: modo ?? this.modo,
        intensidad: intensidad ?? this.intensidad,
        animaciones: animaciones ?? this.animaciones,
        resplandor: resplandor ?? this.resplandor,
        altoContraste: altoContraste ?? this.altoContraste,
        privacidadVisual: privacidadVisual ?? this.privacidadVisual,
      );

  Map<String, Object?> aJson() => {
        'modo': modo.name,
        'intensidad': intensidad,
        'animaciones': animaciones,
        'resplandor': resplandor,
        'alto_contraste': altoContraste,
        'privacidad_visual': privacidadVisual,
      };

  static PreferenciasVisuales deJson(Map<String, Object?> j) =>
      PreferenciasVisuales(
        modo: ModoVisual.values.where((m) => m.name == j['modo']).firstOrNull ??
            ModoVisual.futurista,
        intensidad: ((j['intensidad'] as num?)?.toDouble() ?? 0.75)
            .clamp(0, 1)
            .toDouble(),
        animaciones: j['animaciones'] != false,
        resplandor: j['resplandor'] != false,
        altoContraste: j['alto_contraste'] == true,
        privacidadVisual: j['privacidad_visual'] == true,
      );
}

/// Datos generales y avisos (Ajustes → General, Notificaciones, Región).
class PreferenciasGenerales {
  const PreferenciasGenerales({
    this.nombre = '',
    this.correo = '',
    this.region = 'España (Península)',
    this.idioma = 'es',
    this.avisoComidas = false,
    this.avisoProgreso = false,
    this.avisoDietas = false,
    this.horasComidas = const {},
    this.horaProgreso = '09:00',
    this.diaProgreso = 1,
    this.copiaDiaria = true,
  });

  /// Copia automática diaria (instantánea verificada al abrir la app cada
  /// día). Activada por defecto.
  final bool copiaDiaria;

  final String nombre;
  final String correo;
  final String region;

  /// Idioma de la app: solo castellano (España) o inglés.
  final String idioma;

  /// Notificaciones (desactivadas hasta que el usuario las active y Android
  /// conceda el permiso).
  final bool avisoComidas;
  final bool avisoProgreso;
  final bool avisoDietas;

  /// Hora de cada comida («HH:mm») por tipo (desayuno, almuerzo…).
  final Map<String, String> horasComidas;

  /// Recordatorio semanal de seguimiento: hora y día (1 lunes … 7 domingo).
  final String horaProgreso;
  final int diaProgreso;

  static const regiones = [
    'España (Península)',
    'España (Canarias)',
    'España (Baleares)',
    'España (Ceuta y Melilla)',
  ];
  static const idiomas = {'es': 'Castellano (España)', 'en': 'English'};

  static const horasPorDefecto = {
    'desayuno': '08:00',
    'mediaManana': '11:00',
    'almuerzo': '14:00',
    'merienda': '17:30',
    'cena': '21:00',
  };

  static (int, int) horaDe(String t) {
    final p = t.split(':');
    final h = int.tryParse(p.first) ?? 9;
    final m = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
    return (h.clamp(0, 23), m.clamp(0, 59));
  }

  String horaComida(String tipo) =>
      horasComidas[tipo] ?? horasPorDefecto[tipo] ?? '09:00';

  PreferenciasGenerales copiar({
    String? nombre,
    String? correo,
    String? region,
    String? idioma,
    bool? avisoComidas,
    bool? avisoProgreso,
    bool? avisoDietas,
    Map<String, String>? horasComidas,
    String? horaProgreso,
    int? diaProgreso,
    bool? copiaDiaria,
  }) =>
      PreferenciasGenerales(
        nombre: nombre ?? this.nombre,
        correo: correo ?? this.correo,
        region: region ?? this.region,
        idioma: idioma ?? this.idioma,
        avisoComidas: avisoComidas ?? this.avisoComidas,
        avisoProgreso: avisoProgreso ?? this.avisoProgreso,
        avisoDietas: avisoDietas ?? this.avisoDietas,
        horasComidas: horasComidas ?? this.horasComidas,
        horaProgreso: horaProgreso ?? this.horaProgreso,
        diaProgreso: diaProgreso ?? this.diaProgreso,
        copiaDiaria: copiaDiaria ?? this.copiaDiaria,
      );

  Map<String, Object?> aJson() => {
        'nombre': nombre,
        'correo': correo,
        'region': region,
        'idioma': idioma,
        'aviso_comidas': avisoComidas,
        'aviso_progreso': avisoProgreso,
        'aviso_dietas': avisoDietas,
        'horas_comidas': horasComidas,
        'hora_progreso': horaProgreso,
        'dia_progreso': diaProgreso,
        'copia_diaria': copiaDiaria,
      };

  /// Compatibilidad: los ajustes guardados por versiones anteriores (con los
  /// avisos «activos» sin que existieran) se leen como desactivados para no
  /// enviar notificaciones que el usuario nunca autorizó.
  static PreferenciasGenerales deJson(Map<String, Object?> j) {
    final reales = j.containsKey('horas_comidas');
    final horas = <String, String>{};
    final h = j['horas_comidas'];
    if (h is Map) {
      for (final e in h.entries) {
        if (e.value is String && horasPorDefecto.containsKey(e.key)) {
          horas[e.key as String] = e.value as String;
        }
      }
    }
    return PreferenciasGenerales(
      nombre: (j['nombre'] as String?) ?? '',
      correo: (j['correo'] as String?) ?? '',
      region: regiones.contains(j['region'])
          ? j['region']! as String
          : regiones.first,
      idioma: idiomas.containsKey(j['idioma']) ? j['idioma']! as String : 'es',
      avisoComidas: reales && j['aviso_comidas'] == true,
      avisoProgreso: reales && j['aviso_progreso'] == true,
      avisoDietas: reales && j['aviso_dietas'] == true,
      horasComidas: horas,
      horaProgreso: (j['hora_progreso'] as String?) ?? '09:00',
      diaProgreso: ((j['dia_progreso'] as num?)?.toInt() ?? 1).clamp(1, 7),
      copiaDiaria: j['copia_diaria'] != false,
    );
  }
}

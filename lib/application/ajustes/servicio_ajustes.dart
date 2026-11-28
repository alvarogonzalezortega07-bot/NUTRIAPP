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
  final visual = ValueNotifier<PreferenciasVisuales>(const PreferenciasVisuales());
  final general = ValueNotifier<PreferenciasGenerales>(const PreferenciasGenerales());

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
      if (v is Map) visual.value = PreferenciasVisuales.deJson(v.cast<String, Object?>());
      final g = d['general'];
      if (g is Map) general.value = PreferenciasGenerales.deJson(g.cast<String, Object?>());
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
  });

  final ModoVisual modo;

  /// Intensidad de los efectos luminosos (0 suave – 1 intenso).
  final double intensidad;
  final bool animaciones;
  final bool resplandor;
  final bool altoContraste;

  PreferenciasVisuales copiar(
          {ModoVisual? modo, double? intensidad, bool? animaciones, bool? resplandor, bool? altoContraste}) =>
      PreferenciasVisuales(
        modo: modo ?? this.modo,
        intensidad: intensidad ?? this.intensidad,
        animaciones: animaciones ?? this.animaciones,
        resplandor: resplandor ?? this.resplandor,
        altoContraste: altoContraste ?? this.altoContraste,
      );

  Map<String, Object?> aJson() => {
        'modo': modo.name,
        'intensidad': intensidad,
        'animaciones': animaciones,
        'resplandor': resplandor,
        'alto_contraste': altoContraste,
      };

  static PreferenciasVisuales deJson(Map<String, Object?> j) => PreferenciasVisuales(
        modo: ModoVisual.values.where((m) => m.name == j['modo']).firstOrNull ?? ModoVisual.futurista,
        intensidad: ((j['intensidad'] as num?)?.toDouble() ?? 0.75).clamp(0, 1).toDouble(),
        animaciones: j['animaciones'] != false,
        resplandor: j['resplandor'] != false,
        altoContraste: j['alto_contraste'] == true,
      );
}

/// Datos generales y avisos (Ajustes → General, Notificaciones, Región).
class PreferenciasGenerales {
  const PreferenciasGenerales({
    this.nombre = '',
    this.correo = '',
    this.region = 'España (Península)',
    this.avisoComidas = true,
    this.avisoProgreso = true,
    this.avisoDietas = true,
  });

  final String nombre;
  final String correo;
  final String region;
  final bool avisoComidas;
  final bool avisoProgreso;
  final bool avisoDietas;

  static const regiones = ['España (Península)', 'España (Canarias)', 'España (Baleares)', 'España (Ceuta y Melilla)'];

  PreferenciasGenerales copiar({
    String? nombre,
    String? correo,
    String? region,
    bool? avisoComidas,
    bool? avisoProgreso,
    bool? avisoDietas,
  }) =>
      PreferenciasGenerales(
        nombre: nombre ?? this.nombre,
        correo: correo ?? this.correo,
        region: region ?? this.region,
        avisoComidas: avisoComidas ?? this.avisoComidas,
        avisoProgreso: avisoProgreso ?? this.avisoProgreso,
        avisoDietas: avisoDietas ?? this.avisoDietas,
      );

  Map<String, Object?> aJson() => {
        'nombre': nombre,
        'correo': correo,
        'region': region,
        'aviso_comidas': avisoComidas,
        'aviso_progreso': avisoProgreso,
        'aviso_dietas': avisoDietas,
      };

  static PreferenciasGenerales deJson(Map<String, Object?> j) => PreferenciasGenerales(
        nombre: (j['nombre'] as String?) ?? '',
        correo: (j['correo'] as String?) ?? '',
        region: regiones.contains(j['region']) ? j['region']! as String : regiones.first,
        avisoComidas: j['aviso_comidas'] != false,
        avisoProgreso: j['aviso_progreso'] != false,
        avisoDietas: j['aviso_dietas'] != false,
      );
}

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

enum ModoVisual {
  futurista('Futurista'),
  confort('Confort visual'),
  nocturno('Nocturno');

  const ModoVisual(this.etiqueta);
  final String etiqueta;
}

typedef AspectoVisual = ({
  ModoVisual modo,
  double intensidad,
  bool animaciones,
  bool resplandor,
  bool altoContraste,
});

const AspectoVisual aspectoInicial = (
  modo: ModoVisual.futurista,
  intensidad: .75,
  animaciones: true,
  resplandor: true,
  altoContraste: false,
);

extension CambiosAspecto on AspectoVisual {
  AspectoVisual copiar({
    ModoVisual? modo,
    double? intensidad,
    bool? animaciones,
    bool? resplandor,
    bool? altoContraste,
  }) =>
      (
        modo: modo ?? this.modo,
        intensidad: intensidad ?? this.intensidad,
        animaciones: animaciones ?? this.animaciones,
        resplandor: resplandor ?? this.resplandor,
        altoContraste: altoContraste ?? this.altoContraste,
      );
}

/// Ajustes persistentes (cifrados en el dispositivo). Se aplican al
/// instante en toda la app.
class ServicioAjustes {
  ServicioAjustes(this._repo);

  final RepositorioAjustes _repo;

  final aspecto = ValueNotifier<AspectoVisual>(aspectoInicial);
  Future<void> _escritura = Future.value();

  Future<void> _guardar(Map<String, Object?> cambios) {
    final nueva = _escritura.then((_) async {
      final datos = await _repo.cargar();
      datos.addAll(cambios);
      await _repo.guardar(datos);
    });
    _escritura =
        nueva.then((_) {}, onError: (Object error, StackTrace pila) {});
    return nueva;
  }

  Future<void> cambiarAspecto(AspectoVisual visual) async {
    final anterior = aspecto.value;
    aspecto.value = visual;
    try {
      await _guardar({
        'modo_visual': visual.modo.name,
        'intensidad_luminosa': visual.intensidad,
        'animaciones_visuales': visual.animaciones,
        'resplandor_visual': visual.resplandor,
        'alto_contraste': visual.altoContraste,
      });
    } catch (_) {
      if (aspecto.value == visual) aspecto.value = anterior;
      rethrow;
    }
  }

  /// Escala del texto (accesibilidad): 0,9 – 1,4.
  final escalaTexto = ValueNotifier<double>(1.0);

  static const escalas = [0.9, 1.0, 1.15, 1.3, 1.4];

  /// El usuario abrió el «Inicio automático» de Xiaomi (no se puede leer).
  final inicioAutomaticoHecho = ValueNotifier<bool>(false);

  /// Última vez que se mostró la preparación automática (ms).
  int preparacionMostrada = 0;

  Future<void> marcarInicioAutomatico() async {
    inicioAutomaticoHecho.value = true;
    await _guardar({'inicio_automatico': true});
  }

  Future<void> marcarPreparacionMostrada(int ms) async {
    preparacionMostrada = ms;
    await _guardar({'preparacion_mostrada': ms});
  }

  Future<void> cargar() async {
    try {
      await _escritura;
      final d = await _repo.cargar();
      final e = (d['escala_texto'] as num?)?.toDouble();
      if (e != null && e >= 0.9 && e <= 1.4) escalaTexto.value = e;
      final modo = ModoVisual.values
          .where((m) => m.name == d['modo_visual'])
          .firstOrNull;
      final intensidad = d['intensidad_luminosa'];
      aspecto.value = (
        modo: modo ?? aspectoInicial.modo,
        intensidad: intensidad is num && intensidad.isFinite
            ? intensidad.toDouble().clamp(0, 1)
            : aspectoInicial.intensidad,
        animaciones: d['animaciones_visuales'] != false,
        resplandor: d['resplandor_visual'] != false,
        altoContraste: d['alto_contraste'] == true,
      );
      inicioAutomaticoHecho.value = d['inicio_automatico'] == true;
      preparacionMostrada = (d['preparacion_mostrada'] as num?)?.toInt() ?? 0;
    } on Object {
      // Sin ajustes guardados: valores por defecto.
    }
  }

  Future<void> cambiarEscala(double e) async {
    escalaTexto.value = e.clamp(0.9, 1.4);
    await _guardar({'escala_texto': escalaTexto.value});
  }
}

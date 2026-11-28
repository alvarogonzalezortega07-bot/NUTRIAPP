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

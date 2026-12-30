import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

import '../motor_analisis.dart';

/// Lectura de la API térmica de Android. Los valores de estado siguen
/// PowerManager.THERMAL_STATUS_*; headroom es nulo si el dispositivo no lo
/// soporta. En plataformas sin el canal se permite continuar sin bloquear.
class EstadoTermico {
  const EstadoTermico({required this.estado, this.headroom});

  final int estado;
  final double? headroom;

  /// Evita iniciar otra inferencia cuando Android marca carga térmica moderada
  /// o la previsión se acerca al límite. Los umbrales son conservadores.
  /// RA3-IA-16: lectura imposible (estado fuera de rango, headroom
  /// NaN/infinito) no es «todo bien»: es desconocida y manda fail-closed.
  bool get lecturaValida =>
      estado >= 0 &&
      estado <= 6 &&
      (headroom == null || (headroom!.isFinite && headroom! >= 0));

  bool get posponerNuevaInferencia =>
      !lecturaValida || estado >= 2 || (headroom ?? 0) >= 0.90;

  /// Interrumpe la inferencia actual solo ante estado severo o crítico.
  bool get detenerInferencia => estado >= 3 || (headroom ?? 0) >= 1.0;
}

typedef LectorEstadoTermico = Future<EstadoTermico?> Function();
typedef EsperaTermica = Future<void> Function(Duration duracion);

class ProteccionTermica {
  ProteccionTermica({
    LectorEstadoTermico? leer,
    EsperaTermica? esperar,
    bool? exigirLectura,
  })  : _leer = leer ?? _leerAndroid,
        _esperar = esperar ?? ((duracion) => Future<void>.delayed(duracion)),
        // RA3-IA-16: en Android el canal existe; si no responde, la
        // protección no puede declararse cumplida (fail-open anterior:
        // cualquier fallo del canal permitía inferir sin térmica).
        // Fuera de Android no hay canal y no se bloquea.
        _exigirLectura = exigirLectura ??
            (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final bool _exigirLectura;

  static const _canal = MethodChannel('nutriapp/rendimiento');
  final LectorEstadoTermico _leer;
  final EsperaTermica _esperar;
  DateTime? _ultimaLectura;
  EstadoTermico? _ultimoEstado;
  Future<EstadoTermico?>? _lecturaEnCurso;

  Future<EstadoTermico?> _leerLimitado() {
    final ahora = DateTime.now();
    final anterior = _ultimaLectura;
    if (anterior != null &&
        ahora.difference(anterior) < const Duration(seconds: 10)) {
      return Future.value(_ultimoEstado);
    }
    return _lecturaEnCurso ??= _leer().then((estado) {
      _ultimoEstado = estado;
      _ultimaLectura = DateTime.now();
      return estado;
    }).whenComplete(() => _lecturaEnCurso = null);
  }

  static Future<EstadoTermico?> _leerAndroid() async {
    try {
      final r = await _canal.invokeMapMethod<Object?, Object?>('estadoTermico');
      if (r == null) return null;
      final estado = (r['estado'] as num?)?.toInt() ?? 0;
      final raw = r['headroom'];
      return EstadoTermico(
        estado: estado,
        headroom: raw is num ? raw.toDouble() : null,
      );
    } on Object {
      return null;
    }
  }

  /// Espera hasta tres intervalos de 10 s para no seguir calentando. Se lanza
  /// una pausa recuperable y el llamador guarda el último bloque completado.
  Future<void> comprobarAntesDeInferir() async {
    for (var intento = 0; intento <= 3; intento++) {
      final estado = await _leerLimitado();
      if (estado == null && !_exigirLectura) return;
      if (estado != null && !estado.posponerNuevaInferencia) return;
      if (intento == 3) throw const AnalisisPausadoPorTemperatura();
      await _esperar(const Duration(seconds: 10));
      // Tras el enfriamiento hay que releer: la caché de 10 s no debe
      // devolver el estado moderado anterior cuando el dispositivo ya bajó.
      _ultimaLectura = null;
    }
  }

  /// Mientras Gemma responde se comprueba cada 10 s, la frecuencia mínima
  /// prudente para no degradar la lectura de thermal headroom.
  Timer vigilar(Future<void> Function() alExceso) {
    var leyendo = false;
    var detenido = false;
    return Timer.periodic(const Duration(seconds: 10), (_) async {
      if (leyendo || detenido) return;
      leyendo = true;
      try {
        final estado = await _leerLimitado();
        if (estado?.detenerInferencia == true) {
          detenido = true;
          await alExceso();
        }
      } on Object {
        // Si el fabricante no implementa la API, continúa con el estado
        // conocido; no debe quedar una excepción suelta en el timer.
      } finally {
        leyendo = false;
      }
    });
  }
}

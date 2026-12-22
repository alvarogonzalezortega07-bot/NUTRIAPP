import 'package:flutter/services.dart';

import '../../application/sistema/servicio_sistema.dart';

/// Requisitos del sistema en Android (Sistema.kt).
class SistemaAndroid implements ServicioSistema {
  const SistemaAndroid();
  static const _canal = MethodChannel('nutriapp/sistema');

  @override
  Future<EstadoSistema> estado() async {
    final m =
        await _canal.invokeMapMethod<String, Object?>('estado') ?? const {};
    return EstadoSistema(
      permisoInstalar: m['permisoInstalar'] == true,
      bateriaLibre: m['bateriaLibre'] == true,
      esXiaomi: m['esXiaomi'] == true,
    );
  }

  @override
  Future<void> pedirInstalar() => _canal.invokeMethod<void>('pedirInstalar');
  @override
  Future<void> pedirBateria() => _canal.invokeMethod<void>('pedirBateria');
  @override
  Future<void> abrirInicioAutomatico() =>
      _canal.invokeMethod<void>('inicioAutomatico');
}

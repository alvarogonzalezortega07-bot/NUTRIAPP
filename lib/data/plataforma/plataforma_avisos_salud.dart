import 'dart:convert';

import 'package:flutter/services.dart';

import '../../application/avisos/servicio_avisos.dart';
import '../../application/salud/servicio_salud.dart';

/// Notificaciones locales de Android (Avisos.kt).
class PlanificadorAvisosAndroid implements PlanificadorAvisos {
  const PlanificadorAvisosAndroid();
  static const _canal = MethodChannel('nutriapp/avisos');

  @override
  Future<bool> permiso() async =>
      await _canal.invokeMethod<bool>('permiso') ?? false;

  @override
  Future<bool> pedirPermiso() async =>
      await _canal.invokeMethod<bool>('pedirPermiso') ?? false;

  @override
  Future<int> programar(List<AvisoProgramado> avisos) async =>
      await _canal.invokeMethod<int>('programar', {
        'lista': jsonEncode([for (final a in avisos) a.aJson()]),
      }) ??
      0;
}

/// Health Connect en Android (Salud.kt), solo lectura.
class FuenteSaludAndroid implements FuenteSalud {
  const FuenteSaludAndroid();
  static const _canal = MethodChannel('nutriapp/salud');

  @override
  Future<EstadoSalud> estado() async {
    final m =
        await _canal.invokeMapMethod<String, Object?>('estado') ?? const {};
    return EstadoSalud(
      disponibilidad: (m['disponibilidad'] as String?) ?? 'no_disponible',
      concedidos: [
        for (final x in (m['concedidos'] as List<Object?>? ?? const []))
          x! as String,
      ],
      total: (m['total'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<List<String>> pedirPermisos() async => [
        for (final x
            in await _canal.invokeListMethod<Object?>('pedirPermisos') ??
                const [])
          x! as String,
      ];

  @override
  Future<List<LecturaSalud>> leer(DateTime desde) async {
    final l = await _canal.invokeListMethod<Object?>('leer', {
          'desde': desde.millisecondsSinceEpoch,
        }) ??
        const [];
    return [
      for (final x in l)
        if (x is Map)
          LecturaSalud(
            tipo: x['tipo']! as String,
            fecha: DateTime.fromMillisecondsSinceEpoch(
              (x['ms']! as num).toInt(),
            ),
            valor: (x['valor']! as num).toDouble(),
            origen: (x['origen'] as String?) ?? '',
          ),
    ];
  }

  @override
  Future<void> instalar() => _canal.invokeMethod<void>('instalar');

  @override
  Future<void> abrirAjustes() => _canal.invokeMethod<void>('abrirAjustes');
}

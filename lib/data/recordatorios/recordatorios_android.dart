import 'package:flutter/services.dart';

import '../../application/recordatorios/servicio_recordatorios.dart';

class RecordatoriosAndroid implements ProgramadorRecordatorios {
  static const _canal = MethodChannel('nutriapp/recordatorios');

  @override
  Future<bool> permiso() async =>
      await _canal.invokeMethod<bool>('permiso') ?? false;

  @override
  Future<void> abrirPermisos() => _canal.invokeMethod<void>('abrirPermisos');

  @override
  Future<List<Recordatorio>> listar() async {
    final datos = await _canal.invokeMapMethod<String, List<Object?>>('listar');
    return [
      for (final tipo in TipoRecordatorio.values)
        if (datos?[tipo.name]
            case [final bool activo, final int hora, final int minuto])
          Recordatorio(tipo: tipo, activo: activo, hora: hora, minuto: minuto)
        else
          Recordatorio(
              tipo: tipo, activo: false, hora: tipo.hora, minuto: tipo.minuto),
    ];
  }

  @override
  Future<void> guardar(Recordatorio recordatorio) =>
      _canal.invokeMethod<void>('guardar', {
        'tipo': recordatorio.tipo.name,
        'activo': recordatorio.activo,
        'hora': recordatorio.hora,
        'minuto': recordatorio.minuto,
      });
}

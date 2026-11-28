import 'package:health/health.dart';

import '../../application/evolucion/servicio_evolucion.dart';
import '../../domain/evolucion/medicion.dart';

class FuenteHealthConnect implements FuenteMediciones {
  final _health = Health();
  static const _tipos = [HealthDataType.WEIGHT];
  static const _acceso = [HealthDataAccess.READ];

  @override
  Future<List<Medicion>> leer(DateTime fin) async {
    await _health.configure();
    final estado = await _health.getHealthConnectSdkStatus();
    if (estado == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
      throw const AccesoMediciones(
          'Instala o actualiza Health Connect desde Google Play.');
    }
    if (estado != HealthConnectSdkStatus.sdkAvailable) {
      throw const AccesoMediciones(
          'Health Connect no está disponible en este dispositivo o perfil.');
    }
    if (await _health.hasPermissions(_tipos, permissions: _acceso) != true) {
      await _health.requestAuthorization(_tipos, permissions: _acceso);
    }
    if (await _health.hasPermissions(_tipos, permissions: _acceso) != true) {
      throw const AccesoMediciones(
          'Autoriza la lectura del peso en Health Connect para importar.');
    }
    final datos = await _health.getHealthDataFromTypes(
      types: _tipos,
      startTime: fin.subtract(const Duration(days: 30)),
      endTime: fin,
    );
    return [
      for (final punto in datos)
        if (punto.value case NumericHealthValue(numericValue: final valor))
          if (punto.unit == HealthDataUnit.KILOGRAM &&
              Medicion.validar(peso: valor.toDouble()).isEmpty)
            Medicion(
              fecha: punto.dateFrom.toLocal(),
              pesoKg: valor.toDouble(),
              origen: punto.sourceName.isEmpty
                  ? 'Health Connect'
                  : 'Health Connect · ${punto.sourceName}',
            ),
    ];
  }
}

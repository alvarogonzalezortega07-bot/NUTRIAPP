import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/recordatorios/servicio_recordatorios.dart';
import 'package:nutriapp/data/recordatorios/recordatorios_android.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canal = MethodChannel('nutriapp/recordatorios');
  test(
      'el puente de Android conserva horarios y distingue avisos diarios y mensuales',
      () async {
    final datos = <String, List<Object?>>{};
    final mensajero =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    mensajero.setMockMethodCallHandler(canal, (llamada) async {
      switch (llamada.method) {
        case 'permiso':
          return true;
        case 'guardar':
          final argumentos = llamada.arguments as Map<Object?, Object?>;
          datos[argumentos['tipo'] as String] = [
            argumentos['activo'],
            argumentos['hora'],
            argumentos['minuto'],
          ];
          return null;
        case 'listar':
          return datos;
      }
      return null;
    });
    addTearDown(() => mensajero.setMockMethodCallHandler(canal, null));

    final puente = RecordatoriosAndroid();
    final iniciales = await puente.listar();
    expect(iniciales.length, TipoRecordatorio.values.length);
    expect(iniciales.every((r) => !r.activo), isTrue);
    expect(await puente.permiso(), isTrue);
    final dieta = iniciales.singleWhere((r) => r.tipo.mensual);
    await puente.guardar(dieta.copiar(activo: true, hora: 17, minuto: 25));
    final recargados = await RecordatoriosAndroid().listar();
    final guardado = recargados.singleWhere((r) => r.activo);
    expect((guardado.tipo, guardado.hora, guardado.minuto),
        (TipoRecordatorio.dieta, 17, 25));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/ia/politica_e2e.dart';

void main() {
  test('en producción el agente arranca al abrir y puede descargar Gemma', () {
    expect(arrancarAgenteAlAbrir(e2e: false, e2eModelo: false), isTrue);
    expect(
      omitirDescargaRealEnE2eActualizacion(e2e: false, e2eModelo: false),
      isFalse,
    );
  });

  test(
    'el E2E de actualización no arranca el agente ni descarga el modelo real',
    () {
      expect(arrancarAgenteAlAbrir(e2e: true, e2eModelo: false), isFalse);
      expect(
        omitirDescargaRealEnE2eActualizacion(e2e: true, e2eModelo: false),
        isTrue,
      );
    },
  );

  test('el E2E del fixture no usa la omisión de actualización', () {
    expect(esE2eActualizacion(e2e: true, e2eModelo: true), isFalse);
    expect(arrancarAgenteAlAbrir(e2e: true, e2eModelo: true), isTrue);
    expect(
      omitirDescargaRealEnE2eActualizacion(e2e: true, e2eModelo: true),
      isFalse,
    );
  });

  test('el E2E omite la puerta de usuario y contraseña local', () {
    expect(omitirAccesoLocalEnE2e(e2e: true), isTrue);
    expect(omitirAccesoLocalEnE2e(e2e: false), isFalse);
  });
}

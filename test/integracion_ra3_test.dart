// Guardas de integración RA3: combinaciones entre bloques que
// ningún bloque probaba por separado. La resolución del conflicto
// clínico/SEG en servicio_copias.dart conserva el parser estricto
// fuera de interfaz de RA3-SEG-18/26 y la validación JSON finita
// con tope de profundidad de RA3-ARQ-16.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';

Uint8List _paquete(String json) => Uint8List.fromList(utf8.encode(json));

void main() {
  group('Integración RA3 clínico+SEG: parsearPaqueteCopia', () {
    test('acepta una copia válida formato 2', () {
      final contenido = parsearPaqueteCopia(_paquete(
        '{"app":"NUTRIAPP","formato":2,'
        '"creada":"2026-01-01T00:00:00Z",'
        '"documentos":{"perfil":{"peso":80}}}',
      ));
      expect(contenido.documentos['perfil']?['peso'], 80);
    });

    test('RA3-ARQ-16: número no finito (1e999) se rechaza', () {
      expect(
        () => parsearPaqueteCopia(_paquete(
          '{"app":"NUTRIAPP","formato":2,'
          '"creada":"2026-01-01T00:00:00Z",'
          '"documentos":{"perfil":{"peso":1e999}}}',
        )),
        throwsA(isA<CopiaNoValida>()),
      );
    });

    test('RA3-ARQ-16: anidamiento extremo se rechaza sin explotar', () {
      final profundo = '${'{"a":' * 80}1${'}' * 80}';
      expect(
        () => parsearPaqueteCopia(_paquete(
          '{"app":"NUTRIAPP","formato":2,'
          '"creada":"2026-01-01T00:00:00Z",'
          '"documentos":{"perfil":$profundo}}',
        )),
        throwsA(isA<CopiaNoValida>()),
      );
    });

    test('RA3-ARQ-16/SEG-26: tipos de formato y creada validados', () {
      for (final json in [
        '{"app":"NUTRIAPP","formato":"dos",'
            '"creada":"2026-01-01T00:00:00Z","documentos":{"perfil":{}}}',
        '{"app":"NUTRIAPP","formato":2,"creada":42,'
            '"documentos":{"perfil":{}}}',
      ]) {
        expect(
          () => parsearPaqueteCopia(_paquete(json)),
          throwsA(isA<CopiaNoValida>()),
        );
      }
    });
  });
}

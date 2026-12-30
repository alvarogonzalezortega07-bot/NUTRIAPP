// SEG-16: textos de privacidad exactos; prohibidas las sobreafirmaciones.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SEG-16 no quedan textos de privacidad falsos en la UI', () {
    final prohibidos = [
      'Nadie más la ve',
      'ningún informe sale del dispositivo',
      'sin enviarlos a internet',
      'no se envía a ningún servidor',
      'Todo guardado en este dispositivo',
      'Keystore y llave_auto.json',
      'Health Connect (Google Fit)',
      'No incluye datos de salud',
      'Gestionar cuenta (perfil nutricional)',
    ];
    final archivos = Directory('lib/presentation')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final f in archivos) {
      final texto = f.readAsStringSync();
      for (final p in prohibidos) {
        expect(texto, isNot(contains(p)), reason: '${f.path}: $p');
      }
    }
  });

  test('SEG-16 política interna versionada y frase Drive explicada', () {
    final privacidad = File(
      'lib/presentation/pantallas/privacidad.dart',
    ).readAsStringSync();
    expect(privacidad, contains("static const version = '1'"));
    expect(privacidad, contains('Sin tu frase no hay recuperación'));
    final ajustes = [
      'lib/presentation/pantallas/ajustes.dart',
      'lib/presentation/pantallas/ajustes_dialogos.dart',
    ].map((r) => File(r).readAsStringSync()).join();
    expect(ajustes, contains('Frase de la copia en Drive'));
    expect(ajustes, contains('Eliminar mi cuenta de NUTRIAPP'));
    expect(ajustes, contains('Borrar copia de Google Drive'));
  });
}

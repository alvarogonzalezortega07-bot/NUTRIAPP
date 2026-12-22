import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/clinico/repositorio_clinico_cifrado.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';

DocumentoClinico _d(String id) => DocumentoClinico(
      id: id,
      nombre: '$id.pdf',
      subido: DateTime(2026, 11, 27),
      paginas: 3,
      estado: EstadoAnalisis.pendiente,
    );

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('clinico'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('guardados simultáneos: no se pierde ningún documento', () async {
    final almacen = AlmacenCifrado(
      clave: AlmacenClaveMemoria(),
      directorio: () async => dir,
    );
    final repo = RepositorioClinicoCifrado(almacen);
    // Análisis en segundo plano + documentos nuevos + resumen de la IA, a la vez.
    await Future.wait([
      for (var i = 0; i < 8; i++) repo.guardar(_d('doc$i')),
      repo.guardarNarrativa('Resumen', DateTime(2026, 11, 27)),
      for (var i = 0; i < 8; i++)
        repo.guardar(_d('doc$i').copiar(paginasAnalizadas: 2)),
    ]);
    final docs = await repo.listar();
    expect(docs.length, 8);
    expect(docs.every((d) => d.paginasAnalizadas == 2), isTrue);
    expect((await repo.narrativa())?.$1, 'Resumen');
  });

  test(
    'los datos siguen ahí al reabrir la app (como tras una actualización)',
    () async {
      final clave = AlmacenClaveMemoria();
      final repo = RepositorioClinicoCifrado(
        AlmacenCifrado(clave: clave, directorio: () async => dir),
      );
      await repo.guardar(_d('analitica'));
      await repo.guardarOriginal(
        'analitica',
        'analitica.pdf',
        Uint8List.fromList([1, 2, 3]),
      );
      // Nueva instancia con la misma carpeta y la misma clave del Keystore.
      final otra = RepositorioClinicoCifrado(
        AlmacenCifrado(clave: clave, directorio: () async => dir),
      );
      expect((await otra.listar()).single.id, 'analitica');
      expect(await otra.original('analitica'), [1, 2, 3]);
    },
  );
}

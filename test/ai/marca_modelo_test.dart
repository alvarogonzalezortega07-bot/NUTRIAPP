import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/descargas/descarga_verificada.dart';
import 'package:nutriapp/data/descargas/marca_modelo.dart';

Future<String> _sha(List<int> d) async => (await Sha256().hash(d))
    .bytes
    .map((x) => x.toRadixString(16).padLeft(2, '0'))
    .join();

void main() {
  test('la marca nueva serializa sha, tamaño y mtime', () {
    const m = MarcaModelo(sha256: 'abc', tamano: 10, mtimeMs: 99);
    expect(m.serializar(), 'abc|10|99');
    final p = MarcaModelo.parsear('abc|10|99')!;
    expect(p.sha256, 'abc');
    expect(p.tamano, 10);
    expect(p.mtimeMs, 99);
  });

  test('IA-07 la marca legado (solo SHA) exige re-hash una vez', () {
    final p = MarcaModelo.parsear('deadbeef')!;
    expect(p.esLegado, isTrue);
    expect(
      p.coincideSinRehash(
        shaEsperado: 'deadbeef',
        tamanoArchivo: 123,
        mtimeArchivoMs: 1,
      ),
      isFalse,
    );
    expect(p.requiereRehash(tamanoArchivo: 123, mtimeArchivoMs: 1), isTrue);
  });

  test(
    'listo omite el re-hash si tamaño, mtime y SHA de la marca coinciden',
    () async {
      final dir = Directory.systemTemp.createTempSync('marca');
      addTearDown(() => dir.deleteSync(recursive: true));
      final datos = List<int>.generate(2048, (i) => i % 256);
      final destino = File('${dir.path}/gemma.litertlm')
        ..writeAsBytesSync(datos);
      final sha = await _sha(datos);
      final mtime = destino.lastModifiedSync().millisecondsSinceEpoch;
      File('${destino.path}.ok')
          .writeAsStringSync('$sha|${datos.length}|$mtime');
      final d = DescargaVerificada(
        url: 'http://127.0.0.1/no-usar',
        destino: destino,
        tamano: datos.length,
        sha256: sha,
      );
      expect(await d.listo(), isTrue);
    },
  );

  test('si el mtime cambia se re-verifica SHA-256 y se actualiza la marca',
      () async {
    final dir = Directory.systemTemp.createTempSync('marca');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = List<int>.generate(1024, (i) => (i * 3) % 256);
    final destino = File('${dir.path}/gemma.litertlm')..writeAsBytesSync(datos);
    final sha = await _sha(datos);
    File('${destino.path}.ok').writeAsStringSync(
      '$sha|${datos.length}|1',
    );
    final d = DescargaVerificada(
      url: 'http://127.0.0.1/no-usar',
      destino: destino,
      tamano: datos.length,
      sha256: sha,
    );
    expect(await d.listo(), isTrue);
    final marca = MarcaModelo.parsear(
      File('${destino.path}.ok').readAsStringSync(),
    )!;
    expect(marca.mtimeMs, isNot(1));
    expect(marca.tamano, datos.length);
  });

  test('si el mtime cambia y el contenido ya no coincide, no está listo',
      () async {
    final dir = Directory.systemTemp.createTempSync('marca');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = List<int>.generate(512, (i) => i % 256);
    final destino = File('${dir.path}/gemma.litertlm')..writeAsBytesSync(datos);
    final sha = await _sha(datos);
    File('${destino.path}.ok').writeAsStringSync('$sha|${datos.length}|1');
    destino.writeAsBytesSync(List<int>.generate(512, (i) => 255 - (i % 256)));
    final d = DescargaVerificada(
      url: 'http://127.0.0.1/no-usar',
      destino: destino,
      tamano: datos.length,
      sha256: sha,
    );
    expect(await d.listo(), isFalse);
  });
}

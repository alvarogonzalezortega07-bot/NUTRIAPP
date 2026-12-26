import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/data/descargas/descarga_verificada.dart';

/// Servidor local que imita a Hugging Face: redirige a un «CDN» y admite
/// reanudar con la cabecera Range.
Future<(HttpServer, List<String>)> _servidor(List<int> datos) async {
  final rangos = <String>[];
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  s.listen((q) async {
    if (q.uri.path == '/modelo') {
      q.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/cdn/modelo');
      await q.response.close();
      return;
    }
    final r = q.headers.value(HttpHeaders.rangeHeader);
    rangos.add(r ?? '');
    var desde = 0;
    if (r != null) {
      desde = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(r)!.group(1)!);
      q.response.statusCode = HttpStatus.partialContent;
      // IA-09: un CDN correcto declara el rango exacto.
      q.response.headers.set(
        'content-range',
        'bytes $desde-${datos.length - 1}/${datos.length}',
      );
    }
    q.response.contentLength = datos.length - desde;
    q.response.add(datos.sublist(desde));
    await q.response.close();
  });
  return (s, rangos);
}

Future<String> _sha(List<int> d) async => (await Sha256().hash(d))
    .bytes
    .map((x) => x.toRadixString(16).padLeft(2, '0'))
    .join();

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('modelo'));
  tearDown(() => dir.deleteSync(recursive: true));

  test(
    'reanuda una descarga cortada, sigue la redirección y verifica SHA-256',
    () async {
      final datos = List<int>.generate(300000, (i) => (i * 7) % 256);
      final (srv, rangos) = await _servidor(datos);
      final destino = File('${dir.path}/modelos/gemma.litertlm');
      // Media descarga de una sesión anterior (la app se cerró).
      destino.parent.createSync(recursive: true);
      File('${destino.path}.parte').writeAsBytesSync(datos.sublist(0, 120000));
      final d = DescargaVerificada(
        url: 'http://127.0.0.1:${srv.port}/modelo',
        destino: destino,
        tamano: datos.length,
        sha256: await _sha(datos),
      );
      expect(await d.descargado(), 120000);
      final pcts = <int>[];
      await d.ejecutar(pcts.add);
      expect(rangos, ['bytes=120000-']); // solo pidió lo que faltaba
      expect(destino.readAsBytesSync(), datos);
      expect(await d.listo(), isTrue);
      expect(pcts.last, 100);
      await d.ejecutar((_) {});
      expect(
          rangos,
          [
            'bytes=120000-',
          ],
          reason: 'un modelo ya verificado no se vuelve a descargar');
      await srv.close(force: true);
    },
  );

  test(
    'una huella incorrecta descarta el archivo (nunca se usa un modelo dañado)',
    () async {
      final datos = List<int>.generate(5000, (i) => i % 256);
      final (srv, _) = await _servidor(datos);
      final destino = File('${dir.path}/modelos/gemma.litertlm');
      final d = DescargaVerificada(
        url: 'http://127.0.0.1:${srv.port}/modelo',
        destino: destino,
        tamano: datos.length,
        sha256: '0' * 64,
      );
      await expectLater(d.ejecutar((_) {}), throwsStateError);
      expect(await d.listo(), isFalse);
      expect(File('${destino.path}.parte').existsSync(), isFalse);
      await srv.close(force: true);
    },
  );
}

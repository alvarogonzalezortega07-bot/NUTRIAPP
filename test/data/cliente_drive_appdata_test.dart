import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutriapp/data/drive/cliente_drive_appdata.dart';

void main() {
  test('lista vacía, alta multipart, actualización y descarga', () async {
    final almacen = <String, Uint8List>{};
    var n = 0;
    final mock = MockClient((req) async {
      expect(req.headers['Authorization'], 'Bearer tok');
      if (req.method == 'GET' &&
          req.url.path.endsWith('/files') &&
          req.url.queryParameters['spaces'] == 'appDataFolder') {
        final q = req.url.queryParameters['q'] ?? '';
        final nombre = RegExp(r"name = '([^']+)'").firstMatch(q)?.group(1);
        final hits = [
          for (final e in almacen.entries)
            if (e.key.endsWith('|$nombre'))
              {
                'id': e.key.split('|').first,
                'name': nombre,
                'modifiedTime': '2026-12-21T10:00:00Z',
              },
        ];
        return http.Response(jsonEncode({'files': hits}), 200);
      }
      if (req.method == 'POST' &&
          req.url.queryParameters['uploadType'] == 'multipart') {
        n++;
        final id = 'id$n';
        final body = req.bodyBytes;
        final sep = utf8.encode('\r\n\r\n');
        var i = 0;
        var cortes = 0;
        while (i < body.length - 3) {
          if (body[i] == sep[0] &&
              body[i + 1] == sep[1] &&
              body[i + 2] == sep[2] &&
              body[i + 3] == sep[3]) {
            cortes++;
            if (cortes == 2) {
              final start = i + 4;
              final end = body.length -
                  utf8.encode('\r\n--nutriapp_drive_v1--\r\n').length;
              almacen['$id|nutriapp.copia'] = Uint8List.fromList(
                body.sublist(start, end),
              );
              break;
            }
          }
          i++;
        }
        return http.Response(
          jsonEncode({'id': id, 'name': 'nutriapp.copia'}),
          200,
        );
      }
      if (req.method == 'PATCH') {
        final id = req.url.pathSegments.last;
        almacen['$id|nutriapp.copia'] = Uint8List.fromList(
          utf8.encode('actualizado'),
        );
        return http.Response(
          jsonEncode({'id': id, 'name': 'nutriapp.copia'}),
          200,
        );
      }
      if (req.method == 'GET' && req.url.queryParameters['alt'] == 'media') {
        final id = req.url.pathSegments.last;
        final datos =
            almacen.entries.firstWhere((e) => e.key.startsWith('$id|')).value;
        return http.Response.bytes(datos, 200);
      }
      return http.Response('no', 404);
    });

    final drive = ClienteDriveAppDataHttp(
      tokenAcceso: () async => 'tok',
      cliente: mock,
    );
    expect(await drive.buscar('nutriapp.copia'), isNull);

    final creado = await drive.subir(
      nombre: 'nutriapp.copia',
      bytes: Uint8List.fromList(utf8.encode('hola')),
    );
    expect(creado.id, 'id1');
    final hallado = await drive.buscar('nutriapp.copia');
    expect(hallado!.id, 'id1');
    expect(utf8.decode(await drive.descargar('id1')), 'hola');

    await drive.subir(
      nombre: 'nutriapp.copia',
      bytes: Uint8List.fromList([1, 2, 3]),
      idExistente: 'id1',
    );
    expect(utf8.decode(await drive.descargar('id1')), 'actualizado');
  });

  test('sin red lanza ErrorDrive recuperable', () async {
    final mock = MockClient(
      (req) async => throw http.ClientException('offline'),
    );
    final drive = ClienteDriveAppDataHttp(
      tokenAcceso: () async => 'tok',
      cliente: mock,
    );
    expect(
      () => drive.buscar('nutriapp.copia'),
      throwsA(isA<ErrorDrive>().having((e) => e.sinRed, 'sinRed', isTrue)),
    );
  });

  test('memoria: vacío, subida y reintento tras fallo temporal', () async {
    final d = ClienteDriveAppDataMemoria();
    expect(await d.buscar('nutriapp.copia'), isNull);
    d.fallarSiguiente = true;
    expect(
      () => d.subir(nombre: 'nutriapp.copia', bytes: Uint8List.fromList([1])),
      throwsA(isA<ErrorDrive>()),
    );
    final a = await d.subir(
      nombre: 'nutriapp.copia',
      bytes: Uint8List.fromList([9, 9]),
    );
    expect(await d.descargar(a.id), [9, 9]);
  });
}

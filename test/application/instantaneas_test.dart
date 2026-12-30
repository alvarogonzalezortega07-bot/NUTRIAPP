// Instantáneas diarias: inmutables, verificadas con SHA-256, restaurables
// sin perder el estado actual y con retención 30 días + 12 meses.
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/copias/instantaneas.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';

class _AlmacenAdjuntosMemoria extends AlmacenDocumentosMemoria
    implements AlmacenAdjuntosCopia {
  final Map<String, Uint8List> adjuntos = {};

  @override
  Future<List<String>> nombresAdjuntosCopia() async =>
      adjuntos.keys.toList()..sort();

  @override
  Future<Uint8List?> leerAdjuntoCopia(String nombre) async => adjuntos[nombre];

  @override
  Future<void> guardarAdjuntoCopia(String nombre, Uint8List bytes) async =>
      adjuntos[nombre] = Uint8List.fromList(bytes);

  @override
  Future<void> borrarAdjuntoCopia(String nombre) async =>
      adjuntos.remove(nombre);

  @override
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
    Set<String> borrarDocumentos = const {},
    Set<String> borrarAdjuntos = const {},
  }) async {
    final siguientesDocs = Map<String, Map<String, Object?>>.from(
      this.documentos,
    );
    for (final n in borrarDocumentos) {
      siguientesDocs.remove(n);
    }
    for (final e in documentos.entries) {
      siguientesDocs[e.key] = Map<String, Object?>.from(e.value);
    }
    final siguientesAdjuntos = Map<String, Uint8List>.from(this.adjuntos);
    for (final n in borrarAdjuntos) {
      siguientesAdjuntos.remove(n);
    }
    for (final e in adjuntos.entries) {
      siguientesAdjuntos[e.key] = Uint8List.fromList(e.value);
    }
    this.documentos
      ..clear()
      ..addAll(siguientesDocs);
    this.adjuntos
      ..clear()
      ..addAll(siguientesAdjuntos);
  }
}

void main() {
  late AlmacenDocumentosMemoria datos;
  late AlmacenInstantaneasMemoria destino;
  late DateTime ahora;
  late ServicioInstantaneas s;

  setUp(() async {
    datos = AlmacenDocumentosMemoria();
    destino = AlmacenInstantaneasMemoria();
    ahora = DateTime(2026, 12, 2, 10);
    s = ServicioInstantaneas(
      datos: datos,
      destino: destino,
      reloj: () => ahora,
    );
    await datos.guardar('perfil', {'peso': 82.0, 'nombre': 'Prueba'});
    await datos.guardar('planes', {'kcal': 2500});
  });

  test(
    'crea una copia verificada con huella SHA-256 y todos los documentos',
    () async {
      final i = await s.crear();
      expect(i.verificada, isTrue);
      expect(i.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(i.documentos, ['perfil', 'planes']);
      expect(await s.verificar(i.id), isTrue);
      final e = await s.estado();
      expect(e.ok, isTrue);
      expect(e.ultimoIntento, ahora);
    },
  );

  test(
      'en otro isolate (como en la app) se obtiene la MISMA huella y la copia se verifica',
      () async {
    final enLinea = await s.crear();
    final aislado = ServicioInstantaneas(
      datos: datos,
      destino: AlmacenInstantaneasMemoria(),
      reloj: () => ahora,
      ejecutor: <R>(t) => Isolate.run(t),
    );
    final i = await aislado.crear();
    expect(i.verificada, isTrue);
    expect(i.sha256, enLinea.sha256);
    expect(await aislado.verificar(i.id), isTrue);
  });

  test(
    'editar los datos después NO altera una instantánea ya cerrada',
    () async {
      final i = await s.crear();
      await datos.guardar('perfil', {'peso': 70.0, 'nombre': 'Cambiado'});
      final c = await s.contenido(i.id);
      expect(c!['perfil'], {'nombre': 'Prueba', 'peso': 82.0});
      expect(await s.verificar(i.id), isTrue);
    },
  );

  test('una instantánea no se puede sobrescribir', () async {
    final i = await s.crear();
    expect(() => destino.crear(i.id, Uint8List(3)), throwsStateError);
  });

  test('detecta una copia dañada (huella distinta)', () async {
    final i = await s.crear();
    final b = destino.archivos[i.id]!;
    b[b.length ~/ 2] ^= 0xFF;
    expect(await s.verificar(i.id), isFalse);
    expect(await s.contenido(i.id), isNull);
  });

  test(
    'restauración real: recupera los datos y antes guarda el estado actual',
    () async {
      final i = await s.crear();
      // Se pierde un documento y se modifica otro.
      datos.documentos.remove('planes');
      await datos.guardar('perfil', {'peso': 1.0});
      ahora = ahora.add(const Duration(minutes: 5));
      final n = await s.restaurar(i.id);
      expect(n, 2);
      expect(datos.documentos['planes'], {'kcal': 2500});
      expect(datos.documentos['perfil'], {'nombre': 'Prueba', 'peso': 82.0});
      // El estado previo a restaurar quedó guardado en otra instantánea.
      final l = await s.lista();
      expect(l.length, 2);
      expect(l.first.motivo, 'antes_restaurar');
      expect((await s.contenido(l.first.id))!['perfil'], {'peso': 1.0});
    },
  );

  test(
    'instantánea conserva y restaura originales binarios junto con sus fichas',
    () async {
      final datosConAdjuntos = _AlmacenAdjuntosMemoria();
      await datosConAdjuntos.guardar('clinico', {
        'documentos': [
          {'id': 'doc-1'},
        ],
      });
      final original = Uint8List.fromList(
        List<int>.generate(4096, (i) => (i * 3) % 256),
      );
      await datosConAdjuntos.guardarAdjuntoCopia(
        'clinico_original_doc-1',
        original,
      );
      final destinoLocal = AlmacenInstantaneasMemoria();
      final servicio = ServicioInstantaneas(
        datos: datosConAdjuntos,
        destino: destinoLocal,
        reloj: () => ahora,
      );
      final i = await servicio.crear();
      expect(i.verificada, isTrue);
      expect(i.documentos, ['clinico']);
      await datosConAdjuntos.guardarAdjuntoCopia(
        'clinico_original_doc-1',
        Uint8List.fromList([1, 2, 3]),
      );
      await servicio.restaurar(i.id);
      expect(datosConAdjuntos.adjuntos['clinico_original_doc-1'], original);
      expect(await servicio.verificar(i.id), isTrue);
    },
  );
  test('copia diaria: una sola por día', () async {
    expect(await s.diariaSiToca(), isNotNull);
    ahora = ahora.add(const Duration(hours: 5));
    expect(await s.diariaSiToca(), isNull);
    ahora = ahora.add(const Duration(days: 1));
    expect(await s.diariaSiToca(), isNotNull);
    expect((await s.lista()).length, 2);
  });

  test('sin datos del usuario no se crean copias vacías', () async {
    final vacio = ServicioInstantaneas(
      datos: AlmacenDocumentosMemoria(),
      destino: AlmacenInstantaneasMemoria(),
    );
    expect(await vacio.diariaSiToca(), isNull);
  });

  test('retención: 30 días completos y una por mes durante 12 meses', () async {
    final inicio = DateTime(2025, 6, 1, 9);
    for (var d = 0; d < 550; d++) {
      ahora = inicio.add(Duration(days: d));
      await s.crear(motivo: 'diaria');
    }
    final l = await s.lista();
    final recientes =
        l.where((i) => ahora.difference(i.creada).inDays < 30).length;
    expect(recientes, 30);
    final antiguas =
        l.where((i) => ahora.difference(i.creada).inDays >= 30).toList();
    final meses = {
      for (final i in antiguas) '${i.creada.year}-${i.creada.month}',
    };
    expect(antiguas.length, meses.length, reason: 'una por mes');
    expect(antiguas.length, lessThanOrEqualTo(13));
    expect(
      destino.archivos.length,
      l.length,
      reason: 'los archivos retirados se borran',
    );
  });

  test('los documentos internos no entran en la copia', () async {
    final i = await s.crear();
    expect(i.documentos.contains('estado_instantaneas'), isFalse);
    expect(
      (await s.crear()).documentos.contains('estado_instantaneas'),
      isFalse,
    );
  });
}

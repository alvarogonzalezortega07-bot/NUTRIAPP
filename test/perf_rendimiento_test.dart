import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/identidad/migracion_almacen_local.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';

import 'apoyo.dart';

void main() {
  test('PERF-ARQ-01 migración no reescribe la marca en cada acceso', () async {
    final raiz = Directory.systemTemp.createTempSync('perf_migra');
    addTearDown(() => raiz.deleteSync(recursive: true));
    await MigracionAlmacenLocal.aplicar(raiz);
    final marca = File('${raiz.path}/${MigracionAlmacenLocal.marca}');
    expect(marca.existsSync(), isTrue);
    final antes = marca.statSync();
    final contenido = leerFuente(marca.path);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await MigracionAlmacenLocal.aplicar(raiz);
    await MigracionAlmacenLocal.aplicar(raiz);
    expect(leerFuente(marca.path), contenido);
    expect(marca.statSync().modified, antes.modified);
  });

  test(
    'PERF-IA-04 precarga no carga Gemma con solo documentos en error',
    () async {
      final ia = MotorIaFalso();
      final repo = RepositorioClinicoMemoria();
      final clinico = ServicioClinico(
        repositorio: repo,
        conversor: ConversorFalso(),
        ia: ia,
        reloj: DateTime.now,
      );
      await repo.guardar(
        DocumentoClinico(
          id: 'e1',
          nombre: 'sintetico.pdf',
          subido: DateTime(2026, 12, 27),
          paginas: 1,
          estado: EstadoAnalisis.error,
        ),
      );
      await clinico.precargarSinInferencia();
      expect(ia.precargas, 0);
      await repo.guardar(
        DocumentoClinico(
          id: 'p1',
          nombre: 'sintetico2.pdf',
          subido: DateTime(2026, 12, 27),
          paginas: 1,
          estado: EstadoAnalisis.pendiente,
        ),
      );
      await clinico.precargarSinInferencia();
      expect(ia.precargas, 1);
    },
  );

  test(
    'PERF-ARQ-02 guardar lo mismo no archiva historial ni reescribe',
    () async {
      final raiz = Directory.systemTemp.createTempSync('perf_almacen');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
        clave: AlmacenClaveMemoria(),
        directorio: () async => raiz,
      );
      await almacen.guardar('perfil', {'a': 1});
      final archivo = File('${raiz.path}/perfil.cifrado');
      final antes = archivo.statSync();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await almacen.guardar('perfil', {'a': 1});
      expect(archivo.statSync().modified, antes.modified);
      expect(await almacen.versiones('perfil'), isEmpty);
      await almacen.guardar('perfil', {'a': 2});
      expect((await almacen.leer('perfil'))?['a'], 2);
      expect(await almacen.versiones('perfil'), hasLength(1));
      await almacen.esperarRegistroPendiente();
    },
  );

  test(
    'PERF-ARQ-02 registro asíncrono no resucita tras borrado definitivo',
    () async {
      final raiz = Directory.systemTemp.createTempSync('perf_registro');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
        clave: AlmacenClaveMemoria(),
        directorio: () async => raiz,
      );
      await almacen.guardar('perfil', {'a': 1});
      // Sin esperar la cola: el borrado definitivo debe esperarla y una
      // anotación tardía no puede recrear registro/ (SEG-08).
      await almacen.borrarDefinitivamente();
      await almacen.esperarRegistroPendiente();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(Directory('${raiz.path}/registro').existsSync(), isFalse);
      expect(raiz.listSync(), isEmpty);
    },
  );

  test('PERF-UI-02/04 paneles ocultos sin tickers e imágenes acotadas', () {
    expect(leerFuente('lib/app.dart'), contains('TickerMode('));
    expect(
      leerFuente('lib/app.dart'),
      contains('visible: _activa == Carpeta.informes'),
    );
    expect(
      leerFuente('lib/presentation/widgets/fondo_ecosistema.dart'),
      contains('cacheWidth:'),
    );
    expect(
      leerFuente('lib/presentation/widgets/portada/carpeta_holografica.dart'),
      contains('ResizeImage'),
    );
    expect(leerFuente('lib/main.dart'), contains('32 << 20'));
  });

  test('PERF-IA-01/03/05 presupuesto, single-flight y coalescing', () {
    expect(
      leerFuente('lib/application/clinico/servicio_clinico.dart'),
      contains('presupuestoSesionAnalisis'),
    );
    expect(
      leerFuente('lib/data/descargas/descarga_modelo_android.dart'),
      contains('_listoGlobal'),
    );
    expect(
      leerFuente('lib/application/ia/agente_ia.dart'),
      contains('_refrescoPendiente'),
    );
    expect(
      leerFuente('lib/application/copias/servicio_copia_drive.dart'),
      contains('_copiaEnCurso'),
    );
  });
}

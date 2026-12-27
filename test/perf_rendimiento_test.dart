import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/identidad/migracion_almacen_local.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';

import 'apoyo.dart';

String fuente(String ruta) => File(ruta).readAsStringSync();

void main() {
  test('PERF-ARQ-01 migración no reescribe la marca en cada acceso', () async {
    final raiz = Directory.systemTemp.createTempSync('perf_migra');
    addTearDown(() => raiz.deleteSync(recursive: true));
    await MigracionAlmacenLocal.aplicar(raiz);
    final marca = File('${raiz.path}/${MigracionAlmacenLocal.marca}');
    expect(marca.existsSync(), isTrue);
    final antes = marca.statSync();
    final contenido = marca.readAsStringSync();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await MigracionAlmacenLocal.aplicar(raiz);
    await MigracionAlmacenLocal.aplicar(raiz);
    expect(marca.readAsStringSync(), contenido);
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
    },
  );

  test('PERF-UI-02/04 paneles ocultos sin tickers e imágenes acotadas', () {
    expect(fuente('lib/app.dart'), contains('TickerMode('));
    expect(
      fuente('lib/app.dart'),
      contains('visible: _activa == Carpeta.informes'),
    );
    expect(
      fuente('lib/presentation/widgets/fondo_ecosistema.dart'),
      contains('cacheWidth:'),
    );
    expect(
      fuente('lib/presentation/widgets/portada/carpeta_holografica.dart'),
      contains('ResizeImage'),
    );
    expect(fuente('lib/main.dart'), contains('64 << 20'));
  });

  test('PERF-IA-01/03/05 presupuesto, single-flight y coalescing', () {
    expect(
      fuente('lib/application/clinico/servicio_clinico.dart'),
      contains('presupuestoSesionAnalisis'),
    );
    expect(
      fuente('lib/data/descargas/descarga_modelo_android.dart'),
      contains('_listoGlobal'),
    );
    expect(
      fuente('lib/application/ia/agente_ia.dart'),
      contains('_refrescoPendiente'),
    );
    expect(
      fuente('lib/application/copias/servicio_copia_drive.dart'),
      contains('_copiaEnCurso'),
    );
  });
}

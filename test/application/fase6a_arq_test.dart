/// Guardas de regresión Fase 6 bloque A (aplicación/datos):
/// ARQ-20/25/28/31/33.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/cache_futuro.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/salud/servicio_salud.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/dieta/repositorio_planes_cifrado.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/dieta/plan.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

import '../apoyo.dart';

PlanMensual _plan(int mes, int version) => PlanMensual(
      anio: 2026,
      mes: mes,
      version: version,
      creado: DateTime(2026, mes, 1),
      kcalObjetivo: 2000,
      pctProteina: 30,
      pctGrasa: 30,
      pctCarbohidratos: 40,
      comidas: const [],
      avisos: const [],
      fuenteDatos: 'prueba',
      modo: 'autonomo',
    );

void main() {
  test('ARQ-33 CacheFuturo no cachea el fallo', () async {
    final cache = CacheFuturo<int>();
    var intentos = 0;
    Future<int> cargar() async {
      intentos++;
      if (intentos == 1) throw StateError('fallo transitorio');
      return 42;
    }

    await expectLater(cache.obtener('k', cargar), throwsStateError);
    // Segundo intento: vuelve a cargar en vez de repetir el fallo.
    expect(await cache.obtener('k', cargar), 42);
    expect(intentos, 2);
    // Éxito sí se cachea; otra clave recarga.
    expect(await cache.obtener('k', cargar), 42);
    expect(intentos, 2);
    expect(await cache.obtener('otra', cargar), 42);
    expect(intentos, 3);
  });

  group('ARQ-28 índice de planes', () {
    late Directory dir;
    late AlmacenCifrado almacen;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('nutriapp_fase6a');
      almacen = AlmacenCifrado(
        clave: AlmacenClaveMemoria(),
        directorio: () async => dir,
      );
    });
    tearDown(() async {
      // PERF-ARQ-02: el registro asíncrono debe terminar antes de borrar.
      await almacen.esperarRegistroPendiente();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('guardar crea documento por plan e índice ligero', () async {
      final repo = RepositorioPlanesCifrado(almacen);
      await repo.guardar(_plan(10, 1));
      await repo.guardar(_plan(11, 1));
      await repo.guardar(_plan(11, 2));
      final indice = await repo.indice();
      expect(
          indice.map((r) => r.id), ['2026_10_v1', '2026_11_v1', '2026_11_v2']);
      final ultimo = await repo.ultimoDelMes(2026, 11);
      expect(ultimo!.version, 2);
      expect((await repo.listar()).length, 3);
      await expectLater(repo.guardar(_plan(11, 2)), throwsStateError);
      // El documento `planes` ya no contiene los planes enteros.
      final crudo = await almacen.leer('planes');
      expect(crudo!.containsKey('planes'), isFalse);
      expect(crudo['esquema'], 2);
    });

    test('migración del monolítico v1 conserva los planes', () async {
      await almacen.guardar('planes', {
        'planes': [_plan(9, 1).aJson(), _plan(11, 3).aJson()],
      });
      final repo = RepositorioPlanesCifrado(almacen);
      expect((await repo.ultimoDelMes(2026, 11))!.version, 3);
      expect((await repo.listar()).length, 2);
      final crudo = await almacen.leer('planes');
      expect(crudo!.containsKey('indice'), isTrue);
    });
  });

  test('ARQ-25 marca invalidada si cambia la cantidad al regenerar', () async {
    final perfiles = RepositorioPerfilMemoria();
    await perfiles.guardar(
      const PerfilNutricional(edad: 40, sexo: null, alturaCm: 180, pesoKg: 80),
    );
    final planes = RepositorioPlanesMemoria();
    PlanMensual conPollo(double gramos, int version) => PlanMensual(
          anio: 2026,
          mes: 11,
          version: version,
          creado: DateTime(2026, 11, 1),
          kcalObjetivo: 2000,
          pctProteina: 30,
          pctGrasa: 30,
          pctCarbohidratos: 40,
          comidas: [
            ComidaPlan(
              tipo: TipoComida.almuerzo,
              kcalObjetivo: 700,
              alternativas: [
                Alternativa(raciones: [
                  Racion(
                    alimentoId: 'pollo_pechuga',
                    nombre: 'Pollo',
                    gramos: gramos,
                    nutrientes: Nutrientes.cero,
                  ),
                ]),
              ],
            ),
          ],
          avisos: const [],
          fuenteDatos: 'prueba',
          modo: 'autonomo',
        );
    await planes.guardar(conPollo(150, 1));
    final dietas = servicioDietasPrueba(perfiles, planes);
    final compra = ServicioCompra(
      dietas: dietas,
      marcas: RepositorioMarcasCompraMemoria(),
    );
    final fecha = DateTime(2026, 11, 26);
    var lista = await compra.lista(fecha, 'S1');
    await compra.marcar(lista!, 'pollo_pechuga', true);
    lista = await compra.lista(fecha, 'S1');
    expect(lista!.adquiridos, contains('pollo_pechuga'));
    // Regenerar con otra cantidad: la marca ya no vale.
    await planes.guardar(conPollo(400, 2));
    lista = await compra.lista(fecha, 'S1');
    expect(lista!.adquiridos, isNot(contains('pollo_pechuga')));
  });

  group('ARQ-31 evolución y Health Connect', () {
    test('ids únicos aunque coincida el instante; reversión completa',
        () async {
      final perfiles = RepositorioPerfilMemoria();
      await perfiles.guardar(const PerfilNutricional(pesoKg: 80));
      final servicio = ServicioEvolucion(
        mediciones: RepositorioMedicionesMemoria(),
        perfiles: perfiles,
      );
      final fecha = DateTime(2026, 11, 26, 8);
      await servicio.anadir(Medicion(fecha: fecha, pesoKg: 80));
      await servicio.anadir(Medicion(fecha: fecha, pesoKg: 79));
      var lista = await servicio.listar();
      expect(lista.length, 2);
      expect(lista.map((m) => m.id).toSet().length, 2);
      // Borrar la última (79) devuelve el perfil a 80.
      final ultima = lista.firstWhere((m) => m.pesoKg == 79);
      await servicio.borrar(ultima.id);
      expect((await perfiles.cargar())!.pesoKg, 80);
      // Borrar la única restante deja el peso en null, no el borrado.
      lista = await servicio.listar();
      await servicio.borrar(lista.single.id);
      expect((await perfiles.cargar())!.pesoKg, isNull);
    });

    test('grasa solo de la misma pesada, sin reutilizar lecturas', () {
      final t = DateTime(2026, 11, 26, 8);
      final mediciones = ServicioSalud.agrupar([
        LecturaSalud(tipo: 'peso', fecha: t, valor: 80, origen: 'bascula'),
        LecturaSalud(
          tipo: 'peso',
          fecha: t.add(const Duration(minutes: 5)),
          valor: 79.8,
          origen: 'bascula',
        ),
        // Grasa a 1 min de la primera pesada y a 4 de la segunda.
        LecturaSalud(
          tipo: 'grasa',
          fecha: t.add(const Duration(minutes: 1)),
          valor: 20,
          origen: 'bascula',
        ),
        // Grasa de otra app: no se mezcla.
        LecturaSalud(
          tipo: 'grasa',
          fecha: t.add(const Duration(minutes: 5)),
          valor: 30,
          origen: 'otra',
        ),
      ]);
      expect(mediciones[0].grasaPct, 20);
      expect(mediciones[1].grasaPct, isNull);
      // Instante exacto, sin truncar al minuto local.
      expect(mediciones[1].fecha, t.add(const Duration(minutes: 5)));
    });
  });

  test('ARQ-20 excluir documento lo saca de inacabados y evaluación', () async {
    final clinico = clinicoPrueba();
    await clinico.repositorio.guardar(
      DocumentoClinico(
        id: 'roto',
        nombre: 'Roto.pdf',
        subido: DateTime(2026, 11, 20),
        paginas: 3,
        estado: EstadoAnalisis.error,
      ),
    );
    expect((await clinico.documentosInacabados()).length, 1);
    await clinico.excluirDocumento('roto');
    expect(await clinico.documentosInacabados(), isEmpty);
    final docs = await clinico.documentos();
    expect(docs.single.excluidoPorUsuario, isTrue);
    // Reincluir lo devuelve a pendientes.
    await clinico.excluirDocumento('roto', excluir: false);
    expect((await clinico.documentosInacabados()).length, 1);
  });
}

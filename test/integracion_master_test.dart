// Guardas de la integración IA2 + PERF2 + interfaz limpia
// (cachorro/iteracion-master): combinaciones que ninguna rama
// probaba sola y que el merge tuvo que conservar a la vez.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/copias/instantaneas.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/salud/servicio_salud.dart';
import 'package:nutriapp/data/cifrado/almacen_cifrado.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/evolucion/repositorio_mediciones_cifrado.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

import 'apoyo.dart';

class _FuenteSaludGrabadora implements FuenteSalud {
  _FuenteSaludGrabadora(this.lecturas);

  final List<LecturaSalud> lecturas;
  final List<DateTime> inicios = [];

  @override
  Future<EstadoSalud> estado() async => EstadoSalud.sinPlataforma;

  @override
  Future<List<String>> pedirPermisos() async => const [];

  @override
  Future<List<LecturaSalud>> leer(DateTime desde) async {
    inicios.add(desde);
    return lecturas;
  }

  @override
  Future<void> instalar() async {}

  @override
  Future<void> abrirAjustes() async {}
}

void main() {
  group('integración PERF2-02 + RA-51 instantáneas', () {
    test('crear y restaurar concurrentes se serializan sin deadlock', () async {
      final datos = AlmacenDocumentosMemoria();
      final destino = AlmacenInstantaneasMemoria();
      final ahora = DateTime(2026, 12, 29, 10);
      final s = ServicioInstantaneas(
        datos: datos,
        destino: destino,
        reloj: () => ahora,
      );
      await datos.guardar('perfil', {'peso': 80.0});
      final inicial = await s.crear();
      await datos.guardar('perfil', {'peso': 81.0});

      // La creación manual y la restauración a la vez: una sola fila,
      // ids únicos en el índice y el estado final es el restaurado.
      final resultados = await Future.wait<Object>([
        s.crear(motivo: 'manual'),
        s.restaurar(inicial.id),
      ]);
      expect(resultados.first, isA<Instantanea>());
      final ids = [for (final i in await s.lista()) i.id];
      expect(ids.toSet().length, ids.length, reason: 'ids duplicados: $ids');
      expect((await datos.leer('perfil'))?['peso'], 80.0);
    });
  });

  group('integración PERF2-05 + RA-39 perfil clínico', () {
    test('caché por identidad de documentos, invalidada al cambiar el sexo',
        () async {
      final repo = RepositorioClinicoMemoria();
      await repo.guardar(
        DocumentoClinico(
          id: 'doc1',
          nombre: 'analitica.pdf',
          subido: DateTime(2026, 12, 1),
          paginas: 1,
          estado: EstadoAnalisis.analizado,
          hallazgos: const [
            Hallazgo(
              tipo: TipoHallazgo.resultado,
              texto: 'HDL',
              pagina: 1,
              analito: 'hdl',
              valor: 45,
              unidad: 'mg/dl',
            ),
          ],
        ),
      );
      Sexo? sexo = Sexo.hombre;
      final s = ServicioClinico(
        repositorio: repo,
        conversor: ConversorFalso(),
        ia: MotorIaFalso(),
        selector: SelectorFalso(),
        reloj: noviembre2026,
        sexo: () async => sexo,
      );
      final p1 = await s.perfil();
      final p2 = await s.perfil();
      expect(identical(p1, p2), isTrue, reason: 'PERF2-05: caché válida');
      expect(
        p1.resultados.single.nivel,
        Nivel.normal,
        reason: 'HDL 45 en hombre supera el umbral 40',
      );

      sexo = Sexo.mujer;
      final p3 = await s.perfil();
      expect(identical(p1, p3), isFalse, reason: 'RA-39: el sexo invalida');
      expect(
        p3.resultados.single.nivel,
        Nivel.atencion,
        reason: 'HDL 45 en mujer no supera el umbral 50',
      );
      await s.dispose();
    });
  });

  group('integración PERF2-11 + RA-49 salud', () {
    test('incremental tras la primera, sin futuras ni pisar la manual',
        () async {
      final ahora = DateTime(2026, 12, 29, 12);
      final instanteManual = DateTime(2026, 12, 29, 11);
      LecturaSalud peso(DateTime f, double v) => LecturaSalud(
            tipo: 'peso',
            fecha: f,
            valor: v,
            origen: 'bascula',
          );
      final fuente = _FuenteSaludGrabadora([
        peso(instanteManual, 99), // mismo instante que la manual: no entra
        peso(DateTime(2026, 12, 29, 11, 30), 80.5),
        peso(DateTime(2026, 12, 31, 12), 79), // futura: no entra
      ]);
      final mediciones = RepositorioMedicionesMemoria();
      await mediciones.guardarTodas([
        Medicion(fecha: instanteManual, pesoKg: 80, origen: 'manual'),
      ]);
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final salud = ServicioSalud(
        fuente: fuente,
        evolucion: ServicioEvolucion(
          mediciones: mediciones,
          perfiles: perfiles,
        ),
        perfiles: perfiles,
        reloj: () => ahora,
      );
      final r1 = await salud.importar();
      expect(r1.nuevas, 1);
      expect(
        fuente.inicios.single,
        ahora.subtract(const Duration(days: ServicioSalud.diasIniciales)),
      );
      final r2 = await salud.importar();
      expect(r2.nuevas, 0);
      // PERF2-11: la segunda lectura ya es incremental (ayer), no un año.
      expect(
        fuente.inicios.last,
        ahora.subtract(const Duration(days: 1)),
      );
      final guardadas = await mediciones.listar();
      expect(guardadas.map((m) => m.pesoKg), containsAll([80.0, 80.5]));
      expect(guardadas.map((m) => m.pesoKg), isNot(contains(99.0)));
    });
  });

  group('integración PERF2-05 + RA-29 mediciones', () {
    test('la cuarentena sobrevive a guardados con la caché vigente', () async {
      final dir = Directory.systemTemp.createTempSync('nutriapp_integra');
      addTearDown(() => dir.deleteSync(recursive: true));
      final almacen = AlmacenCifrado(
        clave: AlmacenClaveMemoria(),
        directorio: () async => dir,
      );
      final valida = Medicion(fecha: DateTime(2026, 12, 1), pesoKg: 80);
      await almacen.guardar('evolucion', {
        'mediciones': [
          valida.aJson(),
          {'esquema': 99, 'futuro': true},
        ],
      });
      final repo = RepositorioMedicionesCifrado(almacen);
      expect((await repo.listar()).single.pesoKg, 80);

      final nueva = Medicion(fecha: DateTime(2026, 12, 2), pesoKg: 79.5);
      await repo.guardarTodas([valida, nueva]);
      var crudo = await almacen.leer('evolucion');
      var lista = crudo!['mediciones']! as List;
      expect(lista.length, 3, reason: 'válidas + cuarentena conservada');
      expect(
        lista.where((e) => e is Map && e['esquema'] == 99),
        hasLength(1),
      );
      // Segundo guardado seguido (caché ya actualizada): tampoco se pierde.
      await repo.guardarTodas([nueva]);
      crudo = await almacen.leer('evolucion');
      lista = crudo!['mediciones']! as List;
      expect(lista.length, 2);
      expect(
        lista.where((e) => e is Map && e['esquema'] == 99),
        hasLength(1),
      );
      expect((await repo.listar()).single.pesoKg, 79.5);
    });
  });

  group('integración PERF2-04 + RA-32 cifrador de copias', () {
    test('longitudes de sal/nonce/mac validadas como CopiaNoValida', () async {
      const cifrador = CifradorCopiasArgon2(
        memoriaKiB: 1024,
        pasadas: 1,
        enAislado: false,
      );
      final archivo = await cifrador.cifrar(
        utf8.encode('{"documentos":{}}'),
        'contrasena-de-prueba',
      );
      final j = jsonDecode(utf8.decode(archivo)) as Map<String, Object?>;
      for (final campo in ['sal', 'nonce', 'mac']) {
        final roto = Map<String, Object?>.of(j)
          ..[campo] = base64Encode([1, 2, 3]);
        await expectLater(
          cifrador.descifrar(
            Uint8List.fromList(utf8.encode(jsonEncode(roto))),
            'contrasena-de-prueba',
          ),
          throwsA(isA<CopiaNoValida>()),
          reason: '$campo con longitud inválida',
        );
      }
      // Y la copia íntegra sigue abriendo (compatibilidad).
      final claro = await cifrador.descifrar(archivo, 'contrasena-de-prueba');
      expect(utf8.decode(claro), '{"documentos":{}}');
    });
  });
}

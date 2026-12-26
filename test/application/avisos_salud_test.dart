// Notificaciones reales (cálculo y programación) y Health Connect
// (agrupación, importación sin duplicados, altura sin sobrescribir).
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';
import 'package:nutriapp/application/avisos/servicio_avisos.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/application/salud/servicio_salud.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';

import '../apoyo.dart';

class _FuenteFalsa implements FuenteSalud {
  _FuenteFalsa(this.lecturas);
  final List<LecturaSalud> lecturas;
  @override
  Future<EstadoSalud> estado() async => const EstadoSalud(
        disponibilidad: 'disponible',
        concedidos: ['peso', 'grasa', 'altura'],
        total: 3,
      );
  @override
  Future<List<String>> pedirPermisos() async => const ['peso'];
  @override
  Future<List<LecturaSalud>> leer(DateTime desde) async =>
      lecturas.where((l) => !l.fecha.isBefore(desde)).toList();
  @override
  Future<void> instalar() async {}
  @override
  Future<void> abrirAjustes() async {}
}

void main() {
  group('Notificaciones', () {
    test('desactivadas por defecto: no se programa nada', () {
      expect(calcularAvisos(const PreferenciasGenerales(), null), isEmpty);
    });

    test(
        'comidas, seguimiento semanal y nuevo plan mensual con las horas elegidas',
        () {
      final p = const PreferenciasGenerales(
        avisoComidas: true,
        avisoProgreso: true,
        avisoDietas: true,
      ).copiar(
        horasComidas: {'desayuno': '06:15'},
        horaProgreso: '20:30',
        diaProgreso: 7,
      );
      final l = calcularAvisos(p, null);
      expect(l.length, 5 + 1 + 1);
      final desayuno = l.firstWhere((a) => a.id == 100);
      expect((desayuno.hora, desayuno.minuto), (6, 15));
      final cena = l.firstWhere((a) => a.id == 104);
      expect((cena.hora, cena.minuto), (21, 0));
      final seg = l.firstWhere((a) => a.id == 200);
      expect(
        (seg.repeticion, seg.dia, seg.hora, seg.minuto),
        ('semanal', 7, 20, 30),
      );
      final mes = l.firstWhere((a) => a.id == 300);
      expect((mes.repeticion, mes.dia), ('mensual', 1));
    });

    test('solo las comidas del plan vigente', () async {
      final perfiles = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      final dietas = servicioDietasPrueba(perfiles, planes);
      final plan = (await dietas.generar(noviembre2026())).valor!;
      final l = calcularAvisos(
        const PreferenciasGenerales(avisoComidas: true),
        plan,
      );
      expect(l.length, plan.comidas.length);
      // SEG-13: sin kcal en la notificación (pantalla bloqueada).
      expect(l.first.texto, isNot(contains('kcal')));
    });

    test(
      'el servicio programa en la plataforma y cancela al desactivar',
      () async {
        final aj = ServicioAjustes(RepositorioAjustesMemoria());
        final pl = PlanificadorAvisosMemoria();
        final s = ServicioAvisos(
          planificador: pl,
          ajustes: aj,
          planVigente: () async => null,
        );
        await aj.cambiarGeneral(const PreferenciasGenerales(avisoDietas: true));
        expect(await s.sincronizar(), 1);
        await aj.cambiarGeneral(const PreferenciasGenerales());
        expect(await s.sincronizar(), 0);
        expect(pl.programados, isEmpty);
      },
    );

    test('persisten tras cerrar y volver a abrir (ajustes cifrados)', () async {
      final repo = RepositorioAjustesMemoria();
      final a = ServicioAjustes(repo);
      await a.cambiarGeneral(
        const PreferenciasGenerales(avisoComidas: true)
            .copiar(horasComidas: {'cena': '22:10'}),
      );
      final b = ServicioAjustes(repo);
      await b.cargar();
      expect(b.general.value.avisoComidas, isTrue);
      expect(b.general.value.horaComida('cena'), '22:10');
    });

    test(
      'copia automática diaria: activada por defecto, se guarda y persiste',
      () async {
        expect(
          PreferenciasGenerales.deJson({'nombre': 'A'}).copiaDiaria,
          isTrue,
        );
        final repo = RepositorioAjustesMemoria();
        final a = ServicioAjustes(repo);
        await a.cambiarGeneral(const PreferenciasGenerales(copiaDiaria: false));
        final b = ServicioAjustes(repo);
        await b.cargar();
        expect(b.general.value.copiaDiaria, isFalse);
      },
    );

    test(
        'ajustes de versiones anteriores: avisos desactivados (nunca autorizados)',
        () {
      final g = PreferenciasGenerales.deJson({
        'nombre': 'A',
        'aviso_comidas': true,
        'aviso_dietas': true,
      });
      expect(g.avisoComidas, isFalse);
      expect(g.avisoDietas, isFalse);
      expect(g.nombre, 'A');
    });
  });

  group('Health Connect', () {
    final base = DateTime(2026, 11, 20, 7, 30);
    LecturaSalud l(String t, Duration d, double v) => LecturaSalud(
          tipo: t,
          fecha: base.add(d),
          valor: v,
          origen: 'com.fitdays.fitdays',
        );

    test(
      'agrupa peso y grasa de la misma pesada; descarta valores imposibles',
      () {
        final m = ServicioSalud.agrupar([
          l('peso', Duration.zero, 82.37),
          l('grasa', const Duration(minutes: 2), 14.84),
          l('peso', const Duration(days: 1), 81.9),
          l('peso', const Duration(days: 2), 900),
        ]);
        expect(m.length, 2);
        expect(m.first.pesoKg, 82.37);
        expect(m.first.grasaPct, 14.8);
        expect(m.first.origen, contains('Health Connect'));
        expect(m[1].grasaPct, isNull);
      },
    );

    test(
        'importa sin duplicar ni sobrescribir mediciones manuales; altura solo si falta',
        () async {
      final perfiles = RepositorioPerfilMemoria(
        perfilCompletoPrueba.copiar(alturaCm: () => null),
      );
      final evo = ServicioEvolucion(
        mediciones: RepositorioMedicionesMemoria(),
        perfiles: perfiles,
      );
      await evo.anadir(Medicion(fecha: base, pesoKg: 83, origen: 'manual'));
      final s = ServicioSalud(
        fuente: _FuenteFalsa([
          l('peso', Duration.zero, 82.4),
          l('peso', const Duration(days: 1), 81.9),
          l('altura', Duration.zero, 1.78),
        ]),
        evolucion: evo,
        perfiles: perfiles,
        reloj: () => DateTime(2026, 12, 2),
      );
      final r = await s.importar();
      expect(r.nuevas, 1);
      expect(r.alturaActualizada, isTrue);
      final lista = await evo.listar();
      expect(lista.length, 2);
      expect(
        lista.firstWhere((m) => m.fecha == base).pesoKg,
        83,
        reason: 'la manual se conserva',
      );
      expect((await perfiles.cargar())!.alturaCm, 178.0);
      // Segunda importación: nada nuevo.
      expect((await s.importar()).nuevas, 0);
      // Con altura ya en el perfil, no se sobrescribe.
      await perfiles.guardar(
        (await perfiles.cargar())!.copiar(alturaCm: () => 180),
      );
      expect((await s.importar()).alturaActualizada, isFalse);
      expect((await perfiles.cargar())!.alturaCm, 180);
    });
  });
}

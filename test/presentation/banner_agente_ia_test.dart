import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';
import 'package:nutriapp/application/sistema/estado_red.dart';
import 'package:nutriapp/presentation/widgets/banner_agente_ia.dart';

import '../apoyo.dart';

class _IaDescarga implements MotorAnalisis {
  @override
  Future<InfoIa> info() async => const InfoIa(
        EstadoIa.descargando,
        modelo: 'Gemma 4 E4B',
        progreso: 25,
        tamanoGb: 3.66,
        datosMoviles: true,
        restante: Duration(minutes: 4),
      );

  @override
  Stream<int> instalar() async* {
    yield 25;
    await Completer<void>().future;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      '';
  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async =>
      '';
  @override
  Future<void> precalentar() async {}
  @override
  Future<void> precargar() async {}
  @override
  Future<void> pausarDescarga() async {}
  @override
  Future<void> reanudarDescarga() async {}
  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}

void main() {
  testWidgets('el banner muestra progreso, pausa y aviso de datos móviles', (
    tester,
  ) async {
    final ia = _IaDescarga();
    final red = ValueNotifier(EstadoRed.conectadaMovil);
    final agente = AgenteIa(
      ia: ia,
      clinico: clinicoPrueba(ia: ia),
      red: red,
    );
    await agente.refrescar();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BannerAgenteIa(agente: agente)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('banner_agente_ia')), findsOneWidget);
    expect(find.textContaining('Descargando'), findsWidgets);
    expect(find.byKey(const Key('pausar_descarga_ia')), findsOneWidget);
    expect(find.byKey(const Key('aviso_datos_moviles_ia')), findsOneWidget);
  });

  testWidgets('interfaz limpia: sin banner cuando el agente ya está listo', (
    tester,
  ) async {
    final ia = MotorIaFalso();
    final agente = AgenteIa(
      ia: ia,
      clinico: clinicoPrueba(ia: ia),
    );
    await agente.refrescar();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BannerAgenteIa(agente: agente)),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('banner_agente_ia')), findsNothing);
    expect(find.textContaining('Lista'), findsNothing);
    expect(find.textContaining('en cola'), findsNothing);
  });

  testWidgets('recorrer pestañas no dispara inferencias', (tester) async {
    await tamanoPrueba(tester, const Size(390, 1600));
    final ia = MotorIaFalso();
    await tester.pumpWidget(appPrueba(clinico: clinicoPrueba(ia: ia)));
    await tester.pumpAndSettle();
    for (final clave in [
      'portada_perfil',
      'portada_informes',
      'portada_dietaActual',
      'portada_misDietas',
      'portada_suplementacion',
      'portada_evolucion',
      'portada_compra',
    ]) {
      final f = find.byKey(Key(clave));
      if (f.evaluate().isEmpty) continue;
      await tester.tap(f);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('boton_inicio')));
      await tester.pumpAndSettle();
    }
    expect(ia.lecturas, 0);
    expect(ia.precalentamientos, 0);
  });
}

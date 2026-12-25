import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';

import 'apoyo.dart';

void main() {
  test('el asistente redacta una vez y reutiliza lo guardado', () async {
    final ia = MotorIaFalso(narrativa: 'n/a');
    final cache = CacheAsistenteMemoria();
    final s = ServicioAsistente(ia: _Redactor(ia), cache: cache);
    expect(await s.comentar('dieta_1', 'Explica…'), 'Comentario 1');
    expect(await s.comentar('dieta_1', 'Explica…'), 'Comentario 1');
    expect((s.ia as _Redactor).llamadas, 1);
  });

  test('sin IA lista no muestra nada (ni errores)', () async {
    final s = ServicioAsistente(
      ia: const MotorAnalisisNoDisponible(),
      cache: CacheAsistenteMemoria(),
    );
    expect(await s.comentar('x', 'y'), isNull);
  });

  test('las claves de caché son estables', () {
    expect(huella('abc'), huella('abc'));
    expect(huella('abc'), isNot(huella('abd')));
  });
}

class _Redactor implements MotorAnalisis {
  _Redactor(this.base);
  final MotorIaFalso base;
  int llamadas = 0;
  @override
  Future<InfoIa> info() => base.info();
  @override
  Stream<int> instalar() => base.instalar();
  @override
  Future<String> leerImagen(imagen, instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) =>
      base.leerImagen(imagen, instruccion);
  @override
  Future<String> redactar(String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async =>
      'Comentario ${++llamadas}';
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

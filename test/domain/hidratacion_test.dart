import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/hidratacion/servicio_hidratacion.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/hidratacion/hidratacion.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

import '../apoyo.dart';

void main() {
  test('objetivo de bebida (EFSA × 80 %, comprobado a mano)', () {
    expect(objetivoBebidaMl(sexo: Sexo.hombre), 2000); // 2,5 L × 0,8
    expect(objetivoBebidaMl(sexo: Sexo.mujer), 1600); // 2,0 L × 0,8
    expect(objetivoBebidaMl(), 1800);
    // 45 min × 500 ml/h = 375 ml → múltiplo de 50 → 400 ml.
    expect(objetivoBebidaMl(sexo: Sexo.mujer, minutosEjercicio: 45), 2000);
    expect(
      objetivoBebidaMl(sexo: Sexo.hombre, minutosEjercicio: 60, calor: true),
      3000,
    );
    // Nunca más de 4.000 ml.
    expect(
      objetivoBebidaMl(sexo: Sexo.hombre, minutosEjercicio: 600, calor: true),
      4000,
    );
  });

  test('registro del día: sumar, no bajar de 0 y ajustar objetivo', () async {
    final s = ServicioHidratacion(
      repositorio: RepositorioHidratacionMemoria(),
      perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
      reloj: noviembre2026,
    );
    expect((await s.hoy()).objetivoMl, 2000);
    await s.sumar(250);
    final e = await s.sumar(500);
    expect(e.dia.ml, 750);
    expect(e.progreso, closeTo(0.375, 1e-9));
    expect((await s.sumar(-5000)).dia.ml, 0);
    expect((await s.ajustar(minutosEjercicio: 60)).objetivoMl, 2500);
  });

  test(
    'clave del día',
    () => expect(claveDia(DateTime(2026, 3, 7)), '2026-03-07'),
  );
}

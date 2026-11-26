import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/escaner/servicio_escaner.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/alimentos/valoracion.dart';
import 'package:nutriapp/domain/escaner/producto.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

import '../apoyo.dart';

void main() {
  test('dígito de control GS1 (comprobado a mano)', () {
    // 4006381333931: 4·1+0·3+0·1+6·3+3·1+8·3+1·1+3·3+3·1+3·3+9·1+3·3 = 89
    // → (10 − 89 mod 10) mod 10 = 1 ✓.
    expect(codigoBarrasValido('4006381333931'), isTrue);
    expect(codigoBarrasValido('4006381333932'), isFalse);
    expect(codigoBarrasValido('96385074'), isTrue); // EAN-8
    expect(codigoBarrasValido('036000291452'), isTrue); // UPC-A
    expect(codigoBarrasValido('8410000810004'), isTrue);
    expect(codigoBarrasValido('84100008100'), isFalse); // longitud
    expect(codigoBarrasValido('84100A0810004'), isFalse);
  });

  test('ficha de Open Food Facts: nutrientes, aditivos, NOVA y alérgenos', () {
    final p = productoDeOpenFoodFacts('8410000810004', fichaGalletas)!;
    expect(p.nombre, 'Galletas con chocolate');
    expect(p.marca, 'Marca Ejemplo');
    expect(p.datos.kcal, 480);
    // Sal 0,6 g → sodio 0,24 g = 240 mg.
    expect(p.datos.sodioMg, closeTo(240, 1e-9));
    expect(p.datos.salG, closeTo(0.6, 1e-9));
    expect(p.datos.aditivos, ['E322', 'E500II']);
    expect(p.datos.grupoNova, 4);
    expect(p.alergenos, {Alergeno.gluten, Alergeno.leche});
    expect(p.trazas, {Alergeno.frutosDeCascara});
    // Grasa 22 > 17,5; saturada 11 > 5; azúcares 32 > 22,5 → ocasional.
    expect(valorar(p.datos).veredicto, Veredicto.ocasional);
  });

  test('producto inexistente o sin aditivos conocidos', () {
    expect(productoDeOpenFoodFacts('1', const {'status': 0}), isNull);
    final p = productoDeOpenFoodFacts('96385074', const {
      'status': 1,
      'product': {'nutriments': {'energy_100g': 418.4}},
    })!;
    expect(p.nombre, 'Producto 96385074');
    expect(p.datos.kcal, closeTo(100, 1e-9)); // 418,4 kJ / 4,184
    expect(p.datos.aditivos, isNull);
  });

  test('servicio: cruza el producto con las alergias del perfil', () async {
    final s = ServicioEscaner(
      fuente: FuenteProductosFalsa(),
      perfiles: RepositorioPerfilMemoria(const PerfilNutricional(
          alergias: {Alergeno.leche}, intolerancias: {Alergeno.frutosDeCascara})),
    );
    final r = await s.consultar('8410000810004');
    expect(r.error, isNull);
    expect(r.alergias, {Alergeno.leche});
    expect(r.trazas, {Alergeno.frutosDeCascara});
    expect(s.historial.single.codigo, '8410000810004');
  });

  test('servicio: código inválido, no encontrado y sin conexión', () async {
    final s = ServicioEscaner(
        fuente: FuenteProductosFalsa(), perfiles: RepositorioPerfilMemoria());
    expect((await s.consultar('123')).error, contains('no válido'));
    expect((await s.consultar('4006381333931')).error, contains('no encontrado'));
    final sinRed = ServicioEscaner(
        fuente: _SinRed(), perfiles: RepositorioPerfilMemoria());
    expect((await sinRed.consultar('4006381333931')).error,
        contains('Comprueba la conexión'));
  });
}

class _SinRed implements FuenteProductos {
  @override
  Future<ProductoEscaneado?> buscar(String codigo) =>
      Future.error(const FuenteNoDisponible('sin conexión'));
}

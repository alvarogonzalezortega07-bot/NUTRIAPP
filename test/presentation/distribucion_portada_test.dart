// Distribución adaptable de la portada: sin solapes, sin carpetas cortadas
// ni deformadas, DIETA ACTUAL la mayor y composición centrada en todas las
// relaciones de aspecto habituales (vertical y horizontal).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/portada/distribucion_portada.dart';

const formatos = <String, Size>{
  '16:9': Size(360, 640),
  '18:9': Size(360, 720),
  '19.5:9': Size(390, 844),
  '20:9 (Xiaomi 14)': Size(393, 873),
  '4:3': Size(768, 1024),
  '3:2': Size(800, 1200),
  '16:10': Size(800, 1280),
  '16:9 horizontal': Size(640, 360),
  '18:9 horizontal': Size(720, 360),
  '20:9 horizontal': Size(873, 393),
  '4:3 horizontal': Size(1024, 768),
  '3:2 horizontal (Pad 6S Pro)': Size(1200, 800),
  '16:10 horizontal': Size(1280, 800),
};

/// Alto de la barra inferior (igual que BarraInferior.altoPara) más el
/// relleno y la zona de gestos del sistema.
double abajoPara(Size s) {
  final barra = s.height < 520 ? 56.0 : (s.shortestSide * 0.17).clamp(66.0, 92.0);
  return barra * 1.10 + 6 + (s.height > s.width ? 16 : 0);
}

void main() {
  for (final e in formatos.entries) {
    test('distribución ${e.key}', () {
      final s = e.value;
      final abajo = abajoPara(s);
      final d = DistribucionPortada.calcular(s, arriba: 24, abajo: abajo);
      final util = s.height - 24 - abajo;
      expect(d.modo, s.height > s.width || util >= 480 ? isNot(ModoPortada.horizontal) : ModoPortada.horizontal);
      // Sin desplazamiento: todo cabe en la pantalla.
      expect(d.alto, s.height, reason: 'no debe hacer falta desplazar');
      final cajas = d.carpetas.values.toList();
      expect(d.carpetas.length, 7);
      for (final c in d.carpetas.entries) {
        final r = c.value;
        expect(r.left, greaterThanOrEqualTo(0), reason: '${c.key} cortada a la izquierda');
        expect(r.right, lessThanOrEqualTo(s.width), reason: '${c.key} cortada a la derecha');
        expect(r.top, greaterThanOrEqualTo(d.cabecera.bottom - 0.5), reason: '${c.key} sobre la cabecera');
        expect(r.bottom, lessThanOrEqualTo(s.height - abajo), reason: '${c.key} bajo la barra');
        expect(r.width, greaterThanOrEqualTo(d.modo == ModoPortada.horizontal ? 64 : 80), reason: '${c.key} demasiado estrecha');
        expect(r.height, greaterThanOrEqualTo(54), reason: '${c.key} demasiado baja');
        // Proporción razonable: ni torres ni tiras.
        expect(r.height / r.width, lessThanOrEqualTo(2.5), reason: '${c.key} deformada');
        expect(r.width / r.height, lessThanOrEqualTo(2.65), reason: '${c.key} deformada');
      }
      for (var i = 0; i < cajas.length; i++) {
        for (var j = i + 1; j < cajas.length; j++) {
          final x = cajas[i].intersect(cajas[j]);
          expect(x.width <= 0.5 || x.height <= 0.5, isTrue, reason: 'carpetas solapadas');
        }
      }
      // DIETA ACTUAL: la de mayor tamaño.
      final dieta = d.carpetas[Carpeta.dietaActual]!;
      for (final c in d.carpetas.entries) {
        if (c.key == Carpeta.dietaActual) continue;
        expect(dieta.height, greaterThan(c.value.height), reason: 'DIETA ACTUAL debe ser la más alta');
      }
      // Centrada en horizontal y con el holograma justo debajo.
      expect((dieta.center.dx - s.width / 2).abs(), lessThan(1));
      expect(d.holograma.top, greaterThanOrEqualTo(dieta.bottom - d.holograma.height * 0.1));
      expect(d.holograma.bottom, lessThanOrEqualTo(d.estado.top + 2));
      expect(d.estado.bottom, lessThanOrEqualTo(s.height - abajo + 0.5));
      // Simetría: el borde izquierdo de la columna izquierda refleja el
      // derecho de la derecha.
      final izq = d.carpetas[Carpeta.suplementacion]!;
      final der = d.carpetas[Carpeta.misDietas]!;
      expect((izq.left - (s.width - der.right)).abs(), lessThan(s.width * 0.02));
      // Cada carpeta conserva exactamente la proporción del diseño matriz.
      for (final c in d.carpetas.entries) {
        expect(c.value.height / c.value.width, closeTo(DisenoMatriz.proporcion(c.key), 0.005),
            reason: '${c.key} deformada respecto al diseño');
      }
      final dietaR = d.carpetas[Carpeta.dietaActual]!;
      if (d.modo == ModoPortada.movil) {
        // Filas de dos: PERFIL/INFORMES, SUPLEMENTACIÓN/MIS DIETAS, DIETA
        // ACTUAL con la plataforma y LISTA/EVOLUCIÓN, de arriba abajo.
        final p = d.carpetas[Carpeta.perfil]!, c2 = d.carpetas[Carpeta.compra]!;
        expect(izq.top, greaterThan(p.bottom));
        expect(dietaR.top, greaterThan(izq.bottom));
        expect(c2.top, greaterThan(d.holograma.top));
        expect(izq.right, lessThan(s.width / 2));
        expect(der.left, greaterThan(s.width / 2));
        expect(d.lienzo, isNull);
      } else {
        expect(dietaR.left, greaterThan(izq.right), reason: 'hueco columna izquierda');
        expect(der.left, greaterThan(dietaR.right), reason: 'hueco columna derecha');
      }
      expect(dietaR.width, greaterThan(izq.width * 1.2));
      if (d.modo == ModoPortada.vertical) {
        final p = d.carpetas[Carpeta.perfil]!, i = d.carpetas[Carpeta.informes]!;
        // Misma escala para todas: posiciones relativas del diseño.
        expect(p.width / izq.width, closeTo(392 / 320, 0.01));
        expect(i.left, greaterThan(p.right));
        expect(izq.top, greaterThan(p.bottom));
        expect(d.carpetas[Carpeta.compra]!.top, greaterThan(izq.bottom));
        expect(d.separacionVertical, greaterThan(0));
        // Marca compacta: como mucho el 66 % del ancho y el 22 % del alto útil.
        expect(d.logo.width, lessThanOrEqualTo(s.width * 0.661));
        expect(d.logo.height, lessThanOrEqualTo(util * 0.22));
        expect(d.tamLema, greaterThanOrEqualTo(11));
        expect(d.lema.bottom, lessThanOrEqualTo(p.top));
        final finBotones = 24 + (util * 0.012).clamp(0, 10) + d.boton;
        final huecoEntre = s.width - 2 * (d.margenBotones + 2.18 * d.boton);
        expect(d.logo.width <= huecoEntre || d.logo.top + d.logo.height * 0.29 >= finBotones - 1, isTrue,
            reason: 'marca encima de los pulsadores');
        if (d.lienzo != null) expect(d.lienzo!.width, greaterThanOrEqualTo(s.width * 0.98));
      }
      // Pulsadores accesibles (≥ 44 dp) y marca entre ellos.
      expect(d.boton, greaterThanOrEqualTo(48));
      expect(d.logo.width, greaterThan(100));
    });
  }

  test('recortes laterales (cámara en horizontal) se respetan', () {
    const s = Size(873, 393);
    final d = DistribucionPortada.calcular(s, arriba: 0, abajo: 62, izquierdaSegura: 32, derechaSegura: 0);
    for (final r in d.carpetas.values) {
      expect(r.left, greaterThanOrEqualTo(32));
    }
  });
}

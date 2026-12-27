// Distribución adaptable de la portada: sin solapes, sin carpetas cortadas
// ni deformadas, DIETA ACTUAL la mayor y composición centrada en todas las
// relaciones de aspecto habituales (vertical y horizontal).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/presentation/pantallas/inicio.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/portada/carpeta_holografica.dart';
import 'package:nutriapp/presentation/widgets/portada/conexiones_portada.dart';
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
  final barra =
      s.height < 520 ? 56.0 : (s.shortestSide * 0.17).clamp(66.0, 92.0);
  return barra * 1.10 + 6 + (s.height > s.width ? 16 : 0);
}

void main() {
  for (final e in formatos.entries) {
    test('distribución ${e.key}', () {
      final s = e.value;
      final abajo = abajoPara(s);
      final d = DistribucionPortada.calcular(s, arriba: 24, abajo: abajo);
      final util = s.height - 24 - abajo;
      expect(
        d.modo,
        s.height > s.width ? ModoPortada.vertical : ModoPortada.horizontal,
      );
      // Sin desplazamiento: todo cabe en la pantalla.
      expect(d.alto, s.height, reason: 'no debe hacer falta desplazar');
      final cajas = d.carpetas.values.toList();
      expect(d.carpetas.length, 7);
      for (final c in d.carpetas.entries) {
        final r = c.value;
        expect(
          r.left,
          greaterThanOrEqualTo(0),
          reason: '${c.key} cortada a la izquierda',
        );
        expect(
          r.right,
          lessThanOrEqualTo(s.width),
          reason: '${c.key} cortada a la derecha',
        );
        expect(
          r.top,
          greaterThanOrEqualTo(d.cabecera.bottom - 0.5),
          reason: '${c.key} sobre la cabecera',
        );
        expect(
          r.bottom,
          lessThanOrEqualTo(s.height - abajo),
          reason: '${c.key} bajo la barra',
        );
        expect(
          r.width,
          greaterThanOrEqualTo(d.modo == ModoPortada.horizontal ? 64 : 80),
          reason: '${c.key} demasiado estrecha',
        );
        expect(
          r.height,
          greaterThanOrEqualTo(54),
          reason: '${c.key} demasiado baja',
        );
        // Proporción razonable: ni torres ni tiras.
        expect(
          r.height / r.width,
          lessThanOrEqualTo(2.5),
          reason: '${c.key} deformada',
        );
        expect(
          r.width / r.height,
          lessThanOrEqualTo(2.65),
          reason: '${c.key} deformada',
        );
      }
      for (var i = 0; i < cajas.length; i++) {
        for (var j = i + 1; j < cajas.length; j++) {
          final x = cajas[i].intersect(cajas[j]);
          expect(
            x.width <= 0.5 || x.height <= 0.5,
            isTrue,
            reason: 'carpetas solapadas',
          );
        }
      }
      // DIETA ACTUAL: la de mayor tamaño.
      final dieta = d.carpetas[Carpeta.dietaActual]!;
      for (final c in d.carpetas.entries) {
        if (c.key == Carpeta.dietaActual) continue;
        expect(
          dieta.height,
          greaterThan(c.value.height),
          reason: 'DIETA ACTUAL debe ser la más alta',
        );
      }
      // Centrada en horizontal y con el holograma justo debajo.
      expect((dieta.center.dx - s.width / 2).abs(), lessThan(1));
      expect(
        d.holograma.top,
        greaterThanOrEqualTo(dieta.bottom - d.holograma.height * 0.1),
      );
      expect(d.holograma.bottom, lessThanOrEqualTo(d.estado.top + 2));
      expect(d.estado.bottom, lessThanOrEqualTo(s.height - abajo + 0.5));
      // Simetría: el borde izquierdo de la columna izquierda refleja el
      // derecho de la derecha.
      final izq = d.carpetas[Carpeta.suplementacion]!;
      final der = d.carpetas[Carpeta.misDietas]!;
      expect(
        (izq.left - (s.width - der.right)).abs(),
        lessThan(s.width * 0.02),
      );
      // La composición ocupa todo el alto: de la marca a la barra inferior.
      expect(
        d.estado.bottom,
        greaterThan(s.height - abajo - 48),
        reason: 'hueco vacío sobre la barra',
      );
      // Red de conexiones: todos los tramos dentro de la pantalla y cada
      // carpeta enlazada con la red.
      final red = PintorConexiones(
        carpetas: d.carpetas,
        holograma: d.holograma,
        separacion: d.separacion,
      ).segmentos(s);
      expect(red, isNotEmpty);
      for (final (a, b, _) in red) {
        for (final p in [a, b]) {
          expect(
            p.dx >= -0.5 &&
                p.dx <= s.width + 0.5 &&
                p.dy >= 0 &&
                p.dy <= s.height,
            isTrue,
            reason: 'conexión fuera de la pantalla',
          );
        }
      }
      for (final c in d.carpetas.entries) {
        final r = c.value.inflate(1);
        expect(
          red.any((t) => r.contains(t.$1) || r.contains(t.$2)),
          isTrue,
          reason: '${c.key} sin conexión',
        );
      }
      final dietaR = d.carpetas[Carpeta.dietaActual]!;
      {
        expect(
          dietaR.left,
          greaterThan(izq.right),
          reason: 'hueco columna izquierda',
        );
        expect(
          der.left,
          greaterThan(dietaR.right),
          reason: 'hueco columna derecha',
        );
      }
      // DIETA ACTUAL, la protagonista: en horizontal, la de mayor superficie
      // (en vertical sigue las proporciones del diseño de referencia: la más
      // alta, ver abajo).
      for (final c in d.carpetas.entries) {
        if (c.key == Carpeta.dietaActual || d.modo == ModoPortada.vertical) {
          continue;
        }
        final a = c.value.width * c.value.height;
        expect(
          dietaR.width * dietaR.height,
          greaterThan(a * 1.05),
          reason: 'DIETA ACTUAL debe ser la mayor',
        );
      }
      if (d.modo == ModoPortada.vertical) {
        final p = d.carpetas[Carpeta.perfil]!,
            i = d.carpetas[Carpeta.informes]!;
        // Sin huecos gigantes entre la marca y las carpetas.
        expect(
          p.top - d.cabecera.bottom,
          lessThan(s.height * 0.12),
          reason: 'hueco bajo la marca',
        );
        // Filas del prompt: superior (2), central (3, DIETA ACTUAL la mayor),
        // inferior (2) y, debajo, la única plataforma de IA.
        final compra = d.carpetas[Carpeta.compra]!,
            evo = d.carpetas[Carpeta.evolucion]!;
        expect(i.left, greaterThan(p.right));
        expect(izq.top, greaterThan(p.bottom));
        expect(dietaR.top, greaterThan(p.bottom));
        expect(
          compra.top,
          greaterThan(dietaR.bottom),
          reason: 'LISTA DE LA COMPRA en la fila inferior',
        );
        expect(
          evo.top,
          greaterThan(dietaR.bottom),
          reason: 'EVOLUCIÓN en la fila inferior',
        );
        expect(evo.left, greaterThan(compra.right));
        expect(
          d.holograma.top,
          greaterThan(compra.bottom),
          reason: 'plataforma IA bajo la fila inferior',
        );
        // Proporciones del diseño de referencia: DIETA ACTUAL es la más alta
        // de todas y sobresale por arriba de sus laterales, alineadas abajo.
        for (final k in Carpeta.values.where(
          (k) => d.carpetas.containsKey(k) && k != Carpeta.dietaActual,
        )) {
          expect(
            dietaR.height,
            greaterThan(d.carpetas[k]!.height),
            reason: 'DIETA ACTUAL más alta que $k',
          );
        }
        expect(
          izq.top,
          greaterThan(dietaR.top + 1),
          reason: 'DIETA ACTUAL sobresale por arriba',
        );
        expect(
          izq.height / izq.width,
          lessThanOrEqualTo(2.2),
          reason: 'laterales centrales deformadas',
        );
        // Marca compacta: como mucho el 66 % del ancho y el 22 % del alto útil.
        expect(d.logo.width, lessThanOrEqualTo(s.width * 0.661));
        expect(d.logo.height, lessThanOrEqualTo(util * 0.22));
        expect(d.tamLema, greaterThanOrEqualTo(11));
        expect(d.lema.bottom, lessThanOrEqualTo(p.top));
        final finBotones = 24 + (util * 0.012).clamp(0, 10) + d.boton;
        final huecoEntre = s.width - 2 * (d.margenBotones + 2.18 * d.boton);
        expect(
          d.logo.width <= huecoEntre ||
              d.logo.top + d.logo.height * 0.29 >= finBotones - 1,
          isTrue,
          reason: 'marca encima de los pulsadores',
        );
      }
      // Pulsadores accesibles (≥ 44 dp) y marca entre ellos.
      expect(d.boton, greaterThanOrEqualTo(48));
      expect(d.logo.width, greaterThanOrEqualTo(100));

      // Marco exacto del diseño: la ilustración ocupa toda la cara de cristal
      // y el título va encima, ambos dentro de la carpeta.
      final rot = rotulosPortada(d);
      for (final c in d.carpetas.entries) {
        final tam = c.value.size;
        final cara = CarpetaHolografica.caraDe(tam, c.key);
        final sitio = CarpetaHolografica.colocacion(
          tam,
          c.key,
          rot.textos[c.key]!,
          rot.tam[c.key]!,
        );
        final nombre = '${e.key} ${c.key.name}';
        final caja = Offset.zero & tam;
        bool dentro(Rect a, Rect b) =>
            b.contains(a.topLeft) &&
            b.contains(a.bottomRight - const Offset(0.01, 0.01));
        expect(
          dentro(cara, caja),
          isTrue,
          reason: '$nombre: la cara se sale de la carpeta',
        );
        expect(
          dentro(sitio.rotulo, cara),
          isTrue,
          reason: '$nombre: el título se sale de la cara',
        );
        // Ilustración ajustada a la carpeta: llena todo el ancho de la cara
        // o (en carpetas muy apaisadas) su alto completo.
        final z = sitio.zona;
        final cajaDis = CarpetaHolografica.cajaDisenoUsuario[c.key];
        if (c.key == Carpeta.perfil) {
          // Como su diseño: dibujo que rellena la cara con la cabeza dentro
          // (los pies quedan bajo el título sombreado).
          expect(
            sitio.ilustracion.top + sitio.ilustracion.height * 0.03,
            greaterThanOrEqualTo(cara.top - 0.01),
            reason: '$nombre: cabeza cortada',
          );
          // Rellena todo el fondo de la cara.
          expect(
            sitio.ilustracion.left,
            lessThanOrEqualTo(cara.left + 0.01),
            reason: '$nombre: hueco a la izquierda',
          );
          expect(
            sitio.ilustracion.right,
            greaterThanOrEqualTo(cara.right - 0.01),
            reason: '$nombre: hueco a la derecha',
          );
          expect(
            sitio.ilustracion.bottom,
            greaterThanOrEqualTo(cara.bottom - 0.01),
            reason: '$nombre: hueco abajo',
          );
        } else if (cajaDis != null) {
          // Tamaño del diseño individual: entero dentro de su caja y llenándola
          // a lo ancho o a lo alto.
          final t = Rect.fromLTRB(
            cara.left + cara.width * cajaDis.left,
            cara.top + cara.height * cajaDis.top,
            cara.left + cara.width * cajaDis.right,
            cara.top + cara.height * cajaDis.bottom,
          );
          // Entero a lo alto (a lo ancho, solo SUPLEMENTACIÓN deja fuera sus
          // adornos laterales, como en su diseño).
          expect(
            sitio.ilustracion.top >= cara.top - 0.01 &&
                sitio.ilustracion.bottom <= cara.bottom + 0.01,
            isTrue,
            reason: '$nombre: dibujo recortado',
          );
          if (c.key != Carpeta.suplementacion) {
            expect(
              dentro(sitio.ilustracion, cara.inflate(0.01)),
              isTrue,
              reason: '$nombre: dibujo recortado',
            );
          }
          final altoMax = c.key == Carpeta.evolucion
              ? cara.bottom - sitio.rotulo.bottom - cara.height * 0.015
              : cara.height * 0.98;
          expect(
            sitio.ilustracion.width >= t.width - 0.02 ||
                sitio.ilustracion.height >= altoMax - 0.02,
            isTrue,
            reason: '$nombre: más pequeño que en el diseño',
          );
          if (c.key == Carpeta.evolucion) {
            expect(
              sitio.ilustracion.top,
              greaterThanOrEqualTo(sitio.rotulo.bottom - 0.01),
              reason: '$nombre: pisa el título',
            );
          }
        } else {
          // DIETA ACTUAL y MIS DIETAS: completos sin pisar el título.
          expect(
            z.bottom,
            lessThanOrEqualTo(sitio.rotulo.top + 0.01),
            reason: '$nombre: pisa el título',
          );
          expect(
            dentro(sitio.ilustracion, z.inflate(0.01)),
            isTrue,
            reason: '$nombre: dibujo recortado',
          );
        }
        expect(sitio.cara, cara);
        expect(
          cara.width,
          greaterThanOrEqualTo(tam.width * 0.85),
          reason: '$nombre: cara estrecha',
        );
      }
    });
  }

  test('tamaños de las ilustraciones exactas coinciden con los WebP', () {
    for (final e in CarpetaHolografica.tamanoIlustracionExacta.entries) {
      final b = File(CarpetaHolografica.ilustracionDe(e.key)).readAsBytesSync();
      // Cabecera VP8X: ancho y alto del lienzo (24 bits, menos 1).
      expect(String.fromCharCodes(b.sublist(12, 16)), 'VP8X');
      final w = 1 + b[24] + (b[25] << 8) + (b[26] << 16);
      final h = 1 + b[27] + (b[28] << 8) + (b[29] << 16);
      expect(Size(w.toDouble(), h.toDouble()), e.value, reason: e.key.name);
    }
  });

  test(
    'marcos, ilustraciones y plataforma IA exactos del diseño del usuario',
    () {
      for (final c in carpetasPortada) {
        for (final ruta in [
          CarpetaHolografica.marcoDe(c),
          CarpetaHolografica.ilustracionDe(c),
        ]) {
          final b = File(ruta).readAsBytesSync();
          expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF', reason: ruta);
          expect(String.fromCharCodes(b.sublist(8, 12)), 'WEBP', reason: ruta);
          expect(
            b.length,
            greaterThan(20000),
            reason: '$ruta demasiado pequeña',
          );
        }
        // El mapeo del marco conserva las esquinas: con la proporción exacta
        // del diseño la cara es la fracción indicada del cuerpo.
        final p = PiezaCarpeta.de(c);
        final cara = CarpetaHolografica.caraDe(p.referencia.size, c);
        expect(cara.left, closeTo(p.cara.left * p.referencia.width, 0.01));
        expect(cara.bottom, closeTo(p.cara.bottom * p.referencia.height, 0.01));
      }
      expect(File('assets/portada/plataforma_ia.webp').existsSync(), isTrue);
    },
  );

  test('imágenes de las carpetas: JPEG ampliados (≥ 680 px)', () {
    for (final c in Carpeta.values) {
      final ruta = CarpetaHolografica.imagenDe(c);
      final f = File(ruta);
      if (!f.existsSync()) continue; // carpetas que no están en la portada
      final b = f.readAsBytesSync();
      // Busca el marcador SOF (0xFFC0–0xFFC2) para leer las dimensiones.
      var i = 2, ancho = 0, alto = 0;
      while (i < b.length - 9) {
        if (b[i] != 0xFF) {
          i++;
          continue;
        }
        final m = b[i + 1];
        final largo = (b[i + 2] << 8) | b[i + 3];
        if (m >= 0xC0 && m <= 0xC2) {
          alto = (b[i + 5] << 8) | b[i + 6];
          ancho = (b[i + 7] << 8) | b[i + 8];
          break;
        }
        i += 2 + largo;
      }
      // Ilustraciones del diseño de referencia ampliadas ×4 (Real-ESRGAN).
      expect(math.max(ancho, alto), greaterThanOrEqualTo(680), reason: ruta);
      expect(math.min(ancho, alto), greaterThanOrEqualTo(470), reason: ruta);
      expect(
        Size(ancho.toDouble(), alto.toDouble()),
        IlustracionCarpeta.tamanoIlustracion[ruta],
        reason: ruta,
      );
    }
    for (final n in [
      'perfil',
      'informes',
      'suplementacion',
      'dietaActual',
      'misDietas',
      'compra',
      'evolucion',
    ]) {
      expect(
        File('assets/portada/esc_$n.jpg').existsSync(),
        isTrue,
        reason: 'falta esc_$n.jpg',
      );
    }
  });

  test('recortes laterales (cámara en horizontal) se respetan', () {
    const s = Size(873, 393);
    final d = DistribucionPortada.calcular(
      s,
      arriba: 0,
      abajo: 62,
      izquierdaSegura: 32,
      derechaSegura: 0,
    );
    for (final r in d.carpetas.values) {
      expect(r.left, greaterThanOrEqualTo(32));
    }
  });
}

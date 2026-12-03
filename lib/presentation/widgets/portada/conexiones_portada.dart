import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../tema/carpetas.dart';
import 'carpeta_holografica.dart';
import 'holograma_ia.dart';

/// Red de conexiones de la portada: pistas de circuito luminosas que corren
/// por los huecos entre carpetas y unen cada carpeta con el núcleo IA (y los
/// laterales con el circuito del fondo). Se dibuja entre el fondo y las
/// carpetas, así que solo se ve en las separaciones: parece que todas las
/// carpetas están interconectadas.
class PintorConexiones extends CustomPainter {
  PintorConexiones({
    required this.carpetas,
    required this.holograma,
    required this.separacion,
    this.intensidad = 1,
  });

  final Map<Carpeta, Rect> carpetas;
  final Rect holograma;
  final double separacion;
  final double intensidad;

  static const _cian = Color(0xFF3FF0FF);

  /// Segmentos (con su color) que forman la red; público para las pruebas.
  List<(Offset, Offset, Color)> segmentos(Size s) {
    final out = <(Offset, Offset, Color)>[];
    final dieta = carpetas[Carpeta.dietaActual];
    if (dieta == null) return out;
    final g = separacion;
    final xL = dieta.left - g / 2, xR = dieta.right + g / 2;
    final c = holograma.topLeft + PintorNucleoIa.centroChip(holograma.size);
    final rc = PintorNucleoIa.radioChip(holograma.size);
    final izquierda = carpetas.entries.where((e) => e.key != Carpeta.dietaActual && e.value.right <= dieta.left + 1).toList();
    final derecha = carpetas.entries.where((e) => e.key != Carpeta.dietaActual && e.value.left >= dieta.right - 1).toList();
    final arriba = carpetas.entries
        .where((e) => e.key != Carpeta.dietaActual && e.value.bottom <= dieta.top + 1)
        .toList();
    final yFila = dieta.top - g / 2;
    void seg(Offset a, Offset b, [Color col = _cian]) => out.add((a, b, col));
    Color neon(Carpeta k) => ColoresCarpeta.de(k).neon;

    // Buses verticales a ambos lados de DIETA ACTUAL, hasta la altura del chip.
    double inicio(List<MapEntry<Carpeta, Rect>> col) =>
        arriba.isNotEmpty ? yFila : col.map((e) => e.value.top + e.value.height / 2).fold(c.dy, math.min);
    if (izquierda.isNotEmpty) seg(Offset(xL, inicio(izquierda)), Offset(xL, c.dy));
    if (derecha.isNotEmpty) seg(Offset(xR, inicio(derecha)), Offset(xR, c.dy));
    // Del bus al chip «IA».
    seg(Offset(xL, c.dy), Offset(c.dx - rc * 1.05, c.dy));
    seg(Offset(xR, c.dy), Offset(c.dx + rc * 1.05, c.dy));
    // DIETA ACTUAL baja directamente al chip.
    seg(Offset(dieta.center.dx, dieta.bottom), Offset(dieta.center.dx, c.dy - rc * 1.05), neon(Carpeta.dietaActual));

    // Carpetas laterales: del borde interior al bus y del exterior al borde
    // de la pantalla (enlace con el circuito del fondo).
    for (final e in izquierda) {
      final y = e.value.center.dy;
      seg(Offset(e.value.right, y), Offset(xL, y), neon(e.key));
      seg(Offset(0, y), Offset(e.value.left, y), neon(e.key));
    }
    for (final e in derecha) {
      final y = e.value.center.dy;
      seg(Offset(e.value.left, y), Offset(xR, y), neon(e.key));
      seg(Offset(e.value.right, y), Offset(s.width, y), neon(e.key));
    }
    // Fila superior: bus horizontal en el hueco y una bajada por carpeta.
    if (arriba.isNotEmpty) {
      seg(Offset(math.min(xL, arriba.map((e) => e.value.center.dx).reduce(math.min)), yFila),
          Offset(math.max(xR, arriba.map((e) => e.value.center.dx).reduce(math.max)), yFila));
      for (final e in arriba) {
        seg(Offset(e.value.center.dx, e.value.bottom), Offset(e.value.center.dx, yFila), neon(e.key));
        seg(Offset(e.value.center.dx, yFila), Offset(e.value.center.dx, yFila), neon(e.key));
      }
      seg(Offset(dieta.center.dx, yFila), Offset(dieta.center.dx, dieta.top), neon(Carpeta.dietaActual));
      // Enlace entre PERFIL e INFORMES por su hueco central.
      if (arriba.length == 2) {
        final a = arriba[0].value, b = arriba[1].value;
        final izq = a.left < b.left ? a : b, der = a.left < b.left ? b : a;
        final y = izq.center.dy;
        seg(Offset(izq.right, y), Offset(der.left, y));
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final k = 0.45 + 0.55 * intensidad.clamp(0.0, 1.0);
    final grosor = (separacion * 0.16).clamp(1.4, 3.2);
    final halo = Paint()
      ..strokeWidth = grosor * 4
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, grosor * 2);
    final nucleo = Paint()
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    final nodos = <Offset, Color>{};
    for (final (a, b, col) in segmentos(s)) {
      if ((a - b).distance < 0.5) {
        nodos[a] = col;
        continue;
      }
      halo.color = col.withValues(alpha: 0.45 * k);
      canvas.drawLine(a, b, halo);
      nucleo.color = Color.lerp(col, Colors.white, 0.35)!.withValues(alpha: 0.95 * k);
      canvas.drawLine(a, b, nucleo);
      nodos.putIfAbsent(a, () => col);
      nodos.putIfAbsent(b, () => col);
    }
    final brillo = Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, grosor * 2);
    final punto = Paint();
    for (final e in nodos.entries) {
      // Los extremos en el borde de la pantalla no llevan nodo.
      if (e.key.dx <= 0.5 || e.key.dx >= s.width - 0.5) continue;
      brillo.color = e.value.withValues(alpha: 0.8 * k);
      canvas.drawCircle(e.key, grosor * 2.6, brillo);
      punto.color = Colors.white.withValues(alpha: 0.95 * k);
      canvas.drawCircle(e.key, grosor * 1.2, punto);
    }
  }

  @override
  bool shouldRepaint(covariant PintorConexiones o) =>
      o.holograma != holograma || o.separacion != separacion || o.intensidad != intensidad || !_igual(o.carpetas);

  bool _igual(Map<Carpeta, Rect> otro) =>
      otro.length == carpetas.length && carpetas.entries.every((e) => otro[e.key] == e.value);
}

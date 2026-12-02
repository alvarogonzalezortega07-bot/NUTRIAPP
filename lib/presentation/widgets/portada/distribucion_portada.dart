import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import '../../tema/carpetas.dart';

/// Orientación de la composición de la portada.
enum ModoPortada {
  /// Como el diseño de referencia: PERFIL e INFORMES arriba, DIETA ACTUAL en
  /// el centro con dos carpetas a cada lado y el holograma IA debajo.
  vertical,

  /// Pantallas apaisadas: tres columnas (tres carpetas a cada lado y DIETA
  /// ACTUAL con el holograma en el centro), sin desplazamiento.
  horizontal,
}

/// Distribución calculada de la portada para un tamaño de pantalla concreto.
///
/// No escala una imagen fija: calcula márgenes, separaciones y el tamaño de
/// cada elemento a partir del espacio disponible (áreas seguras incluidas),
/// con límites de proporción para que ninguna carpeta quede deformada.
class DistribucionPortada {
  DistribucionPortada._({
    required this.modo,
    required this.alto,
    required this.cabecera,
    required this.boton,
    required this.logo,
    required this.carpetas,
    required this.holograma,
    required this.estado,
    required this.separacion,
  });

  final ModoPortada modo;

  /// Alto total del contenido (igual a la pantalla salvo en pantallas
  /// diminutas, donde se permite desplazar).
  final double alto;

  /// Zona de la cabecera (marca y pulsadores), bajo la barra de estado.
  final Rect cabecera;

  /// Lado de los pulsadores cuadrados de la cabecera.
  final double boton;

  /// Caja disponible para la marca (hojas, NUTRIAPP, pulso y lema).
  final Rect logo;

  /// Caja de cada carpeta.
  final Map<Carpeta, Rect> carpetas;

  /// Holograma IA con su plataforma (bajo DIETA ACTUAL).
  final Rect holograma;

  /// Mes vigente y estado del plan.
  final Rect estado;

  /// Separación uniforme entre carpetas.
  final double separacion;

  /// Carpetas de la columna izquierda y derecha en modo horizontal.
  static const izquierda = [Carpeta.perfil, Carpeta.suplementacion, Carpeta.compra];
  static const derecha = [Carpeta.informes, Carpeta.misDietas, Carpeta.evolucion];

  /// Calcula la distribución.
  ///
  /// [tamano] es el área de la portada; [arriba] y [abajo] las zonas
  /// ocupadas por la barra de estado y por la barra inferior (o los gestos
  /// del sistema); [izquierdaSegura] y [derechaSegura] los recortes laterales
  /// (cámara en horizontal).
  factory DistribucionPortada.calcular(
    Size tamano, {
    double arriba = 0,
    double abajo = 0,
    double izquierdaSegura = 0,
    double derechaSegura = 0,
  }) {
    final w = tamano.width;
    final h = tamano.height;
    final util = h - arriba - abajo;
    final anchoUtil = w - izquierdaSegura - derechaSegura;
    final vertical = util / anchoUtil >= 1.12;
    return vertical
        ? _vertical(w, h, arriba, abajo, izquierdaSegura, anchoUtil)
        : _horizontal(w, h, arriba, abajo, izquierdaSegura, anchoUtil);
  }

  static double _c(double v, double a, double b) => v.clamp(a, b).toDouble();

  static DistribucionPortada _vertical(
      double w, double h, double arriba, double abajo, double x0, double anchoUtil) {
    final m = _c(anchoUtil * 0.035, 8, 40);
    final g = _c(anchoUtil * 0.03, 8, 28);
    var cabeceraAlto = _c(anchoUtil * 0.30, 104, 230);
    final boton = _c(anchoUtil * 0.12, 48, 72);
    const estadoAlto = 30.0;

    // Ancho del contenido: no más ancho de lo que el alto permite para que
    // las carpetas no queden chatas en tabletas verticales anchas.
    final cw = math.min(anchoUtil - 2 * m, (h - arriba - abajo - cabeceraAlto) * 0.92);
    final xc = x0 + anchoUtil / 2;
    final lado = cw * 0.27;
    final centro = cw - 2 * lado - 2 * g;
    final sup = (cw - g * 2.2) / 2;

    // Reparto vertical: fila superior y dos filas laterales.
    final disponible = h - arriba - abajo - cabeceraAlto - estadoAlto - g * 0.8;
    const r1 = 1.0;
    var gv = g;
    var hs = (disponible - 2 * gv) / (2 + r1);
    // Límites de proporción (ninguna carpeta deformada ni diminuta).
    final hsMax = lado * 1.95;
    final hsMin = math.max(lado * 0.72, 64.0);
    var sobra = 0.0;
    if (hs > hsMax) {
      sobra = (hs - hsMax) * (2 + r1);
      hs = hsMax;
    }
    final h1 = math.min(hs * r1, sup * 1.15);
    sobra += hs * r1 - h1;
    if (hs < hsMin) hs = hsMin;
    // Lo que sobra se reparte: separaciones algo mayores, cabecera mayor y
    // márgenes iguales arriba y abajo (composición centrada).
    if (sobra > 0) {
      final extraG = math.min(sobra * 0.25, g * 1.4);
      gv += extraG / 3;
      sobra -= extraG;
      final extraC = math.min(sobra * 0.35, cabeceraAlto * 0.35);
      cabeceraAlto += extraC;
      sobra -= extraC;
    }
    final margenV = math.max(0.0, sobra / 2);

    final cabecera = Rect.fromLTWH(x0, arriba, anchoUtil, cabeceraAlto);
    final y1 = arriba + cabeceraAlto + margenV;
    final y2 = y1 + h1 + gv;
    final y3 = y2 + hs + gv;
    final fin = y3 + hs;

    final izq = xc - cw / 2;
    final der = xc + cw / 2;
    final ph = _c(centro * 0.40, 56, 190);
    final dietaAlto = 2 * hs + gv - ph * 0.92;
    final carpetas = <Carpeta, Rect>{
      Carpeta.perfil: Rect.fromLTWH(xc - g * 1.1 - sup, y1, sup, h1),
      Carpeta.informes: Rect.fromLTWH(xc + g * 1.1, y1, sup, h1),
      Carpeta.suplementacion: Rect.fromLTWH(izq, y2, lado, hs),
      Carpeta.compra: Rect.fromLTWH(izq, y3, lado, hs),
      Carpeta.misDietas: Rect.fromLTWH(der - lado, y2, lado, hs),
      Carpeta.evolucion: Rect.fromLTWH(der - lado, y3, lado, hs),
      Carpeta.dietaActual: Rect.fromLTWH(xc - centro / 2, y2, centro, dietaAlto),
    };
    final holograma = Rect.fromLTWH(xc - centro * 0.55, y2 + dietaAlto - ph * 0.05, centro * 1.1, ph);
    final estado = Rect.fromLTWH(xc - cw * 0.45, fin + g * 0.4, cw * 0.9, estadoAlto);
    final logoAncho = anchoUtil - 2 * (m + 2 * boton + 10);
    return DistribucionPortada._(
      modo: ModoPortada.vertical,
      alto: math.max(h, estado.bottom + abajo + 4),
      cabecera: cabecera,
      boton: boton,
      logo: Rect.fromCenter(
          center: Offset(xc, arriba + cabeceraAlto * 0.52),
          width: math.max(logoAncho, 100),
          height: cabeceraAlto * 0.96),
      carpetas: carpetas,
      holograma: holograma,
      estado: estado,
      separacion: gv,
    );
  }

  static DistribucionPortada _horizontal(
      double w, double h, double arriba, double abajo, double x0, double anchoUtil) {
    final util = h - arriba - abajo;
    final m = _c(anchoUtil * 0.025, 10, 48);
    final g = _c(util * 0.025, 6, 22);
    final cabeceraAlto = _c(util * 0.21, 52, 170);
    final boton = _c(cabeceraAlto * 0.62, 48, 64);
    const estadoAlto = 28.0;

    final disponible = util - cabeceraAlto - estadoAlto - g;
    var hs = (disponible - 2 * g) / 3;
    hs = math.max(hs, 54);
    final columna = 3 * hs + 2 * g;
    final ph = _c(hs * 0.62, 50, 150);
    final dietaAlto = columna - ph * 0.92;
    final centro = math.min(anchoUtil * 0.30, dietaAlto * 1.05);
    final lado = math.min((anchoUtil - 2 * m - centro - 2 * g * 1.6) / 2, hs * 3.4);
    final total = 2 * lado + centro + 2 * g * 1.6;
    final xc = x0 + anchoUtil / 2;
    final izq = xc - total / 2;
    final der = xc + total / 2;
    final y1 = arriba + cabeceraAlto;
    final carpetas = <Carpeta, Rect>{
      for (var i = 0; i < 3; i++) izquierda[i]: Rect.fromLTWH(izq, y1 + i * (hs + g), lado, hs),
      for (var i = 0; i < 3; i++) derecha[i]: Rect.fromLTWH(der - lado, y1 + i * (hs + g), lado, hs),
      Carpeta.dietaActual: Rect.fromLTWH(xc - centro / 2, y1, centro, dietaAlto),
    };
    final holograma = Rect.fromLTWH(xc - centro * 0.55, y1 + dietaAlto - ph * 0.05, centro * 1.1, ph);
    final fin = y1 + columna;
    final estado = Rect.fromLTWH(xc - centro, fin + g * 0.4, centro * 2, estadoAlto);
    final logoAncho = anchoUtil - 2 * (m + 2 * boton + 10);
    return DistribucionPortada._(
      modo: ModoPortada.horizontal,
      alto: math.max(h, estado.bottom + abajo + 4),
      cabecera: Rect.fromLTWH(x0, arriba, anchoUtil, cabeceraAlto),
      boton: boton,
      logo: Rect.fromCenter(
          center: Offset(xc, arriba + cabeceraAlto * 0.5),
          width: math.max(100, math.min(logoAncho, cabeceraAlto * 3.6)),
          height: cabeceraAlto * 0.94),
      carpetas: carpetas,
      holograma: holograma,
      estado: estado,
      separacion: g,
    );
  }

  /// Margen lateral de los pulsadores de la cabecera.
  double get margenBotones => math.max(8, math.min(40, cabecera.width * 0.035));
}

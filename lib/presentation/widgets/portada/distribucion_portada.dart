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
    required this.lema,
    required this.tamLema,
    double? separacionVertical,
  }) : separacionVertical = separacionVertical ?? separacion;

  /// Separación entre filas (igual o mayor que la horizontal en móviles
  /// alargados).
  final double separacionVertical;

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

  /// Línea del lema «Nutrición Inteligente y Personalizada» y su tamaño.
  final Rect lema;
  final double tamLema;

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
    // Composición de la referencia (Perfil e Informes arriba; Suplementación,
    // Dieta actual y Mis dietas; Lista, IA y Evolución) en vertical y en
    // tabletas en horizontal. Solo los móviles en horizontal, sin alto
    // suficiente, usan tres columnas.
    final vertical = util / anchoUtil >= 1.12 || util >= 480;
    return vertical
        ? _vertical(w, h, arriba, abajo, izquierdaSegura, anchoUtil)
        : _horizontal(w, h, arriba, abajo, izquierdaSegura, anchoUtil);
  }

  static double _c(double v, double a, double b) => v.clamp(a, b).toDouble();

  /// Proporción de la marca sin el lema (hojas, NUTRIAPP y pulso con «IA»).
  static const proporcionMarca = 118 / 300;

  static DistribucionPortada _vertical(
      double w, double h, double arriba, double abajo, double x0, double anchoUtil) {
    final m = _c(anchoUtil * 0.03, 8, 40);
    // Separación única entre todas las carpetas (horizontal y vertical).
    final g = _c(anchoUtil * 0.028, 8, 26);
    final util = h - arriba - abajo;
    final boton = _c(math.min(anchoUtil, util) * 0.12, 48, 72);
    const estadoAlto = 30.0;
    final xc = x0 + anchoUtil / 2;
    final yBotones = arriba + math.min(util * 0.012, 10);

    // Marca compacta como en el diseño (≈ 38 % del ancho, ≈ 15 % del alto),
    // entre los pulsadores; el lema va en su propia línea, legible.
    final mb = _c(anchoUtil * 0.035, 8, 40); // = margenBotones
    final entre = anchoUtil - 2 * (mb + 2.18 * boton + 6);
    final marcaMax = math.min(math.min(anchoUtil * 0.46, 430.0), util * 0.15 / proporcionMarca);

    ({double logoAncho, Rect logo, Rect lema, double tamLema, double fin}) cabecera(double ancho) {
      final alto = ancho * proporcionMarca;
      // Si la marca es más ancha que el hueco entre pulsadores, baja hasta
      // que la palabra NUTRIAPP queda bajo ellos (las hojas, estrechas,
      // siguen entre los pulsadores).
      final top = ancho <= entre ? arriba + 2 : yBotones + boton - alto * 0.29;
      final logo = Rect.fromCenter(center: Offset(xc, top + alto / 2), width: ancho, height: alto);
      final tam = _c(ancho * 0.052, 11, 17);
      final fila = math.max(yBotones + boton, logo.bottom);
      final lema = Rect.fromCenter(
          center: Offset(xc, fila + 2 + tam * 0.72), width: math.min(anchoUtil - 2 * m, math.max(ancho, tam * 22)), height: tam * 1.45);
      return (logoAncho: ancho, logo: logo, lema: lema, tamLema: tam, fin: lema.bottom + g * 0.5);
    }

    var cab = cabecera(math.max(60.0, math.min(entre, marcaMax)));

    // Ancho del contenido y alturas: proporciones del diseño como punto de
    // partida (laterales 0,80; superiores 0,70); si sobra alto, las carpetas
    // crecen hasta un máximo (laterales 1,10; superiores 0,90) y DIETA
    // ACTUAL nunca supera 1,28 ni deja de ser la mayor.
    ({double cw, double lado, double centro, double sup, double hs, double h1, double dieta, double sobra}) rejilla(
        double fin) {
      final disponible = h - abajo - fin - estadoAlto - g * 1.4;
      (double, double, double) medidas(double cw) {
        final lado = cw * 0.27;
        return (lado, cw - 2 * lado - 2 * g, (cw - g) / 2 * 0.90);
      }

      double necesario(double cw, double fl, double fs) {
        final (lado, _, sup) = medidas(cw);
        return sup * fs + 2 * lado * fl + 2 * g;
      }

      var cw = math.min(anchoUtil - 2 * m, 1100.0);
      double hs, h1;
      // Proporciones de partida (las del diseño) y mínimas: en pantallas con
      // poco alto (tableta en horizontal) las carpetas se ensanchan hasta
      // 0,64 / 0,56 antes de reducir el ancho del conjunto.
      const fl0 = 0.80, fs0 = 0.70, flMin = 0.64, fsMin = 0.56;
      if (necesario(cw, fl0, fs0) > disponible) {
        final (lado, _, sup) = medidas(cw);
        if (necesario(cw, flMin, fsMin) <= disponible) {
          // Basta con ensanchar: se interpola entre ambas proporciones.
          final t = (necesario(cw, fl0, fs0) - disponible) /
              (necesario(cw, fl0, fs0) - necesario(cw, flMin, fsMin));
          hs = lado * (fl0 - (fl0 - flMin) * t);
          h1 = sup * (fs0 - (fs0 - fsMin) * t);
        } else {
          var lo = 100.0, hi = cw;
          for (var i = 0; i < 40; i++) {
            final mid = (lo + hi) / 2;
            if (necesario(mid, flMin, fsMin) > disponible) {
              hi = mid;
            } else {
              lo = mid;
            }
          }
          cw = lo;
          final (l2, _, s2) = medidas(cw);
          hs = l2 * flMin;
          h1 = s2 * fsMin;
        }
      } else {
        final (lado, _, sup) = medidas(cw);
        final base = necesario(cw, fl0, fs0);
        // Máximos en móviles alargados: laterales 1,10 y superiores 0,90
        // (la ilustración y el rótulo llenan la carpeta, sin cristal vacío).
        final crece = (sup * 0.20) + 2 * (lado * 0.30);
        final t = math.min(1.0, (disponible - base) / crece);
        hs = lado * (fl0 + 0.30 * t);
        h1 = sup * (fs0 + 0.20 * t);
      }
      hs = math.max(hs, 54);
      final (lado, centro, sup) = medidas(cw);
      // DIETA ACTUAL (≤ 1,18, como el diseño) debe seguir siendo un 15 % más
      // alta que las laterales.
      hs = math.min(hs, centro * 1.18 / 1.15);
      var dieta = math.min(math.min(hs * 1.6, centro * 1.18), 2 * hs + g - 44);
      dieta = math.max(dieta, hs * 1.15);
      h1 = math.max(54.0, math.min(h1, dieta / 1.04));
      final sobra = math.max(0.0, disponible - (h1 + 2 * hs + 2 * g));
      return (cw: cw, lado: lado, centro: centro, sup: sup, hs: hs, h1: h1, dieta: dieta, sobra: sobra);
    }

    var r = rejilla(cab.fin);
    // Lo que sobra (móviles alargados) agranda primero la marca, sin pasar
    // del 60 % del ancho; el resto se reparte por igual arriba y abajo.
    if (r.sobra > 24) {
      final mayor = math.min(math.min(anchoUtil * 0.66, 430.0),
          cab.logoAncho + r.sobra * 0.55 / proporcionMarca);
      // Las hojas (31 % del ancho de la marca) deben caber entre pulsadores.
      final limiteHojas = entre / 0.31;
      final nuevo = math.min(mayor, limiteHojas);
      if (nuevo > cab.logoAncho + 4) {
        final c2 = cabecera(nuevo);
        final r2 = rejilla(c2.fin);
        if (r2.hs >= r.hs - 0.5) {
          cab = c2;
          r = r2;
        }
      }
    }
    // El resto: primero aire entre filas (hasta 2,5 veces la separación
    // horizontal), después márgenes iguales sobre y bajo la rejilla.
    final extraV = math.min(r.sobra * 0.6 / 3, g * 1.5);
    final g2 = g + extraV;
    var margenV = math.max(0.0, r.sobra - 3 * extraV);
    // Parte del espacio libre agranda la plataforma holográfica IA bajo
    // DIETA ACTUAL (como en el diseño, baja por debajo de la última fila).
    final phBase = (2 * r.hs + g2 - r.dieta) / 0.95;
    final extraPlat = math.max(0.0, math.min(margenV * 0.5, r.centro * 0.85 - phBase));
    margenV -= extraPlat;
    // Márgenes iguales arriba (bajo la cabecera) y abajo (sobre la barra).
    final y1 = cab.fin + margenV * 0.5;
    final y2 = y1 + r.h1 + g2;
    final y3 = y2 + r.hs + g2;
    final fin = y3 + r.hs;
    final izq = xc - r.cw / 2;
    final der = xc + r.cw / 2;
    final carpetas = <Carpeta, Rect>{
      Carpeta.perfil: Rect.fromLTWH(xc - g / 2 - r.sup, y1, r.sup, r.h1),
      Carpeta.informes: Rect.fromLTWH(xc + g / 2, y1, r.sup, r.h1),
      Carpeta.suplementacion: Rect.fromLTWH(izq, y2, r.lado, r.hs),
      Carpeta.compra: Rect.fromLTWH(izq, y3, r.lado, r.hs),
      Carpeta.misDietas: Rect.fromLTWH(der - r.lado, y2, r.lado, r.hs),
      Carpeta.evolucion: Rect.fromLTWH(der - r.lado, y3, r.lado, r.hs),
      Carpeta.dietaActual: Rect.fromLTWH(xc - r.centro / 2, y2, r.centro, r.dieta),
    };
    // Plataforma IA bajo DIETA ACTUAL, ocupando el resto de la columna.
    final ph = math.min((fin - (y2 + r.dieta)) / 0.95, r.centro * 0.80) + extraPlat;
    final holograma = Rect.fromLTWH(xc - r.centro * 0.55, y2 + r.dieta - ph * 0.05, r.centro * 1.1, ph);
    final estado = Rect.fromLTWH(
        xc - r.cw * 0.45, math.max(fin, holograma.bottom) + g * 0.4 + extraV, r.cw * 0.9, estadoAlto);
    return DistribucionPortada._(
      modo: ModoPortada.vertical,
      alto: math.max(h, estado.bottom + abajo + 4),
      cabecera: Rect.fromLTRB(x0, arriba, x0 + anchoUtil, cab.fin),
      boton: boton,
      logo: cab.logo,
      lema: cab.lema,
      tamLema: cab.tamLema,
      carpetas: carpetas,
      holograma: holograma,
      estado: estado,
      separacion: g,
      separacionVertical: g2,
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
    final lado = math.min((anchoUtil - 2 * m - centro - 2 * g) / 2, hs * 2.6);
    final total = 2 * lado + centro + 2 * g;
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
    // Marca y lema en la misma fila (pantallas apaisadas, poco alto): la
    // marca ocupa casi todo el alto de la cabecera y el lema va a su lado.
    final tamLema = _c(cabeceraAlto * 0.19, 11, 15);
    final libre = anchoUtil - 2 * (m + 2.18 * boton + 10);
    final lemaAncho = tamLema * 21.5;
    var logoAncho = math.min((cabeceraAlto * 0.92) / proporcionMarca, libre - lemaAncho - 10);
    final aLado = logoAncho >= 110;
    if (!aLado) {
      logoAncho = math.max(100.0, math.min(libre, (cabeceraAlto - tamLema * 1.6 - 4) / proporcionMarca));
    }
    final logoAlto = logoAncho * proporcionMarca;
    final grupo = aLado ? logoAncho + 10 + lemaAncho : logoAncho;
    final logo = Rect.fromLTWH(xc - grupo / 2, arriba + (aLado ? (cabeceraAlto - logoAlto) / 2 : 2), logoAncho, logoAlto);
    final lema = aLado
        ? Rect.fromLTWH(logo.right + 10, logo.top + logoAlto * 0.62 - tamLema * 0.72, lemaAncho, tamLema * 1.45)
        : Rect.fromCenter(
            center: Offset(xc, logo.bottom + 2 + tamLema * 0.72), width: math.min(libre, lemaAncho), height: tamLema * 1.45);
    return DistribucionPortada._(
      modo: ModoPortada.horizontal,
      alto: math.max(h, estado.bottom + abajo + 4),
      cabecera: Rect.fromLTWH(x0, arriba, anchoUtil, cabeceraAlto),
      boton: boton,
      logo: logo,
      lema: lema,
      tamLema: tamLema,
      carpetas: carpetas,
      holograma: holograma,
      estado: estado,
      separacion: g,
    );
  }

  /// Margen lateral de los pulsadores de la cabecera.
  double get margenBotones => math.max(8, math.min(40, cabecera.width * 0.035));
}

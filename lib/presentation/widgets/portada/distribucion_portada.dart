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

  /// Móviles alargados: las mismas carpetas del diseño, a mayor tamaño, en
  /// filas de dos (PERFIL e INFORMES; SUPLEMENTACIÓN y MIS DIETAS; DIETA
  /// ACTUAL con la plataforma IA; LISTA DE LA COMPRA y EVOLUCIÓN). El diseño
  /// es casi cuadrado y, colocado tal cual, dejaría media pantalla vacía.
  movil,
}

/// Medidas del diseño matriz (lienzo de 1205 × 1306): caja de cada carpeta,
/// simétrica respecto al centro (x = 602,5), y la plataforma IA. Las
/// carpetas de la portada son las piezas recortadas de ese diseño, así que se
/// colocan con sus proporciones exactas.
class DisenoMatriz {
  static const ancho = 1205.0;
  static const alto = 1306.0;
  static const centro = 602.5;

  /// Margen de resplandor que rodea cada carpeta en su imagen recortada.
  static const margen = 16.0;

  static const carpetas = <Carpeta, Rect>{
    Carpeta.perfil: Rect.fromLTRB(180, 190, 572, 474),
    Carpeta.informes: Rect.fromLTRB(629, 190, 1025, 474),
    Carpeta.suplementacion: Rect.fromLTRB(43, 482, 363, 726),
    Carpeta.dietaActual: Rect.fromLTRB(382.5, 476, 822.5, 852),
    Carpeta.misDietas: Rect.fromLTRB(832, 482, 1162, 726),
    Carpeta.compra: Rect.fromLTRB(47, 742, 367, 1008),
    Carpeta.evolucion: Rect.fromLTRB(828, 742, 1158, 1008),
  };

  /// Plataforma holográfica IA bajo DIETA ACTUAL.
  static const plataforma = Rect.fromLTRB(372.5, 872, 832.5, 1058);

  /// Zona ocupada (sin resplandor): de x 43 a 1162 y de y 190 a 1058.
  static const zona = Rect.fromLTRB(43, 190, 1162, 1058);

  /// Rótulo de cada carpeta dentro de su imagen recortada (coordenadas de
  /// la imagen a escala 1, que incluye el margen de resplandor): mismo sitio
  /// y tamaño que en el diseño.
  static const rotulos = <Carpeta, Rect>{
    Carpeta.perfil: Rect.fromLTRB(116, 206, 321, 261),
    Carpeta.informes: Rect.fromLTRB(124, 186, 329, 271),
    Carpeta.suplementacion: Rect.fromLTRB(52, 194, 302, 222),
    Carpeta.dietaActual: Rect.fromLTRB(110, 275, 355, 355),
    Carpeta.misDietas: Rect.fromLTRB(124, 174, 244, 229),
    Carpeta.compra: Rect.fromLTRB(101, 189, 276, 244),
    Carpeta.evolucion: Rect.fromLTRB(82, 189, 297, 244),
  };

  /// Proporción alto/ancho de cada carpeta del diseño.
  static double proporcion(Carpeta c) => carpetas[c]!.height / carpetas[c]!.width;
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
    this.escala = 1,
    this.lienzo,
  }) : separacionVertical = separacionVertical ?? separacion;

  /// Escala del diseño matriz (1 = 1205 px de ancho de lienzo).
  final double escala;

  /// Lienzo del diseño matriz colocado en pantalla (para alinear el fondo
  /// con las carpetas exactamente como en el diseño).
  final Rect? lienzo;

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

    // Composición del diseño matriz a escala uniforme: el mayor tamaño que
    // cabe a lo ancho (el resplandor exterior puede asomar al borde) y a lo
    // alto. Las carpetas conservan sus proporciones exactas.
    const z = DisenoMatriz.zona;
    ({double s, double sobra}) escala(double fin) {
      final disponible = h - abajo - fin - estadoAlto - g * 1.2;
      final sw = (anchoUtil - 6) / z.width;
      final sh = disponible / z.height;
      final s = math.min(sw, sh);
      return (s: s, sobra: math.max(0.0, disponible - z.height * s));
    }

    var e = escala(cab.fin);
    var movil = _movil(w, h, arriba, abajo, x0, anchoUtil, xc, g, cab, e.s, estadoAlto, boton);
    if (movil != null) {
      // En filas de dos, la marca puede ser mayor (bajo los pulsadores) si
      // las carpetas apenas pierden tamaño (≤ 15 %).
      final mayor = cabecera(math.min(anchoUtil * 0.58, 320.0));
      final m2 = _movil(w, h, arriba, abajo, x0, anchoUtil, xc, g, mayor, 0, estadoAlto, boton);
      if (m2 != null && m2.escala >= movil.escala * 0.85) movil = m2;
      return movil;
    }
    // En móviles alargados sobra alto: primero se agranda la marca (hasta el
    // 66 % del ancho, con las hojas entre los pulsadores).
    if (e.sobra > 24) {
      final mayor = math.min(math.min(anchoUtil * 0.66, 430.0), cab.logoAncho + e.sobra * 0.4 / proporcionMarca);
      final nuevo = math.min(mayor, entre / 0.31);
      if (nuevo > cab.logoAncho + 4) {
        final c2 = cabecera(nuevo);
        final e2 = escala(c2.fin);
        if (e2.s >= e.s - 0.001) {
          cab = c2;
          e = e2;
        }
      }
    }
    final sc = e.s;
    // Lo que aún sobra: un poco de aire entre filas (como mucho el 8 % del
    // alto de una fila lateral) y el resto, abajo.
    final aire = math.min(e.sobra * 0.6 / 2, 244 * sc * 0.22);
    final margenV = math.max(0.0, e.sobra - 2 * aire);
    final x0z = xc - DisenoMatriz.centro * sc;
    // Como en el diseño, las carpetas van justo debajo de la marca; el
    // espacio que sobra queda abajo, donde se ve el suelo del laboratorio.
    final y0z = cab.fin + margenV * 0.35 - z.top * sc;
    Rect mapa(Rect r, double dy) => Rect.fromLTRB(x0z + r.left * sc, y0z + r.top * sc + dy, x0z + r.right * sc, y0z + r.bottom * sc + dy);
    double desplazamiento(Carpeta c) => switch (c) {
          Carpeta.perfil || Carpeta.informes => 0,
          Carpeta.suplementacion || Carpeta.misDietas || Carpeta.dietaActual => aire,
          _ => 2 * aire,
        };
    final carpetas = <Carpeta, Rect>{
      for (final c in DisenoMatriz.carpetas.entries) c.key: mapa(c.value, desplazamiento(c.key)),
    };
    final holograma = mapa(DisenoMatriz.plataforma, aire);
    final fin = math.max(carpetas[Carpeta.compra]!.bottom, holograma.bottom);
    final cw = z.width * sc;
    // Franja del plan justo encima de la barra inferior.
    final estado = Rect.fromLTWH(
        xc - cw * 0.42, math.max(fin + g * 0.6, h - abajo - estadoAlto - g * 0.6), cw * 0.84, estadoAlto);
    final lienzo = Rect.fromLTWH(x0z, y0z + aire, DisenoMatriz.ancho * sc, DisenoMatriz.alto * sc);
    final g2 = (DisenoMatriz.carpetas[Carpeta.suplementacion]!.top - DisenoMatriz.carpetas[Carpeta.perfil]!.bottom) * sc + aire;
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
      escala: sc,
      // Solo si el lienzo cubre todo el ancho (si no, se verían sus bordes):
      // en pantallas apaisadas se usa el fondo común, con su decoración a los lados.
      lienzo: lienzo.width >= w * 0.98 ? lienzo : null,
    );
  }

  /// Filas de dos para móviles alargados (null si no mejora el tamaño de
  /// las carpetas al menos un 3 % respecto a la composición del diseño).
  static DistribucionPortada? _movil(double w, double h, double arriba, double abajo, double x0, double anchoUtil, double xc,
      double g, ({double logoAncho, Rect logo, Rect lema, double tamLema, double fin}) cab, double sRef,
      double estadoAlto, double boton) {
    const c = DisenoMatriz.carpetas;
    const gr = 22.0; // separación del diseño entre carpetas
    final p = c[Carpeta.perfil]!, i = c[Carpeta.informes]!;
    final su = c[Carpeta.suplementacion]!, mi = c[Carpeta.misDietas]!;
    final di = c[Carpeta.dietaActual]!, pl = DisenoMatriz.plataforma;
    final co = c[Carpeta.compra]!, ev = c[Carpeta.evolucion]!;
    final anchoRef = math.max(p.width + i.width, math.max(su.width + mi.width, co.width + ev.width)) + gr;
    final altoRef = p.height + su.height + di.height + pl.height * 0.92 + co.height + 3 * gr;
    final disponible = h - abajo - cab.fin - estadoAlto - g * 1.6;
    final k = math.min((anchoUtil - 12) / anchoRef, disponible / altoRef);
    if (k < sRef * 1.03) return null;
    final sobra = math.max(0.0, disponible - altoRef * k);
    // Aire extra entre filas (hasta media separación del diseño) y el resto,
    // márgenes iguales arriba y abajo.
    final aire = math.min(sobra / 4, gr * k * 0.5);
    final margen = (sobra - 4 * aire) / 2;
    final sep = gr * k + aire;
    var y = cab.fin + margen + aire;
    final carpetas = <Carpeta, Rect>{};
    void fila(Carpeta a, Rect ra, Carpeta b, Rect rb) {
      final ha = ra.height * k, hb = rb.height * k;
      final alto = math.max(ha, hb);
      carpetas[a] = Rect.fromLTWH(xc - gr * k / 2 - ra.width * k, y + alto - ha, ra.width * k, ha);
      carpetas[b] = Rect.fromLTWH(xc + gr * k / 2, y + alto - hb, rb.width * k, hb);
      y += alto + sep;
    }

    fila(Carpeta.perfil, p, Carpeta.informes, i);
    fila(Carpeta.suplementacion, su, Carpeta.misDietas, mi);
    final dieta = Rect.fromLTWH(xc - di.width * k / 2, y, di.width * k, di.height * k);
    carpetas[Carpeta.dietaActual] = dieta;
    final holograma = Rect.fromLTWH(xc - pl.width * k / 2, dieta.bottom - pl.height * k * 0.08, pl.width * k, pl.height * k);
    y = dieta.bottom + pl.height * k * 0.92 + sep;
    fila(Carpeta.compra, co, Carpeta.evolucion, ev);
    final fin = carpetas[Carpeta.compra]!.bottom;
    final cw = anchoRef * k;
    final estado = Rect.fromLTWH(
        xc - cw * 0.48, math.max(fin + g * 0.6, h - abajo - estadoAlto - g * 0.6), cw * 0.96, estadoAlto);
    return DistribucionPortada._(
      modo: ModoPortada.movil,
      alto: math.max(h, estado.bottom + abajo + 4),
      cabecera: Rect.fromLTRB(x0, arriba, x0 + anchoUtil, cab.fin),
      boton: boton,
      logo: cab.logo,
      lema: cab.lema,
      tamLema: cab.tamLema,
      carpetas: carpetas,
      holograma: holograma,
      estado: estado,
      separacion: gr * k,
      separacionVertical: sep,
      escala: k,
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
    // Cada carpeta conserva la proporción del diseño, ajustada a su celda.
    Rect ajustar(Carpeta c, Rect celda, {double alineacion = 0}) {
      final p = DisenoMatriz.proporcion(c);
      var w2 = celda.width, h2 = celda.width * p;
      if (h2 > celda.height) {
        h2 = celda.height;
        w2 = h2 / p;
      }
      final dx = (celda.width - w2) * (alineacion + 1) / 2;
      return Rect.fromLTWH(celda.left + dx, celda.top + (celda.height - h2) / 2, w2, h2);
    }
    final carpetas = <Carpeta, Rect>{
      for (var i = 0; i < 3; i++)
        izquierda[i]: ajustar(izquierda[i], Rect.fromLTWH(izq, y1 + i * (hs + g), lado, hs),
            alineacion: 1),
      for (var i = 0; i < 3; i++)
        derecha[i]: ajustar(derecha[i], Rect.fromLTWH(der - lado, y1 + i * (hs + g), lado, hs),
            alineacion: -1),
      Carpeta.dietaActual: ajustar(Carpeta.dietaActual, Rect.fromLTWH(xc - centro / 2, y1, centro, dietaAlto)),
    };
    final dietaR = carpetas[Carpeta.dietaActual]!;
    final phh = math.min(ph, y1 + columna - dietaR.bottom);
    final holograma = Rect.fromLTWH(xc - phh * 1.24, dietaR.bottom, phh * 2.48, phh);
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

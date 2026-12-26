import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import '../../tema/carpetas.dart';

/// Orientación de la composición de la portada.
enum ModoPortada {
  /// PERFIL e INFORMES arriba, DIETA ACTUAL en el centro con el núcleo IA
  /// debajo y dos carpetas altas a cada lado.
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
  /// Composición vertical sobre el lienzo del diseño (768 × 1376): mismas
  /// columnas que las carpetas vacías del usuario, pero carpetas MÁS ALTAS
  /// (como en sus diseños individuales) para que el título quepa bajo el
  /// dibujo, y la plataforma IA más compacta.
  static const disenoPortada = <Carpeta, Rect>{
    Carpeta.perfil: Rect.fromLTRB(44, 60, 364, 442),
    Carpeta.informes: Rect.fromLTRB(409, 60, 729, 442),
    Carpeta.suplementacion: Rect.fromLTRB(40, 500, 226, 876),
    Carpeta.dietaActual: Rect.fromLTRB(246, 464, 527, 934),
    Carpeta.misDietas: Rect.fromLTRB(547, 500, 733, 876),
    // LISTA DE LA COMPRA y EVOLUCIÓN: más estrechas (más cuadradas) y algo
    // más abajo, a petición del usuario.
    Carpeta.compra: Rect.fromLTRB(61, 968, 343, 1320),
    Carpeta.evolucion: Rect.fromLTRB(430, 968, 712, 1320),
  };

  /// Plataforma IA en ese lienzo (misma proporción que su recorte).
  static const plataformaPortada = Rect.fromLTRB(309, 1326, 464, 1390);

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
  static const izquierda = [
    Carpeta.perfil,
    Carpeta.suplementacion,
    Carpeta.compra,
  ];
  static const derecha = [
    Carpeta.informes,
    Carpeta.misDietas,
    Carpeta.evolucion,
  ];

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
    final anchoUtil = w - izquierdaSegura - derechaSegura;
    // En vertical: PERFIL e INFORMES arriba y tres columnas debajo. En
    // horizontal (móvil o tableta): tres columnas a todo el ancho, para que
    // las carpetas aprovechen la pantalla y se vean grandes.
    final vertical = h > w;
    return vertical
        ? _vertical(w, h, arriba, abajo, izquierdaSegura, anchoUtil)
        : _horizontal(w, h, arriba, abajo, izquierdaSegura, anchoUtil);
  }

  static double _c(double v, double a, double b) => v.clamp(a, b).toDouble();

  /// Proporción de la marca sin el lema (hojas, NUTRIAPP y pulso con «IA»).
  static const proporcionMarca = 118 / 300;

  static DistribucionPortada _vertical(
    double w,
    double h,
    double arriba,
    double abajo,
    double x0,
    double anchoUtil,
  ) {
    final m = _c(anchoUtil * 0.03, 8, 40);
    // Separación única entre todas las carpetas (horizontal y vertical).
    final g = _c(anchoUtil * 0.04, 12, 36);
    final util = h - arriba - abajo;
    final boton = _c(math.min(anchoUtil, util) * 0.12, 48, 72);
    const estadoAlto = 30.0;
    final xc = x0 + anchoUtil / 2;
    final yBotones = arriba + math.min(util * 0.012, 10);

    // Marca compacta como en el diseño (≈ 38 % del ancho, ≈ 15 % del alto),
    // entre los pulsadores; el lema va en su propia línea, legible.
    final mb = _c(anchoUtil * 0.035, 8, 40); // = margenBotones
    final entre = anchoUtil - 2 * (mb + 2.18 * boton + 6);
    final marcaMax = math.min(
      math.min(anchoUtil * 0.46, 430.0),
      util * 0.15 / proporcionMarca,
    );

    ({double logoAncho, Rect logo, Rect lema, double tamLema, double fin})
        cabecera(double ancho) {
      final alto = ancho * proporcionMarca;
      // Si la marca es más ancha que el hueco entre pulsadores, baja hasta
      // que la palabra NUTRIAPP queda bajo ellos (las hojas, estrechas,
      // siguen entre los pulsadores).
      final top = ancho <= entre ? arriba + 2 : yBotones + boton - alto * 0.29;
      final logo = Rect.fromCenter(
        center: Offset(xc, top + alto / 2),
        width: ancho,
        height: alto,
      );
      final tam = _c(ancho * 0.052, 11, 17);
      final fila = math.max(yBotones + boton, logo.bottom);
      final lema = Rect.fromCenter(
        center: Offset(xc, fila + 2 + tam * 0.72),
        width: math.min(anchoUtil - 2 * m, math.max(ancho, tam * 22)),
        height: tam * 1.45,
      );
      return (
        logoAncho: ancho,
        logo: logo,
        lema: lema,
        tamLema: tam,
        fin: lema.bottom + g * 0.5,
      );
    }

    final cab = cabecera(math.max(60.0, math.min(entre, marcaMax)));

    // Composición por filas con las PROPORCIONES del diseño de referencia
    // (lienzo 704 × 1520):
    // - fila superior: PERFIL NUTRICIONAL e INFORMES CLÍNICOS PERSONALES
    //   (26 % del alto útil);
    // - fila central: SUPLEMENTACIÓN · DIETA ACTUAL · MIS DIETAS (30 %); las
    //   laterales miden el 82 % de DIETA ACTUAL y se alinean abajo con ella,
    //   así DIETA ACTUAL sobresale por arriba (más alta y elevada);
    // - fila inferior: LISTA DE LA COMPRA y EVOLUCIÓN Y PROGRESO (28 %);
    // - debajo, la ÚNICA plataforma de IA.
    ({double disponible, double cw}) espacio(double fin) {
      final disponible = h - abajo - fin - estadoAlto - g * 1.6;
      return (
        disponible: disponible,
        cw: math.min(anchoUtil - 2 * m, disponible * 0.85),
      );
    }

    // La marca ya no crece en pantallas altas: ese alto es para las carpetas.
    final esp = espacio(cab.fin);
    final disp = esp.disponible;
    // Composición EXACTA del diseño del usuario (lienzo 768 × 1376, imagen
    // de las carpetas vacías): cada carpeta y la plataforma IA en su sitio,
    // escaladas al espacio disponible. Si la pantalla no tiene la proporción
    // del diseño se ensancha hasta 1,6 veces (los marcos no se deforman: solo
    // se estira su franja central).
    const x0d = 40.0, x1d = 733.0, y0d = 60.0, y1d = 1390.0;
    const xcd = (x0d + x1d) / 2;
    final a = esp.cw / (x1d - x0d), b = disp / (y1d - y0d);
    final s0 = math.min(a, b);
    final sx = math.min(a, s0 * 1.6);
    // La plataforma IA es un pulsador: nunca menos de 50 de alto (pauta de
    // accesibilidad de 48); si hace falta, las carpetas ceden ese espacio.
    const altoPlat = 1390.0 - 1326.0, minPlat = 50.0;
    var sy = math.min(b, s0 * 1.6);
    if (altoPlat * sy < minPlat) {
      sy = math.min(sy, (disp - minPlat) / (y1d - y0d - altoPlat));
    }
    final sobra =
        disp - ((y1d - y0d - altoPlat) * sy + math.max(altoPlat * sy, minPlat));
    final y1 = cab.fin + g * 0.3 + sobra * 0.5;
    Rect mapa(Rect r) => Rect.fromLTRB(
          xc + (r.left - xcd) * sx,
          y1 + (r.top - y0d) * sy,
          xc + (r.right - xcd) * sx,
          y1 + (r.bottom - y0d) * sy,
        );
    final carpetas = {
      for (final e in disenoPortada.entries) e.key: mapa(e.value),
    };
    final plat = mapa(plataformaPortada);
    final hPlat = math.max(plat.height, minPlat);
    final holograma = Rect.fromCenter(
      center: Offset(plat.center.dx, plat.top + hPlat / 2),
      width: math.max(plat.width, hPlat * 2.3),
      height: hPlat,
    );
    final cw = (x1d - x0d) * sx;
    final fin = holograma.bottom;
    final estado = Rect.fromLTWH(
      xc - cw * 0.45,
      fin + g * 0.6,
      cw * 0.9,
      estadoAlto,
    );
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
    );
  }

  static DistribucionPortada _horizontal(
    double w,
    double h,
    double arriba,
    double abajo,
    double x0,
    double anchoUtil,
  ) {
    final util = h - arriba - abajo;
    final m = _c(anchoUtil * 0.025, 10, 48);
    final cabeceraAlto = _c(util * 0.21, 52, 170);
    // Separación amplia, salvo que impida carpetas de al menos 54 dp de alto
    // (móviles en horizontal).
    final g = math.max(
      6.0,
      math.min(
        _c(util * 0.036, 9, 30),
        (util - cabeceraAlto - 28 - 3 * 54.5) / 3,
      ),
    );
    final boton = _c(cabeceraAlto * 0.62, 48, 64);
    const estadoAlto = 28.0;

    final disponible = util - cabeceraAlto - estadoAlto - g;
    var hs = (disponible - 2 * g) / 3;
    hs = math.max(hs, 54);
    final columna = 3 * hs + 2 * g;
    // Laterales lo más cuadradas posible (ancho ≤ 1,6 × alto); DIETA ACTUAL
    // se queda con el ancho restante.
    final lado = math.min(
      (anchoUtil - 2 * m - anchoUtil * 0.30 - 2 * g) / 2,
      hs * 1.6,
    );
    // DIETA ACTUAL con la proporción de su carpeta del diseño (ancho ≤ 1,2 ×
    // alto): el marco exacto apenas se estira.
    final centro = math.min(
      anchoUtil - 2 * m - 2 * lado - 2 * g,
      columna * 0.66 * 1.2,
    );
    final total = 2 * lado + centro + 2 * g;
    final xc = x0 + anchoUtil / 2;
    final izq = xc - total / 2;
    final der = xc + total / 2;
    final y1 = arriba + cabeceraAlto;
    // Todas las carpetas comparten la misma forma vectorial y llenan su celda.
    final dietaAlto = columna * 0.66;
    final carpetas = <Carpeta, Rect>{
      for (var i = 0; i < 3; i++)
        izquierda[i]: Rect.fromLTWH(izq, y1 + i * (hs + g), lado, hs),
      for (var i = 0; i < 3; i++)
        derecha[i]: Rect.fromLTWH(der - lado, y1 + i * (hs + g), lado, hs),
      Carpeta.dietaActual: Rect.fromLTWH(
        xc - centro / 2,
        y1,
        centro,
        dietaAlto,
      ),
    };
    final holograma = Rect.fromLTRB(
      xc - centro / 2,
      y1 + dietaAlto + g * 0.3,
      xc + centro / 2,
      y1 + columna,
    );
    final fin = y1 + columna;
    final estado = Rect.fromLTWH(
      xc - centro,
      fin + g * 0.4,
      centro * 2,
      estadoAlto,
    );
    // Marca centrada con el lema debajo (la imagen de la marca incluye el
    // lema), del mayor tamaño que cabe en la cabecera entre los pulsadores.
    final tamLema = _c(cabeceraAlto * 0.19, 11, 15);
    final libre = anchoUtil - 2 * (m + 2.18 * boton + 10);
    final logoAncho = math.max(
      100.0,
      math.min(libre, (cabeceraAlto - tamLema * 1.6 - 4) / proporcionMarca),
    );
    final logoAlto = logoAncho * proporcionMarca;
    final logo = Rect.fromLTWH(
      xc - logoAncho / 2,
      arriba + 2,
      logoAncho,
      logoAlto,
    );
    final lema = Rect.fromCenter(
      center: Offset(xc, logo.bottom + 2 + tamLema * 0.72),
      width: math.min(libre, tamLema * 21.5),
      height: tamLema * 1.45,
    );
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

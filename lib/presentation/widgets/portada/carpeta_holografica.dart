import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../tema/carpetas.dart';

/// Colores de cristal y neón de cada carpeta, medidos sobre el diseño de
/// referencia (bordes del panel, fuera de la ilustración): arriba el tono
/// vivo, en el centro el profundo. EVOLUCIÓN ocupa el hueco del escáner del
/// diseño y lleva su turquesa.
class ColoresCarpeta {
  const ColoresCarpeta(this.neon, this.arriba, this.abajo);
  final Color neon;
  final Color arriba;
  final Color abajo;

  static ColoresCarpeta de(Carpeta c) => switch (c) {
        // Colores del diseño de referencia del usuario.
        Carpeta.perfil => const ColoresCarpeta(
            Color(0xFF3FC9FF),
            Color(0xFF1E78E0),
            Color(0xFF0B3478),
          ),
        Carpeta.informes => const ColoresCarpeta(
            Color(0xFFE066FF),
            Color(0xFF9B30F0),
            Color(0xFF45108A),
          ),
        Carpeta.suplementacion => const ColoresCarpeta(
            Color(0xFFFFB238),
            Color(0xFFFF8A1C),
            Color(0xFFA0420A),
          ),
        Carpeta.dietaActual => const ColoresCarpeta(
            Color(0xFFA8FF3C),
            Color(0xFF4FD11F),
            Color(0xFF145A18),
          ),
        Carpeta.misDietas => const ColoresCarpeta(
            Color(0xFFFF5FD0),
            Color(0xFFE8209A),
            Color(0xFF7A0A4C),
          ),
        Carpeta.compra => const ColoresCarpeta(
            Color(0xFF4FB4FF),
            Color(0xFF1E6FE6),
            Color(0xFF0A2F86),
          ),
        Carpeta.evolucion => const ColoresCarpeta(
            Color(0xFF3CF0C8),
            Color(0xFF13B894),
            Color(0xFF075A55),
          ),
        Carpeta.inicio => const ColoresCarpeta(
            Color(0xFF3FE0FF),
            Color(0xFF1C74D8),
            Color(0xFF062C66),
          ),
      };
}

/// Pieza EXACTA de las imágenes del usuario para una carpeta:
/// - el marco (carpeta vacía con sus enredaderas y adornos) recortado de
///   herramientas/referencia/carpetas_vacias.jpg, ampliado y sin fondo
///   (`assets/portada/carpeta_<c>.webp`);
/// - la ilustración recortada de ilustraciones_sueltas.jpg
///   (`assets/portada/ilu_<c>.webp`).
class PiezaCarpeta {
  const PiezaCarpeta(this.cuerpo, this.cara, this.referencia);

  /// Fracciones del marco que ocupa el cuerpo de la carpeta (de la pestaña
  /// a la base); lo que queda fuera son adornos que sobresalen.
  final Rect cuerpo;

  /// Cara de cristal (bajo la pestaña, dentro del neón), en fracciones del
  /// cuerpo.
  final Rect cara;

  /// Cuerpo en píxeles del lienzo de referencia (768 × 1376): fija la
  /// composición vertical de la portada.
  final Rect referencia;

  static const _piezas = <Carpeta, PiezaCarpeta>{
    Carpeta.perfil: PiezaCarpeta(
      Rect.fromLTRB(0.0632, 0.0596, 0.9828, 0.9621),
      Rect.fromLTRB(0.0250, 0.1021, 0.9781, 0.9790),
      Rect.fromLTRB(44, 62, 364, 395),
    ),
    Carpeta.informes: PiezaCarpeta(
      Rect.fromLTRB(0.0554, 0.0643, 0.8997, 0.9625),
      Rect.fromLTRB(0.0219, 0.1015, 0.9812, 0.9791),
      Rect.fromLTRB(407, 60, 727, 395),
    ),
    Carpeta.suplementacion: PiezaCarpeta(
      Rect.fromLTRB(0.1838, 0.1344, 0.9658, 0.9274),
      Rect.fromLTRB(0.0273, 0.0610, 0.9781, 0.9831),
      Rect.fromLTRB(43, 510, 226, 805),
    ),
    Carpeta.dietaActual: PiezaCarpeta(
      Rect.fromLTRB(0.0500, 0.0202, 0.9400, 0.9507),
      Rect.fromLTRB(0.0262, 0.0361, 0.9438, 0.9759),
      Rect.fromLTRB(253, 437, 520, 852),
    ),
    Carpeta.misDietas: PiezaCarpeta(
      Rect.fromLTRB(0.0284, 0.0289, 0.9100, 0.9743),
      Rect.fromLTRB(0.0269, 0.0578, 0.9785, 0.9830),
      Rect.fromLTRB(542, 511, 728, 805),
    ),
    Carpeta.compra: PiezaCarpeta(
      Rect.fromLTRB(0.0688, 0.0361, 0.9750, 0.9307),
      Rect.fromLTRB(0.0172, 0.0707, 0.9862, 0.9832),
      Rect.fromLTRB(42, 885, 332, 1182),
    ),
    Carpeta.evolucion: PiezaCarpeta(
      Rect.fromLTRB(0.0512, 0.0393, 0.9337, 0.9396),
      Rect.fromLTRB(0.0171, 0.0671, 0.9863, 0.9832),
      Rect.fromLTRB(438, 884, 731, 1182),
    ),
  };

  static PiezaCarpeta de(Carpeta c) => _piezas[c] ?? _piezas[Carpeta.perfil]!;

  /// Plataforma IA en el lienzo de referencia (recorte de plataforma_ia.webp).
  static const plataformaReferencia = Rect.fromLTRB(185, 1193, 583, 1366);

  /// Fracción de cada lado que se conserva sin estirar (esquinas, pestaña y
  /// curvas): si la caja no tiene la proporción exacta de la carpeta, solo
  /// se estira la franja central y el marco nunca se deforma.
  static const fijo = 0.30;

  /// Lleva una coordenada [u] del cuerpo (0..[largo], misma unidad que
  /// [largo]) a la caja de destino de tamaño [destino] con escala [k].
  static double mapear(double u, double largo, double destino, double k) {
    final a = largo * fijo, b = largo * (1 - fijo);
    if (u <= a) return u * k;
    if (u >= b) return destino - (largo - u) * k;
    final da = a * k, db = destino - (largo - b) * k;
    return da + (u - a) / (b - a) * (db - da);
  }
}

/// Carpeta de la portada a modo de pulsador: el marco EXACTO del diseño del
/// usuario (cristal, neón, enredaderas), su ilustración encima y el rótulo
/// como texto. Al pulsarla se hunde; con el puntero o el foco se eleva.
class CarpetaHolografica extends StatefulWidget {
  const CarpetaHolografica({
    super.key,
    required this.carpeta,
    required this.alPulsar,
    required this.texto,
    required this.tamRotulo,
    this.pestanaIzquierda = false,
    this.unidad,
    this.alMantener,
    this.resumen,
    this.hud = const [],
  });

  /// Paneles de datos del diseño (PERFIL: IMC y masa magra REALES del perfil;
  /// vacío si aún no hay datos: nunca se inventan cifras).
  final List<(String, String, double)> hud;

  /// Pulsación larga: vista rápida de la sección.
  final VoidCallback? alMantener;

  /// Resumen rápido que se muestra en la vista interactiva (null = oculto).
  final String? resumen;

  /// Se conservan por compatibilidad: el marco del diseño ya trae su pestaña.
  final double? unidad;
  final bool pestanaIzquierda;

  final Carpeta carpeta;
  final VoidCallback alPulsar;

  /// Rótulo (con sus saltos de línea) y tamaño de letra.
  final String texto;
  final double tamRotulo;

  /// Escena a sangre (barra inferior, cabeceras y vista rápida).
  static String imagenDe(Carpeta c) => 'assets/portada/esc_${c.name}.jpg';

  /// Marco exacto de la carpeta (imagen 1 del usuario).
  static String marcoDe(Carpeta c) => 'assets/portada/carpeta_${c.name}.webp';

  /// Ilustración exacta (imagen 2 del usuario).
  static String ilustracionDe(Carpeta c) => 'assets/portada/ilu_${c.name}.webp';

  /// Estilo único de los rótulos de la portada.
  static TextStyle estiloRotulo(double tam, {bool cursiva = false}) =>
      TextStyle(
        fontFamily: 'Montserrat',
        fontWeight: FontWeight.w700,
        fontStyle: cursiva ? FontStyle.italic : FontStyle.normal,
        fontSize: tam,
        height: 1.02,
        letterSpacing: 0.3,
      );

  /// Cara de cristal de la carpeta [c] dibujada en una caja de tamaño [s]
  /// (con el mismo mapeo sin deformación que el marco).
  static Rect caraDe(Size s, Carpeta c) {
    final p = PiezaCarpeta.de(c);
    final bw = p.referencia.width, bh = p.referencia.height;
    final k = math.min(s.width / bw, s.height / bh);
    return Rect.fromLTRB(
      PiezaCarpeta.mapear(p.cara.left * bw, bw, s.width, k),
      PiezaCarpeta.mapear(p.cara.top * bh, bh, s.height, k),
      PiezaCarpeta.mapear(p.cara.right * bw, bw, s.width, k),
      PiezaCarpeta.mapear(p.cara.bottom * bh, bh, s.height, k),
    );
  }

  /// Mayor tamaño de letra con el que [texto] cabe en la zona de título.
  static double tamanoQueCabe(
    String texto,
    Size s, {
    bool pestanaIzquierda = false,
    bool cursiva = false,
    double? unidad,
    Carpeta carpeta = Carpeta.perfil,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: estiloRotulo(100, cursiva: cursiva),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final cara = caraDe(s, carpeta);
    final porAncho = cara.width *
        (compresionDe(texto) < 1 ? 0.985 : 0.96) /
        (tp.width * compresionDe(texto) / 100);
    final porAlto = cara.height * fraccionDe(texto) / (tp.height / 100);
    tp.dispose();
    return math.min(porAncho, porAlto);
  }

  /// Tamaño común para todas las carpetas, entre 9 y 34.
  static double tamanoComun(Map<Carpeta, (String, Size, bool)> carpetas) {
    var t = 30.0;
    for (final e in carpetas.entries) {
      t = math.min(t, tamanoQueCabe(e.value.$1, e.value.$2, carpeta: e.key));
    }
    return t.clamp(9.0, 34.0);
  }

  @override
  State<CarpetaHolografica> createState() => _EstadoCarpeta();

  /// Colocación de la ilustración y del rótulo dentro de la cara de cristal:
  /// la ilustración, ENTERA, ocupa toda la cara (sin sobresalir de la
  /// carpeta) pegada al lado contrario del título; la franja del título
  /// (abajo; arriba en LISTA DE LA COMPRA y EVOLUCIÓN) va superpuesta.
  static ({Rect ilustracion, Rect rotulo, Rect cara, Rect zona, double radio})
      colocacion(
    Size s,
    Carpeta carpeta,
    String texto,
    double tamRotulo, {
    bool pestanaIzquierda = false,
    double? unidad,
  }) {
    final cara = caraDe(s, carpeta);
    final tp = TextPainter(
      text: TextSpan(text: texto, style: estiloRotulo(tamRotulo)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final m = math.max(2.0, cara.shortestSide * 0.025);
    final zona = math.min(
      tp.height + m * 1.6,
      cara.height * (fraccionDe(texto) + 0.06),
    );
    tp.dispose();
    final arriba = tituloArriba(carpeta);
    // (El título estrechado de SUPLEMENTACIÓN usa todo el ancho de la cara.)
    final mx = compresionDe(texto) < 1 ? 1.0 : m;
    final rotulo = arriba
        ? Rect.fromLTRB(
            cara.left + mx,
            cara.top + m * 0.6,
            cara.right - mx,
            cara.top + zona,
          )
        : Rect.fromLTRB(
            cara.left + mx,
            cara.bottom - zona,
            cara.right - mx,
            cara.bottom - m * 0.6,
          );
    // Zona del dibujo:
    // - título ABAJO: todo el fondo por encima del título (sin pisarlo);
    // - título ARRIBA (COMPRA, EVOLUCIÓN): la cara entera; el título queda
    //   sobre el sombreado de la parte alta del dibujo.
    // EVOLUCIÓN: el dibujo empieza justo bajo el título (nunca lo tapa).
    // Zona del dibujo: toda la cara salvo la franja del título (debajo del
    // título si va arriba, encima si va abajo). El dibujo nunca la pisa.
    final zonaDibujo = arriba
        ? Rect.fromLTRB(
            cara.left + m * 0.5,
            rotulo.bottom,
            cara.right - m * 0.5,
            cara.bottom - m * 0.5,
          )
        : Rect.fromLTRB(
            cara.left + m * 0.5,
            cara.top + m * 0.5,
            cara.right - m * 0.5,
            rotulo.top - m * 0.4,
          );
    // Con el título arriba el dibujo se dimensiona para el hueco que va de
    // la mitad del título al fondo: solo su parte alta queda bajo el título
    // sombreado y el motivo principal se ve entero.
    final medida = arriba
        ? Rect.fromLTRB(cara.left, rotulo.center.dy, cara.right, cara.bottom)
        : zonaDibujo;
    final tam = tamanoIlustracionExacta[carpeta] ?? const Size(1, 1);
    // El dibujo CUBRE su zona (sin deformarse); para no perder sus motivos,
    // recorta como mucho un 23 % del ancho. Lo que pase del alto se recorta.
    final porAncho = medida.width / tam.width;
    // Y para que el motivo se vea completo, como mucho sobra un 12 % del alto.
    // INFORMES y DIETA ACTUAL se amplían más (hasta casi el título).
    final topeLateral = switch (carpeta) {
      Carpeta.informes => 1.50,
      Carpeta.dietaActual => 1.80,
      _ => 1.30,
    };
    // DIETA ACTUAL llega casi al título: su parte baja (solo trazos tenues
    // del circuito) puede quedar recortada.
    final topeAlto = carpeta == Carpeta.dietaActual ? 1.25 : 1.12;
    final esc = math.min(
      math.min(
        math.max(
          porAncho,
          medida.height *
              (carpeta == Carpeta.dietaActual ? 1.2 : 1) /
              tam.height,
        ),
        porAncho * topeLateral,
      ),
      medida.height * topeAlto / tam.height,
    );
    final w = tam.width * esc, h = tam.height * esc;
    final x = medida.center.dx - w / 2;
    // Título abajo: pegado arriba (cabezas y motivos altos visibles).
    // Título arriba: pegado abajo (el motivo, bajo el título).
    // Si no llega a cubrir el alto, se centra en la zona.
    // EVOLUCIÓN: el dibujo baja hasta el fondo de la carpeta.
    final y = carpeta == Carpeta.evolucion
        ? medida.bottom - h
        : (h <= medida.height || arriba
            ? medida.center.dy - h / 2
            : medida.top);
    var ilustracion = Rect.fromLTWH(x, y, w, h);
    var zonaFinal = zonaDibujo;
    final objetivo = cajaDisenoUsuario[carpeta];
    if (carpeta == Carpeta.perfil) {
      // Como su diseño individual: el dibujo llena la cara entera (cabeza
      // arriba, pies bajo el título sombreado) y su hélice de ADN cae sobre la
      // del marco, de modo que se ve una sola.
      ilustracion = _perfilSobreAdn(s, tam, cara);
      zonaFinal = cara;
    } else if (objetivo != null) {
      // Mismo tamaño y sitio que en el diseño individual de la carpeta (caja
      // medida en la imagen del usuario, en fracciones de la cara): el dibujo
      // entero, lo más grande que cabe en esa caja; el título va encima con
      // su sombreado, como en el diseño.
      final t = Rect.fromLTRB(
        cara.left + cara.width * objetivo.left,
        cara.top + cara.height * objetivo.top,
        cara.left + cara.width * objetivo.right,
        cara.top + cara.height * objetivo.bottom,
      );
      // Manda el ANCHO del diseño (nuestras caras son algo más bajas que las
      // de sus imágenes); el alto solo limita para que el dibujo quepa entero
      // en la cara. Se ancla al lado contrario al título y, si hace falta, el
      // título queda sobre el borde del dibujo con su sombreado (como en el
      // diseño).
      // EVOLUCIÓN (como su diseño): el dibujo empieza justo bajo el título
      // (cabeza del corredor y punta de la flecha visibles) y nunca lo pisa.
      final bajoTitulo = carpeta == Carpeta.evolucion;
      final altoMax = bajoTitulo
          ? cara.bottom - rotulo.bottom - cara.height * 0.015
          : cara.height * 0.98;
      final e = math.min(t.width / tam.width, altoMax / tam.height);
      final w = tam.width * e, h = tam.height * e;
      final y0 = bajoTitulo ? rotulo.bottom : (arriba ? t.bottom - h : t.top);
      final y = y0.clamp(
        cara.top + cara.height * 0.01,
        math.max(
          cara.top + cara.height * 0.01,
          cara.bottom - h - cara.height * 0.01,
        ),
      );
      ilustracion = Rect.fromLTWH(t.center.dx - w / 2, y.toDouble(), w, h);
      zonaFinal = cara;
    } else {
      // Diseño COMPLETO (sin recortes): lo más grande que cabe entero en su
      // zona, centrado.
      final e = math.min(
        zonaDibujo.width / tam.width,
        zonaDibujo.height / tam.height,
      );
      ilustracion = Rect.fromCenter(
        center: zonaDibujo.center,
        width: tam.width * e,
        height: tam.height * e,
      );
    }
    return (
      ilustracion: ilustracion,
      rotulo: rotulo,
      cara: cara,
      zona: zonaFinal,
      radio: cara.shortestSide * 0.1,
    );
  }

  /// Caja que ocupa el dibujo en el diseño individual de cada carpeta que
  /// envió el usuario, en fracciones de la cara de cristal (medida sobre sus
  /// imágenes: del primer al último motivo, sin el título).
  static const cajaDisenoUsuario = <Carpeta, Rect>{
    Carpeta.evolucion: Rect.fromLTRB(0.02, 0.20, 0.98, 0.97),
    Carpeta.compra: Rect.fromLTRB(0.05, 0.17, 0.97, 0.93),
    Carpeta.informes: Rect.fromLTRB(0.06, 0.04, 0.96, 0.74),
    // SUPLEMENTACIÓN: en su diseño el blíster y el bote llenan el ancho; las
    // hojas y cápsulas sueltas de los lados del dibujo quedan fuera del cristal.
    Carpeta.suplementacion: Rect.fromLTRB(-0.12, 0.08, 1.12, 0.86),
  };

  /// Tamaño en píxeles de cada ilustración exacta (`ilu_<c>.webp`).
  static const tamanoIlustracionExacta = <Carpeta, Size>{
    Carpeta.perfil: Size(885, 955),
    Carpeta.informes: Size(840, 674),
    Carpeta.suplementacion: Size(667, 671),
    Carpeta.dietaActual: Size(733, 658),
    Carpeta.misDietas: Size(591, 628),
    Carpeta.compra: Size(823, 825),
    Carpeta.evolucion: Size(786, 680),
  };

  /// PERFIL: el dibujo rellena toda la cara, con su hélice de ADN centrada
  /// sobre la del marco y la cabeza entera.
  /// Hélice del marco, en fracciones del cuerpo: x 0,069–0,228, y 0,204–0,790
  /// (medida en carpetas_vacias.jpg). En ilu_perfil.webp: hélice x 0,085–0,254
  /// y 0,149–0,777; cabeza desde y 0,03; borde derecho del escáner x 0,98.
  static Rect _perfilSobreAdn(Size s, Size tam, Rect cara) {
    final p = PiezaCarpeta.de(Carpeta.perfil);
    final bw = p.referencia.width, bh = p.referencia.height;
    final k = math.min(s.width / bw, s.height / bh);
    double mx(double f) => PiezaCarpeta.mapear(f * bw, bw, s.width, k);
    double my(double f) => PiezaCarpeta.mapear(f * bh, bh, s.height, k);
    final adnArriba = my(0.204), adnAbajo = my(0.790);
    final cx = (mx(0.069) + mx(0.228)) / 2;
    const fx = (0.085 + 0.254) / 2;
    final asp = tam.width / tam.height;
    // El dibujo RELLENA todo el fondo de la cara (a lo ancho y a lo alto), al
    // menos tan grande como para que las dos hélices coincidan.
    final h = math.max(
      (adnAbajo - adnArriba) / (0.777 - 0.149),
      math.max(cara.width / asp, cara.height * 1.04),
    );
    final w = h * asp;
    // Su hélice centrada sobre la del marco, sin dejar huecos a los lados…
    // (min/max en vez de clamp: con w ≈ ancho de la cara los límites pueden
    // cruzarse por redondeo y clamp lanzaría un error).
    final x = math.max(cara.right - w, math.min(cx - fx * w, cara.left));
    // …y la cabeza entera arriba (empieza en y 0,03 del dibujo).
    final y = cara.top - h * 0.02;
    return Rect.fromLTWH(x, y, w, h);
  }

  /// SUPLEMENTACIÓN: una sola palabra larga en una carpeta estrecha; se
  /// estrecha un poco la letra para que el título se vea más grande.
  static double compresionDe(String texto) =>
      texto.trim() == 'SUPLEMENTACIÓN' ? 0.76 : 1.0;

  static bool tituloArriba(Carpeta c) =>
      c == Carpeta.compra || c == Carpeta.evolucion;

  /// Fracción de la cara reservada al título.
  static const fraccionTitulo = 0.22;

  /// Los títulos de tres líneas (INFORMES CLÍNICOS PERSONALES) tienen más
  /// alto, como en su diseño, para verse grandes.
  static double fraccionDe(String texto) =>
      '\n'.allMatches(texto).length >= 2 ? 0.32 : fraccionTitulo;
}

class _EstadoCarpeta extends State<CarpetaHolografica> {
  bool _pulsada = false;
  bool _encima = false;
  bool _foco = false;

  void _pulsar(bool v) {
    if (_pulsada != v) setState(() => _pulsada = v);
  }

  bool get _realzada => _encima || _foco;

  @override
  Widget build(BuildContext context) {
    final w0 = widget;
    final c = w0.carpeta;
    final col = ColoresCarpeta.de(c);
    return LayoutBuilder(
      builder: (context, r) {
        final s = Size(r.maxWidth, r.maxHeight);
        final sitio = CarpetaHolografica.colocacion(
          s,
          c,
          w0.texto,
          w0.tamRotulo,
        );
        final prof = math.min(s.width, s.height) * 0.035;
        // RepaintBoundary: cada carpeta (marco, sombra difuminada, dibujo) se
        // pinta aparte; al pulsar o resaltar una no se repintan las demás.
        return RepaintBoundary(
          child: Semantics(
            button: true,
            label: c.titulo,
            onTap: w0.alPulsar,
            excludeSemantics: true,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _pulsada ? 1 : (_realzada ? -0.4 : 0)),
              duration: Duration(milliseconds: _pulsada ? 90 : 180),
              curve: Curves.easeOut,
              builder: (context, hundido, _) {
                final realce = (-hundido / 0.4).clamp(0.0, 1.0);
                return Transform.translate(
                  offset: Offset(0, prof * hundido),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Marco exacto del diseño (sobresalen enredaderas y adornos).
                      Positioned.fill(
                        child: IgnorePointer(
                          child: _Marco(
                            asset: CarpetaHolografica.marcoDe(c),
                            pieza: PiezaCarpeta.de(c),
                            realce: realce,
                          ),
                        ),
                      ),
                      // Ilustración exacta AJUSTADA a la cara de cristal (como en el
                      // diseño del usuario): llena el ancho de la carpeta, pegada al
                      // lado contrario al título y recortada por la propia cara, de
                      // modo que nunca sobresale; el título va encima.
                      Positioned.fromRect(
                        rect: sitio.cara,
                        child: IgnorePointer(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(sitio.radio),
                            child: Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                // Dibujo recortado a su zona (con el título abajo, nunca
                                // pasa por debajo del título).
                                Positioned.fromRect(
                                  rect: sitio.zona.shift(-sitio.cara.topLeft),
                                  child: ShaderMask(
                                    // Borde inferior fundido (sin corte seco junto al título).
                                    blendMode: BlendMode.dstIn,
                                    shaderCallback: (r) => const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.white,
                                        Colors.white,
                                        Colors.transparent,
                                      ],
                                      stops: [0, 1, 1],
                                    ).createShader(r),
                                    child: ClipRect(
                                      child: Stack(
                                        clipBehavior: Clip.hardEdge,
                                        children: [
                                          // Sombra proyectada del dibujo: relieve 3D sobre el cristal.
                                          Positioned.fromRect(
                                            rect: sitio.ilustracion
                                                .shift(-sitio.zona.topLeft)
                                                .shift(
                                                  Offset(
                                                    0,
                                                    sitio.ilustracion.height *
                                                        (0.025 + 0.02 * realce),
                                                  ),
                                                ),
                                            child: ImageFiltered(
                                              imageFilter: ui.ImageFilter.blur(
                                                sigmaX: sitio.ilustracion
                                                        .shortestSide *
                                                    0.022,
                                                sigmaY: sitio.ilustracion
                                                        .shortestSide *
                                                    0.022,
                                              ),
                                              child: Image.asset(
                                                CarpetaHolografica
                                                    .ilustracionDe(
                                                  c,
                                                ),
                                                cacheWidth: 512,
                                                fit: BoxFit.fill,
                                                color: Colors.black.withValues(
                                                  alpha: 0.55,
                                                ),
                                                colorBlendMode: BlendMode.srcIn,
                                                excludeFromSemantics: true,
                                                errorBuilder: (
                                                  context,
                                                  error,
                                                  pila,
                                                ) =>
                                                    const SizedBox(),
                                              ),
                                            ),
                                          ),
                                          // Detalles del diseño individual de cada carpeta.
                                          if (c == Carpeta.informes)
                                            Positioned.fill(
                                              child: CustomPaint(
                                                painter: _PintorPulso(
                                                  sitio.cara.size,
                                                ),
                                              ),
                                            ),
                                          Positioned.fromRect(
                                            rect: sitio.ilustracion.shift(
                                              -sitio.zona.topLeft,
                                            ),
                                            child: Transform.scale(
                                              scale: 1 + 0.04 * realce,
                                              child: ColorFiltered(
                                                // EVOLUCIÓN: el holograma translúcido se aviva (más
                                                // opaco y luminoso), como en su diseño.
                                                colorFilter: ColorFilter.matrix(
                                                  c == Carpeta.evolucion
                                                      ? const <double>[
                                                          1.12,
                                                          0,
                                                          0,
                                                          0,
                                                          6,
                                                          0,
                                                          1.12,
                                                          0,
                                                          0,
                                                          6,
                                                          0,
                                                          0,
                                                          1.12,
                                                          0,
                                                          8,
                                                          0,
                                                          0,
                                                          0,
                                                          1.45,
                                                          0,
                                                        ]
                                                      : const <double>[
                                                          1,
                                                          0,
                                                          0,
                                                          0,
                                                          0,
                                                          0,
                                                          1,
                                                          0,
                                                          0,
                                                          0,
                                                          0,
                                                          0,
                                                          1,
                                                          0,
                                                          0,
                                                          0,
                                                          0,
                                                          0,
                                                          1,
                                                          0,
                                                        ],
                                                ),
                                                child: Image.asset(
                                                  CarpetaHolografica
                                                      .ilustracionDe(
                                                    c,
                                                  ),
                                                  cacheWidth: 640,
                                                  fit: BoxFit.fill,
                                                  filterQuality:
                                                      FilterQuality.high,
                                                  excludeFromSemantics: true,
                                                  errorBuilder:
                                                      (context, error, pila) =>
                                                          FittedBox(
                                                    child: Icon(
                                                      c.icono,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (c == Carpeta.misDietas)
                                  const Positioned.fill(
                                    child: CustomPaint(
                                      painter: _PintorDestellos(),
                                    ),
                                  ),
                                // Sombreado suave bajo el título para que se lea (en
                                // EVOLUCIÓN el dibujo ya no pasa por debajo: sin velo).
                                if (c != Carpeta.evolucion)
                                  Positioned.fromRect(
                                    rect: sitio.rotulo
                                        .shift(-sitio.cara.topLeft)
                                        .inflate(sitio.rotulo.height * 0.25),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin:
                                              CarpetaHolografica.tituloArriba(c)
                                                  ? Alignment.topCenter
                                                  : Alignment.bottomCenter,
                                          end:
                                              CarpetaHolografica.tituloArriba(c)
                                                  ? Alignment.bottomCenter
                                                  : Alignment.topCenter,
                                          colors: [
                                            Colors.black.withValues(
                                              alpha: 0.42,
                                            ),
                                            Colors.black.withValues(
                                              alpha: 0.18,
                                            ),
                                            Colors.transparent,
                                          ],
                                          stops: const [0, 0.6, 1],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // PERFIL: paneles de datos (IMC y masa magra) arriba a la derecha.
                      if (w0.hud.isNotEmpty)
                        Positioned(
                          // Como en su diseño: a la derecha, bajo la pestaña.
                          right: sitio.cara.width * 0.07 +
                              (s.width - sitio.cara.right),
                          top: sitio.cara.top + sitio.cara.height * 0.10,
                          width: sitio.cara.width * 0.38,
                          child: IgnorePointer(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (final h in w0.hud)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      bottom: sitio.cara.height * 0.03,
                                    ),
                                    child: _PanelHud(
                                      etiqueta: h.$1,
                                      valor: h.$2,
                                      fraccion: h.$3,
                                      alto: sitio.cara.height * 0.105,
                                      color: col.neon,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      // MIS DIETAS: gorro de cocinero sobre la pestaña.
                      if (c == Carpeta.misDietas)
                        Positioned(
                          left:
                              sitio.cara.left + sitio.cara.shortestSide * 0.04,
                          top: sitio.cara.top - sitio.cara.shortestSide * 0.17,
                          width: sitio.cara.shortestSide * 0.17,
                          height: sitio.cara.shortestSide * 0.15,
                          child: const IgnorePointer(
                            child: CustomPaint(painter: _PintorGorro()),
                          ),
                        ),
                      Positioned.fromRect(
                        rect: sitio.rotulo,
                        child: IgnorePointer(
                          child: Align(
                            alignment: CarpetaHolografica.tituloArriba(c)
                                ? Alignment.topCenter
                                : Alignment.bottomCenter,
                            child: _Rotulo(w0.texto, col, w0.tamRotulo),
                          ),
                        ),
                      ),
                      if (w0.resumen != null)
                        Positioned(
                          left: sitio.cara.left + 4,
                          width: sitio.cara.width - 8,
                          top: sitio.cara.top + 4,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: _Resumen(
                              texto: w0.resumen!,
                              color: col.neon,
                              tam: (w0.tamRotulo * 0.62).clamp(9.0, 13.0),
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            key: Key('portada_${c.name}'),
                            onTap: w0.alPulsar,
                            onTapDown: (_) => _pulsar(true),
                            onTapUp: (_) => _pulsar(false),
                            onTapCancel: () => _pulsar(false),
                            onLongPress: w0.alMantener,
                            onHover: (v) => setState(() => _encima = v),
                            onFocusChange: (v) => setState(() => _foco = v),
                            focusColor: col.neon.withValues(alpha: 0.10),
                            hoverColor: Colors.transparent,
                            customBorder: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                sitio.radio * 2,
                              ),
                            ),
                            splashColor: col.neon.withValues(alpha: 0.22),
                            highlightColor: Colors.transparent,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Marco de la carpeta: la imagen exacta del diseño, colocada de modo que su
/// cuerpo coincide con la caja y los adornos sobresalen; esquinas y pestaña
/// sin deformar (solo se estira la franja central si hace falta).
class _Marco extends StatefulWidget {
  const _Marco({
    required this.asset,
    required this.pieza,
    required this.realce,
  });
  final String asset;
  final PiezaCarpeta pieza;
  final double realce;

  @override
  State<_Marco> createState() => _EstadoMarco();
}

class _EstadoMarco extends State<_Marco> {
  ImageStream? _flujo;
  ui.Image? _imagen;
  late final _oyente = ImageStreamListener((info, _) {
    if (!mounted) {
      info.dispose();
      return;
    }
    setState(() {
      _imagen?.dispose();
      _imagen = info.image;
    });
  }, onError: (error, pila) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolver();
  }

  @override
  void didUpdateWidget(_Marco anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.asset != widget.asset) _resolver();
  }

  void _resolver() {
    // PERF-UI-04: marco decodificado a tamaño de carpeta, no completo.
    final nuevo = ResizeImage(
      AssetImage(widget.asset),
      width: 640,
    ).resolve(createLocalImageConfiguration(context));
    if (nuevo.key == _flujo?.key) return;
    _flujo?.removeListener(_oyente);
    _flujo = nuevo..addListener(_oyente);
  }

  @override
  void dispose() {
    _flujo?.removeListener(_oyente);
    _imagen?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _imagen;
    if (img == null) return const SizedBox.expand();
    return CustomPaint(
      painter: _PintorMarco(img, widget.pieza.cuerpo, widget.realce),
      size: Size.infinite,
    );
  }
}

class _PintorMarco extends CustomPainter {
  _PintorMarco(this.img, this.cuerpo, this.realce);
  final ui.Image img;
  final Rect cuerpo;
  final double realce;

  @override
  void paint(Canvas canvas, Size size) {
    final pw = img.width.toDouble(), ph = img.height.toDouble();
    final bx0 = cuerpo.left * pw,
        by0 = cuerpo.top * ph,
        bx1 = cuerpo.right * pw,
        by1 = cuerpo.bottom * ph;
    final bw = bx1 - bx0, bh = by1 - by0;
    final k = math.min(size.width / bw, size.height / bh);
    const f = PiezaCarpeta.fijo;
    final sx = [0.0, bx0 + bw * f, bx1 - bw * f, pw];
    final sy = [0.0, by0 + bh * f, by1 - bh * f, ph];
    final dx = [
      -bx0 * k,
      bw * f * k,
      size.width - bw * f * k,
      size.width + (pw - bx1) * k,
    ];
    final dy = [
      -by0 * k,
      bh * f * k,
      size.height - bh * f * k,
      size.height + (ph - by1) * k,
    ];
    final p = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = false;
    if (realce > 0) {
      // Realce: el neón brilla un poco más.
      final b = 1 + 0.18 * realce;
      p.colorFilter = ColorFilter.matrix(<double>[
        b,
        0,
        0,
        0,
        0,
        0,
        b,
        0,
        0,
        0,
        0,
        0,
        b,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]);
    }
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        canvas.drawImageRect(
          img,
          Rect.fromLTRB(sx[i], sy[j], sx[i + 1], sy[j + 1]),
          Rect.fromLTRB(dx[i], dy[j], dx[i + 1], dy[j + 1]),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PintorMarco o) =>
      o.img != img || o.cuerpo != cuerpo || o.realce != realce;
}

/// Cara de una carpeta con su ilustración, como en el diseño de referencia:
/// - fondo: la propia ilustración ampliada y desenfocada, teñida con el
///   degradado de cristal del color de la carpeta (así cubre toda la cara
///   sea cual sea su forma);
/// - la ilustración ENTERA y grande, centrada en la zona libre del título
///   (que se solapa un poco con ella);
/// - sombreado suave en el lado del título para que se lea siempre;
/// - reflejo de cristal arriba y filo interior de neón.
class IlustracionCarpeta extends StatelessWidget {
  const IlustracionCarpeta({
    super.key,
    required this.imagen,
    required this.icono,
    required this.radio,
    required this.colores,
    this.tituloArriba = false,
    this.fraccionTitulo = 0.25,
    this.realce = 0,
  });

  /// 0–1: carpeta realzada (puntero encima o foco): la ilustración crece un
  /// poco y sube ligeramente.
  final double realce;

  final String imagen;
  final IconData icono;
  final double radio;
  final ColoresCarpeta colores;

  /// Tamaño en píxeles de cada ilustración (comprobado por la prueba
  /// «imágenes de las carpetas»).
  static const tamanoIlustracion = <String, Size>{
    'assets/portada/esc_perfil.jpg': Size(1152, 1216),
    'assets/portada/esc_informes.jpg': Size(1200, 1224),
    'assets/portada/esc_suplementacion.jpg': Size(656, 1128),
    'assets/portada/esc_dietaActual.jpg': Size(864, 1408),
    'assets/portada/esc_misDietas.jpg': Size(680, 1160),
    'assets/portada/esc_compra.jpg': Size(1168, 1336),
    'assets/portada/esc_evolucion.jpg': Size(1200, 1336),
  };
  final bool tituloArriba;
  final double fraccionTitulo;

  @override
  Widget build(BuildContext context) {
    final sombra = fraccionTitulo + 0.10;
    return LayoutBuilder(
      builder: (context, r) {
        final h = r.maxHeight;
        return ClipRRect(
          borderRadius: BorderRadius.circular(radio),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Fondo de cristal del color de la carpeta.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colores.arriba, colores.abajo],
                  ),
                ),
              ),
              // Escena A SANGRE, como en el diseño de referencia: la ilustración
              // (con su fondo y su zona baja para el título) llena toda la cara de
              // la carpeta. Cada escena se recortó del diseño con la proporción de
              // su carpeta, así el recorte al adaptarla es mínimo y se centra en
              // el motivo.
              Transform.translate(
                offset: Offset(0, -h * 0.012 * realce),
                child: Transform.scale(
                  scale: 1 + 0.04 * realce,
                  child: Image.asset(
                    imagen,
                    cacheWidth: 640,
                    fit: BoxFit.cover,
                    // Si hay que recortar, se recorta sobre todo la franja del título
                    // (fondo liso), nunca la cabeza ni la base del dibujo.
                    alignment: tituloArriba
                        ? const Alignment(0, 0.85)
                        : const Alignment(0, -0.85),
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, pila) =>
                        FittedBox(child: Icon(icono, color: Colors.white)),
                  ),
                ),
              ),
              // Profundidad: viñeta oscura en los bordes (la escena parece estar
              // dentro del cristal) …
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.95,
                    colors: [
                      const Color(0x00000000),
                      const Color(0x00000000),
                      colores.abajo.withValues(alpha: 0.55),
                    ],
                    stops: const [0, 0.62, 1],
                  ),
                ),
              ),
              // Sombreado del título.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: tituloArriba
                        ? Alignment.bottomCenter
                        : Alignment.topCenter,
                    end: tituloArriba
                        ? Alignment.topCenter
                        : Alignment.bottomCenter,
                    colors: const [
                      Color(0x00020A1C),
                      Color(0x59020A1C),
                      Color(0x99020A1C),
                    ],
                    stops: [
                      math.max(0.0, 1 - sombra - 0.08),
                      1 - sombra * 0.5,
                      1,
                    ],
                  ),
                ),
              ),
              // Reflejo de cristal y filo interior de neón.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radio),
                  border: Border.all(
                    color: colores.neon.withValues(alpha: 0.8),
                    width: 1.3,
                  ),
                  // … y reflejo de cristal grueso arriba.
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment(0, -0.45),
                    colors: [Color(0x47FFFFFF), Color(0x00FFFFFF)],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Píldora de resumen rápido (vista interactiva de la portada).
class _Resumen extends StatelessWidget {
  const _Resumen({required this.texto, required this.color, required this.tam});

  final String texto;
  final Color color;
  final double tam;

  @override
  Widget build(BuildContext context) => Container(
        padding:
            EdgeInsets.symmetric(horizontal: tam * 0.7, vertical: tam * 0.35),
        decoration: BoxDecoration(
          color: const Color(0xD9061428),
          borderRadius: BorderRadius.circular(tam),
          border: Border.all(color: color.withValues(alpha: 0.9), width: 1.1),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 8),
          ],
        ),
        child: Text(
          texto,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w700,
            fontSize: tam,
            height: 1.15,
            color: Colors.white,
          ),
        ),
      );
}

/// Rótulo de la carpeta: letra Montserrat gruesa, blanca, con contorno
/// oscuro y brillo del color de la carpeta (como en el diseño).
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto, this.col, this.tam);
  final String texto;
  final ColoresCarpeta col;
  final double tam;

  @override
  Widget build(BuildContext context) {
    final estilo = CarpetaHolografica.estiloRotulo(tam);
    final comp = CarpetaHolografica.compresionDe(texto);
    return MediaQuery.withNoTextScaling(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: _Estrechar(
          factor: comp,
          child: Text(
            texto,
            textAlign: TextAlign.center,
            style: estilo.copyWith(
              color: Colors.white,
              shadows: [
                // Sombra paralela oscura suave (contraste) y un leve halo.
                Shadow(
                  color: const Color(0xCC000814),
                  offset: Offset(0, tam * 0.08),
                  blurRadius: tam * 0.22,
                ),
                Shadow(color: const Color(0x99000814), blurRadius: tam * 0.5),
                Shadow(
                  color: col.neon.withValues(alpha: 0.25),
                  blurRadius: tam * 0.6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Panel de cristal con un dato (estilo HUD del diseño de PERFIL).
class _PanelHud extends StatelessWidget {
  const _PanelHud({
    required this.etiqueta,
    required this.valor,
    required this.fraccion,
    required this.alto,
    required this.color,
  });
  final String etiqueta;
  final String valor;
  final double fraccion;
  final double alto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = alto * 0.46;
    return Container(
      height: alto,
      padding: EdgeInsets.symmetric(
        horizontal: alto * 0.22,
        vertical: alto * 0.10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(alto * 0.22),
        color: const Color(0xFF0A2A4A).withValues(alpha: 0.55),
        border: Border.all(color: color.withValues(alpha: 0.85), width: 1),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: alto * 0.25,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Flexible: el texto se encoge si el panel es muy bajo (sin desbordar).
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '$etiqueta: $valor',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w600,
                  fontSize: t,
                  color: Colors.white,
                  height: 1,
                ),
              ),
            ),
          ),
          SizedBox(height: alto * 0.10),
          ClipRRect(
            borderRadius: BorderRadius.circular(alto),
            child: SizedBox(
              height: alto * 0.10,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: fraccion.clamp(0.0, 1.0),
                    child: ColoredBox(color: color),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Trazos de electrocardiograma rojos con brillo (diseño de INFORMES).
class _PintorPulso extends CustomPainter {
  _PintorPulso(this.cara);
  final Size cara;

  void _pulso(Canvas canvas, Offset o, double w, double h) {
    final p = Path()..moveTo(o.dx, o.dy);
    const pts = <Offset>[
      Offset(0.30, 0),
      Offset(0.38, -0.35),
      Offset(0.44, 0.25),
      Offset(0.52, -1.0),
      Offset(0.60, 0.55),
      Offset(0.66, 0),
      Offset(1.0, 0),
    ];
    for (final q in pts) {
      p.lineTo(o.dx + q.dx * w, o.dy + q.dy * h);
    }
    final brillo = Paint()
      ..color = const Color(0xFFFF3B3B).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.22
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.18);
    final linea = Paint()
      ..color = const Color(0xFFFF6A5A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, h * 0.07)
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(p, brillo);
    canvas.drawPath(p, linea);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * 0.07;
    _pulso(
      canvas,
      Offset(size.width * 0.06, size.height * 0.11),
      size.width * 0.26,
      h,
    );
    _pulso(
      canvas,
      Offset(size.width * 0.58, size.height * 0.07),
      size.width * 0.22,
      h * 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorPulso o) => o.cara != cara;
}

/// Gorro de cocinero de trazo blanco luminoso (diseño de MIS DIETAS).
class _PintorGorro extends CustomPainter {
  const _PintorGorro();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(w * 0.24, h * 0.62)
      ..cubicTo(w * 0.02, h * 0.60, w * 0.02, h * 0.22, w * 0.26, h * 0.28)
      ..cubicTo(w * 0.28, h * 0.02, w * 0.72, h * 0.02, w * 0.74, h * 0.28)
      ..cubicTo(w * 0.98, h * 0.22, w * 0.98, h * 0.60, w * 0.76, h * 0.62)
      ..lineTo(w * 0.74, h * 0.92)
      ..lineTo(w * 0.26, h * 0.92)
      ..close()
      ..moveTo(w * 0.26, h * 0.76)
      ..lineTo(w * 0.74, h * 0.76);
    final brillo = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.09
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.05);
    final linea = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, w * 0.045)
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(p, brillo);
    canvas.drawPath(p, linea);
  }

  @override
  bool shouldRepaint(covariant _PintorGorro o) => false;
}

/// Estrecha horizontalmente un texto por [factor] (mide el texto y lo
/// encaja deformándolo solo a lo ancho).
class _Estrechar extends StatelessWidget {
  const _Estrechar({required this.factor, required this.child});
  final double factor;
  final Text child;

  @override
  Widget build(BuildContext context) {
    if (factor >= 1) return child;
    final tp = TextPainter(
      text: TextSpan(text: child.data, style: child.style),
      textDirection: TextDirection.ltr,
      textAlign: child.textAlign ?? TextAlign.center,
    )..layout();
    final w = tp.width, h = tp.height;
    tp.dispose();
    return SizedBox(
      width: w * factor,
      height: h,
      child: FittedBox(fit: BoxFit.fill, child: child),
    );
  }
}

/// Destellos de cuatro puntas y motas de luz (diseño de MIS DIETAS).
class _PintorDestellos extends CustomPainter {
  const _PintorDestellos();

  void _estrella(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawCircle(
      c,
      r * 0.9,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.6),
    );
    canvas.drawPath(p, Paint()..color = color);
    canvas.drawCircle(c, r * 0.14, Paint()..color = Colors.white);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final u = s.shortestSide;
    const oro = Color(0xFFFFD36A), rosa = Color(0xFFFF8AD8);
    _estrella(canvas, Offset(s.width * 0.12, s.height * 0.70), u * 0.075, oro);
    _estrella(canvas, Offset(s.width * 0.88, s.height * 0.10), u * 0.06, rosa);
    _estrella(canvas, Offset(s.width * 0.86, s.height * 0.58), u * 0.045, oro);
    _estrella(
      canvas,
      Offset(s.width * 0.20, s.height * 0.08),
      u * 0.035,
      Colors.white,
    );
    final mota = Paint()..color = Colors.white.withValues(alpha: 0.8);
    for (final m in const [
      Offset(0.30, 0.78),
      Offset(0.74, 0.30),
      Offset(0.08, 0.40),
      Offset(0.92, 0.80),
    ]) {
      canvas.drawCircle(
        Offset(s.width * m.dx, s.height * m.dy),
        u * 0.012,
        mota,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorDestellos o) => false;
}

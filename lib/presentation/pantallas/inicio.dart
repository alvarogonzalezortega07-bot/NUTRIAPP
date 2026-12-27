import 'dart:math' as math;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../../domain/motor/imc.dart';
import '../../domain/perfil/perfil.dart';
import '../tema/carpetas.dart';
import '../widgets/estilo.dart';
import '../widgets/fondo_ecosistema.dart';
import '../widgets/portada/carpeta_holografica.dart';
import '../widgets/portada/conexiones_portada.dart';
import '../widgets/portada/distribucion_portada.dart';
import '../widgets/portada/holograma_ia.dart';

const _meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

/// Título del plan del mes local vigente, p. ej. «DIETA - NOVIEMBRE 2026».
String tituloDietaDelMes(DateTime fecha) =>
    'DIETA - ${_meses[fecha.month - 1]} ${fecha.year}';

/// Robot asistente IA del diseño de DIETA ACTUAL.
const recursoRobotIa = 'assets/portada/robot_ia.webp';

/// Límite superior del robot de DIETA ACTUAL: justo bajo INFORMES cuando
/// esa carpeta queda encima del robot (vertical); sin límite si no.
double _topeRobot(DistribucionPortada d, Rect dieta) {
  final inf = d.carpetas[Carpeta.informes];
  final w = dieta.shortestSide * 0.30;
  final izq = dieta.right - w * 0.72, der = izq + w;
  if (inf == null ||
      inf.left > der ||
      inf.right < izq ||
      inf.bottom > dieta.top + 1) {
    return double.negativeInfinity;
  }
  return inf.bottom + 2;
}

/// Paneles de datos de la carpeta PERFIL (como en su diseño): IMC y masa
/// magra calculados con el motor a partir del perfil guardado. Sin datos no
/// se muestra nada (nunca se inventan cifras).
List<(String, String, double)> hudPerfil(PerfilNutricional? p) {
  // Misma función canónica que PERFIL y EVOLUCIÓN (peso/altura², OMS).
  final r = evaluarImc(pesoKg: p?.pesoKg, alturaCm: p?.alturaCm).resultado;
  if (r == null) return const [];
  final peso = r.pesoKg, imc = r.valor;
  String n(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
  final res = <(String, String, double)>[
    ('IMC', n(imc), ((imc - 15) / 20).clamp(0.0, 1.0)),
  ];
  final mlg = p?.masaLibreGrasaKg;
  if (mlg != null && mlg > 0 && mlg < peso) {
    final pct = mlg / peso * 100;
    res.add(('Masa magra', '${pct.round()} %', pct / 100));
  }
  return res;
}

/// Carpetas de la portada.
const carpetasPortada = [
  Carpeta.perfil,
  Carpeta.informes,
  Carpeta.suplementacion,
  Carpeta.dietaActual,
  Carpeta.misDietas,
  Carpeta.compra,
  Carpeta.evolucion,
];

/// Recursos gráficos de la portada (para precargarlos en pruebas y capturas).
final recursosPortada = [
  'assets/portada/m_logo.png',
  'assets/portada/boton_inicio.png',
  'assets/portada/boton_avisos.png',
  'assets/portada/boton_ajustes.png',
  recursoPlataformaIa,
  recursoRobotIa,
  for (final c in carpetasPortada) 'assets/portada/carpeta_${c.name}.webp',
  for (final c in carpetasPortada) 'assets/portada/ilu_${c.name}.webp',
  recursoFondoInvernadero,
];

/// Portada de NUTRIAPP según el diseño de referencia, montada con piezas
/// separadas: fondo y decoración, carpetas dibujadas con Flutter,
/// ilustraciones en alta resolución, rótulos de texto real, marca, pulsadores
/// y holograma IA. La distribución se calcula para cada pantalla
/// ([DistribucionPortada]): vertical u horizontal, respetando las áreas
/// seguras y sin carpetas cortadas ni deformadas.
/// Modo de la portada (selector discreto junto al estado del plan):
/// `false` = portada limpia; `true` = vista interactiva, con un resumen
/// rápido sobre cada carpeta y, al pulsar, su vista rápida.
final vistaInteractivaPortada = ValueNotifier<bool>(false);

/// Resumen rápido de cada apartado (vista interactiva y vista rápida).
const resumenesPortada = <Carpeta, String>{
  Carpeta.perfil: 'IMC, composición corporal y objetivos',
  Carpeta.informes: 'Analíticas leídas por la IA del dispositivo',
  Carpeta.suplementacion: 'Pauta diaria con evidencia y avisos',
  Carpeta.dietaActual: 'Comidas, macros e hidratación de hoy',
  Carpeta.misDietas: 'Archivo de planes mensuales',
  Carpeta.compra: 'Lista con las cantidades de tu plan',
  Carpeta.evolucion: 'Peso, medidas, tendencias y logros',
};

/// Accesos rápidos de cada apartado en su vista rápida (UX-07: se
/// rotulan como acceso al apartado, no como acción ya realizada;
/// dentro se hacen con los datos reales).
const accionesPortada = <Carpeta, List<(IconData, String)>>{
  Carpeta.perfil: [
    (Icons.monitor_weight_rounded, 'Ver métricas'),
    (Icons.description_rounded, 'Informe nutricional completo'),
    (Icons.edit_rounded, 'Editar mis datos'),
  ],
  Carpeta.informes: [
    (Icons.fact_check_rounded, 'Revisar informes'),
    (Icons.upload_file_rounded, 'Añadir un informe'),
  ],
  Carpeta.suplementacion: [
    (Icons.medication_rounded, 'Gestionar suplementos'),
    (Icons.alarm_rounded, 'Pauta de hoy'),
  ],
  Carpeta.dietaActual: [
    (Icons.restaurant_rounded, 'Comidas de hoy'),
    (Icons.auto_awesome_rounded, 'Generar dieta'),
    (Icons.water_drop_rounded, 'Hidratación'),
  ],
  Carpeta.misDietas: [
    (Icons.menu_book_rounded, 'Ver mis dietas'),
    (Icons.picture_as_pdf_rounded, 'PDF del plan'),
  ],
  Carpeta.compra: [(Icons.checklist_rounded, 'Marcar la lista de la compra')],
  Carpeta.evolucion: [
    (Icons.show_chart_rounded, 'Ver evolución'),
    (Icons.add_chart_rounded, 'Registrar peso o medidas'),
  ],
};

class PantallaInicio extends StatelessWidget {
  const PantallaInicio({
    super.key,
    required this.alAbrir,
    required this.fecha,
    required this.alBuscarAlimentos,
    this.planDelMes,
    this.alAjustes,
    this.alAvisos,
    this.hayAvisos = false,
    this.version = '',
    this.datosPerfil,
  });

  final ValueChanged<Carpeta> alAbrir;
  final DateTime fecha;
  final VoidCallback alBuscarAlimentos;
  final VoidCallback? alAjustes;
  final VoidCallback? alAvisos;
  final bool hayAvisos;
  final String version;

  /// Perfil guardado: da los datos REALES de los paneles de PERFIL.
  final Future<PerfilNutricional?>? datosPerfil;

  /// Plan vigente del mes (para mostrar su estado real bajo el holograma).
  final Future<PlanMensual?>? planDelMes;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: LayoutBuilder(
        builder: (context, r) {
          final d = DistribucionPortada.calcular(
            Size(r.maxWidth, r.maxHeight),
            arriba: pad.top,
            abajo: pad.bottom,
            izquierdaSegura: pad.left,
            derechaSegura: pad.right,
          );
          final w = r.maxWidth;
          final rot = rotulosPortada(d);
          return ValueListenableBuilder<bool>(
            valueListenable: vistaInteractivaPortada,
            builder: (context, interactiva, _) => Stack(
              children: [
                ListView(
                  padding: EdgeInsets.zero,
                  physics: d.alto > r.maxHeight + 1
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      width: w,
                      height: d.alto,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // El fondo (red neuronal vectorial) es la capa global única
                          // del contenedor raíz (FondoEcosistema en app.dart).
                          Positioned.fill(
                            child: IgnorePointer(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: PintorConexiones(
                                    carpetas: d.carpetas,
                                    holograma: d.holograma,
                                    separacion: d.separacion,
                                    intensidad: estiloActual.resplandor
                                        ? estiloActual.intensidad
                                        : 0.3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ..._cabecera(d, w),
                          Positioned.fromRect(
                            rect: d.holograma,
                            child: HologramaIa(alPulsar: alBuscarAlimentos),
                          ),
                          for (final e in d.carpetas.entries)
                            Positioned.fromRect(
                              rect: e.value,
                              child: e.key == Carpeta.perfil &&
                                      datosPerfil != null
                                  ? FutureBuilder<PerfilNutricional?>(
                                      future: datosPerfil,
                                      builder: (context, f) =>
                                          CarpetaHolografica(
                                        carpeta: e.key,
                                        texto: rot.textos[e.key]!,
                                        tamRotulo: rot.tam[e.key]!,
                                        // Pestaña a la izquierda o a la derecha según el diseño
                                        // de referencia (derecha en la columna derecha).
                                        pestanaIzquierda: !const {
                                          Carpeta.informes,
                                          Carpeta.misDietas,
                                          Carpeta.evolucion,
                                        }.contains(e.key),
                                        unidad: unidadPortada(d),
                                        resumen: interactiva
                                            ? resumenesPortada[e.key]
                                            : null,
                                        // Portada limpia: abre el apartado. Vista interactiva:
                                        // primero su vista rápida. Pulsación larga: vista rápida.
                                        alPulsar: interactiva
                                            ? () => _vistaRapida(
                                                  context,
                                                  e.key,
                                                )
                                            : () => alAbrir(e.key),
                                        alMantener: () =>
                                            _vistaRapida(context, e.key),
                                        hud: hudPerfil(f.data),
                                      ),
                                    )
                                  : CarpetaHolografica(
                                      carpeta: e.key,
                                      texto: rot.textos[e.key]!,
                                      tamRotulo: rot.tam[e.key]!,
                                      // Pestaña a la izquierda o a la derecha según el diseño
                                      // de referencia (derecha en la columna derecha).
                                      pestanaIzquierda: !const {
                                        Carpeta.informes,
                                        Carpeta.misDietas,
                                        Carpeta.evolucion,
                                      }.contains(e.key),
                                      unidad: unidadPortada(d),
                                      resumen: interactiva
                                          ? resumenesPortada[e.key]
                                          : null,
                                      // Portada limpia: abre el apartado. Vista interactiva:
                                      // primero su vista rápida. Pulsación larga: vista rápida.
                                      alPulsar: interactiva
                                          ? () => _vistaRapida(context, e.key)
                                          : () => alAbrir(e.key),
                                      alMantener: () =>
                                          _vistaRapida(context, e.key),
                                    ),
                            ),
                          // Robot asistente IA asomando por la esquina superior derecha de
                          // DIETA ACTUAL, como en el diseño de la carpeta; no bloquea toques.
                          if (d.carpetas[Carpeta.dietaActual] case final r?)
                            Positioned(
                              // Tamaño según el lado menor: igual de discreto en
                              // vertical que en la carpeta ancha de la tableta.
                              // Robot COMPLETO (cabeza, brazos, cuerpo y antena; el de
                              // INFORMES, 417 × 436) saludando desde la esquina.
                              left: r.right - r.shortestSide * 0.30 * 0.72,
                              // Nunca sube sobre la carpeta de INFORMES (su título).
                              top: math.max(
                                r.top - r.shortestSide * 0.30 * 0.42,
                                _topeRobot(d, r),
                              ),
                              width: r.shortestSide * 0.30,
                              height: r.shortestSide * 0.30 * 436 / 417,
                              child: IgnorePointer(
                                child: Image.asset(
                                  recursoRobotIa,
                                  cacheWidth: 512,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                  excludeFromSemantics: true,
                                  errorBuilder: (context, error, pila) =>
                                      const SizedBox(),
                                ),
                              ),
                            ),
                          Positioned.fromRect(
                            rect: Rect.fromLTRB(
                              d.estado.left,
                              d.estado.top,
                              d.estado.right - d.estado.height - 6,
                              d.estado.bottom,
                            ),
                            child: _EstadoPlan(
                              plan: planDelMes,
                              titulo: tituloDietaDelMes(fecha),
                            ),
                          ),
                          Positioned(
                            // UX-07: objetivo táctil mínimo de 48 dp.
                            left: d.estado.right -
                                (d.estado.height + 8 < 48
                                    ? 48
                                    : d.estado.height + 8),
                            top: d.estado.top - 4,
                            width: d.estado.height + 8 < 48
                                ? 48
                                : d.estado.height + 8,
                            height: d.estado.height + 8 < 48
                                ? 48
                                : d.estado.height + 8,
                            child: _SelectorVista(interactiva: interactiva),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Vista rápida de un apartado: panel inferior con su ilustración, resumen,
  /// acciones rápidas y botones para abrirlo o volver a la portada.
  void _vistaRapida(BuildContext context, Carpeta c) {
    final col = ColoresCarpeta.de(c);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          key: Key('vista_rapida_${c.name}'),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          constraints: const BoxConstraints(maxWidth: 560),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF2082238), Color(0xF2041424)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: col.neon, width: 1.6),
            boxShadow: [
              BoxShadow(
                color: col.neon.withValues(alpha: 0.45),
                blurRadius: 22,
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      CarpetaHolografica.imagenDe(c),
                      width: 84,
                      height: 64,
                      cacheWidth: 256,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.titulo,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: Colors.white,
                            shadows: [Shadow(color: col.neon, blurRadius: 8)],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resumenesPortada[c] ?? c.descripcion,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 13,
                            color: Color(0xFFCFE9FF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'ACCESO RÁPIDO AL APARTADO',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 1,
                  color: col.neon,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (icono, texto)
                      in accionesPortada[c] ?? const <(IconData, String)>[])
                    ActionChip(
                      avatar: Icon(icono, size: 18, color: Colors.white),
                      label: Text(texto),
                      labelStyle: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      backgroundColor: col.abajo.withValues(alpha: 0.85),
                      side: BorderSide(color: col.neon.withValues(alpha: 0.9)),
                      shape: const StadiumBorder(),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        alAbrir(c);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('vista_rapida_volver'),
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Volver a la portada'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0x99FFFFFF)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('vista_rapida_abrir'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        alAbrir(c);
                      },
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Abrir apartado'),
                      style: FilledButton.styleFrom(
                        backgroundColor: col.abajo,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _cabecera(DistribucionPortada d, double ancho) {
    final c = d.cabecera;
    final der = ancho - c.right;
    final b = d.boton;
    final m = d.margenBotones;
    final y = c.top + math.min(c.height * 0.10, 14);
    return [
      // Marca del diseño matriz (hojas, NUTRIAPP, pulso con «IA» y lema),
      // recortada de la referencia.
      Positioned.fromRect(
        rect: Rect.fromLTRB(
          d.logo.left,
          d.logo.top,
          d.logo.right,
          math.max(d.logo.bottom, d.lema.bottom),
        ),
        child: Semantics(
          container: true,
          header: true,
          label: 'NUTRIAPP IA',
          excludeSemantics: true,
          child: Image.asset(
            'assets/portada/m_logo.png',
            cacheWidth: 900,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        ),
      ),
      Positioned(
        left: c.left + m,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_inicio'),
          imagen: 'assets/portada/boton_inicio.png',
          etiqueta: 'Inicio',
          icono: Icons.home_outlined,
          neon: const Color(0xFF4DFF7A),
          alPulsar: () => alAbrir(Carpeta.inicio),
        ),
      ),
      Positioned(
        right: der + m + b + b * 0.18,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_avisos'),
          imagen: 'assets/portada/boton_avisos.png',
          etiqueta: hayAvisos ? 'Avisos pendientes' : 'Avisos',
          icono: Icons.notifications_none_rounded,
          neon: const Color(0xFFFFB347),
          punto: hayAvisos,
          alPulsar: alAvisos,
        ),
      ),
      Positioned(
        right: der + m,
        top: y,
        width: b,
        height: b,
        child: _BotonCabecera(
          clave: const Key('boton_ajustes'),
          imagen: 'assets/portada/boton_ajustes.png',
          etiqueta: 'Ajustes',
          icono: Icons.settings_rounded,
          neon: const Color(0xFFFFC857),
          alPulsar: alAjustes,
        ),
      ),
      if (version.isNotEmpty)
        Positioned(
          right: der + m,
          top: y + b + 3,
          child: Text(
            version,
            key: const Key('version_portada'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              shadows: const [Shadow(color: Colors.black54, blurRadius: 3)],
            ),
          ),
        ),
    ];
  }
}

/// Medida común de las carpetas (lado menor de la más pequeña): todas
/// comparten radio de esquina, pestaña y borde.
double unidadPortada(DistribucionPortada d) =>
    d.carpetas.values.map((r) => math.min(r.width, r.height)).reduce(math.min);

/// Rótulos de la portada con el estilo del diseño de referencia (Montserrat
/// Bold blanca con sombra suave) y su misma proporción de tamaño.
({Map<Carpeta, String> textos, Map<Carpeta, double> tam}) rotulosPortada(
  DistribucionPortada d,
) {
  // En carpetas apaisadas el título va en dos líneas equilibradas como
  // mucho (así INFORMES CLÍNICOS PERSONALES no obliga a encoger a todas).
  String dosLineas(String t) {
    final palabras = t.replaceAll('\n', ' ').split(' ');
    if (palabras.length < 2) return palabras.join(' ');
    var mejor = '', dif = 1 << 30;
    for (var i = 1; i < palabras.length; i++) {
      final a = palabras.sublist(0, i).join(' '),
          b = palabras.sublist(i).join(' ');
      final dd = (a.length - b.length).abs();
      if (dd < dif) {
        dif = dd;
        mejor = '$a\n$b';
      }
    }
    return mejor;
  }

  final textos = {
    for (final e in d.carpetas.entries)
      e.key: d.modo == ModoPortada.horizontal && e.key != Carpeta.dietaActual
          ? e.key.tituloPortada.replaceAll('\n', ' ')
          : (e.value.width / e.value.height >= 1.4 &&
                  '\n'.allMatches(e.key.tituloPortada).length >= 2
              ? dosLineas(e.key.tituloPortada)
              : e.key.tituloPortada),
  };
  // Títulos grandes y proporcionados a cada carpeta: hasta el 10 % de su alto
  // (DIETA ACTUAL, la más alta, lleva el mayor), sin pasar de lo que cabe a
  // lo ancho de la cara ni del 22 % de su alto.
  final tam = <Carpeta, double>{
    for (final e in d.carpetas.entries)
      e.key: math
          .min(
            CarpetaHolografica.tamanoQueCabe(
              textos[e.key]!,
              e.value.size,
              carpeta: e.key,
            ),
            e.value.height * 0.10,
          )
          .clamp(9.0, 46.0)
          .toDouble(),
  };
  return (textos: textos, tam: tam);
}

/// Pulsador cuadrado de cristal con borde de neón (cabecera).
class _BotonCabecera extends StatelessWidget {
  const _BotonCabecera({
    required this.clave,
    required this.etiqueta,
    required this.icono,
    required this.neon,
    required this.alPulsar,
    this.punto = false,
    this.imagen,
  });

  final Key clave;
  final String etiqueta;
  final IconData icono;
  final Color neon;
  final VoidCallback? alPulsar;
  final bool punto;

  /// Pulsador recortado del diseño matriz (cristal, borde y resplandor
  /// idénticos); el punto rojo solo aparece si hay avisos pendientes.
  final String? imagen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, r) {
        final s = r.maxWidth;
        final radio = BorderRadius.circular(s * 0.24);
        return Semantics(
          button: true,
          label: etiqueta,
          onTap: alPulsar,
          excludeSemantics: true,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (imagen != null)
                // Pulsadores de la referencia del usuario (casa, campana y
                // engranaje en cristal de color, cuadrados con su resplandor):
                // ocupan el pulsador con un ligero margen para el brillo.
                Positioned(
                  left: -s * 0.06,
                  top: -s * 0.06,
                  width: s * 1.12,
                  height: s * 1.12,
                  child: Image.asset(
                    imagen!,
                    fit: BoxFit.contain,
                    cacheWidth:
                        (s * 1.12 * MediaQuery.devicePixelRatioOf(context))
                            .round()
                            .clamp(48, 320),
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                )
              else
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radio,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xCC17457E), Color(0xE6061A3A)],
                      ),
                      border: Border.all(
                        color: Color.lerp(neon, Colors.white, 0.25)!,
                        width: math.max(1.4, s * 0.035),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: neon.withValues(alpha: 0.65),
                          blurRadius: s * 0.28,
                        ),
                        BoxShadow(
                          color: neon.withValues(alpha: 0.25),
                          blurRadius: s * 0.05,
                          spreadRadius: s * 0.02,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        icono,
                        size: s * 0.56,
                        color: Colors.white,
                        shadows: [Shadow(color: neon, blurRadius: s * 0.18)],
                      ),
                    ),
                  ),
                ),
              if (punto)
                Positioned(
                  right: s * 0.14,
                  top: s * 0.12,
                  child: Container(
                    width: s * 0.2,
                    height: s * 0.2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFF2D3A),
                      border: Border.all(color: Colors.white, width: 1),
                      boxShadow: const [
                        BoxShadow(color: Color(0xAAFF2D3A), blurRadius: 6),
                      ],
                    ),
                  ),
                ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: clave,
                    onTap: alPulsar,
                    borderRadius: radio,
                    splashColor: neon.withValues(alpha: 0.3),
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

/// Selector discreto de la portada: alterna entre la portada limpia y la
/// vista interactiva (resúmenes sobre las carpetas y vista rápida al pulsar).
class _SelectorVista extends StatelessWidget {
  const _SelectorVista({required this.interactiva});

  final bool interactiva;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: interactiva
          ? 'Volver a la portada limpia'
          : 'Vista interactiva con resúmenes',
      child: Semantics(
        button: true,
        toggled: interactiva,
        label: 'Vista interactiva de la portada',
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('selector_vista'),
            customBorder: const CircleBorder(),
            onTap: () => vistaInteractivaPortada.value = !interactiva,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: interactiva
                    ? const Color(0xFF0B6B4F)
                    : const Color(0xCC06213F),
                border: Border.all(
                  color: interactiva ? const Color(0xFF52FFB0) : neonCian,
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (interactiva ? const Color(0xFF52FFB0) : neonCian)
                        .withValues(alpha: 0.45),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Center(
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      interactiva
                          ? Icons.touch_app_rounded
                          : Icons.auto_awesome_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EstadoPlan extends StatelessWidget {
  const _EstadoPlan({this.plan, required this.titulo});

  final Future<PlanMensual?>? plan;
  final String titulo;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PlanMensual?>(
      future: plan,
      builder: (context, snap) {
        // UX2-03: carga/error no anuncian «Pendiente de generar».
        final cargando =
            snap.connectionState != ConnectionState.done && !snap.hasData;
        final p = snap.data;
        final estado = snap.hasError
            ? 'No se pudo comprobar tu dieta'
            : cargando
                ? 'Comprobando tu dieta…'
                : p == null
                    ? 'Pendiente de generar'
                    : '${p.kcalObjetivo} kcal · ${p.comidas.length} comidas';
        return Center(
          child: Container(
            key: Key(
              snap.hasError
                  ? 'estado_dieta_error'
                  : cargando
                      ? 'estado_dieta_comprobando'
                      : p == null
                          ? 'estado_dieta_pendiente'
                          : 'estado_dieta_vigente',
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xCC06213F),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: neonCian.withValues(alpha: 0.8)),
              boxShadow: [
                BoxShadow(
                  color: neonCian.withValues(alpha: 0.35),
                  blurRadius: 8,
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titulo,
                    key: const Key('titulo_mes_portada'),
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    p == null
                        ? Icons.schedule_rounded
                        : Icons.event_available_rounded,
                    color: p == null
                        ? const Color(0xFFFFC94D)
                        : const Color(0xFF7CFF4F),
                    size: 15,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    estado,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

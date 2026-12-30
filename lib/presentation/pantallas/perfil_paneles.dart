import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/clinico/documento_clinico.dart';
import '../../domain/evolucion/medicion.dart';
import '../widgets/estilo.dart';

String _n(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// COMPOSICIÓN CORPORAL: anillo con masa muscular, grasa y resto (hueso,
/// agua, órganos…) a partir de la última medición de la báscula.
class PanelComposicion extends StatelessWidget {
  const PanelComposicion({
    super.key,
    required this.medicion,
    required this.color,
  });

  final Medicion? medicion;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final m = medicion;
    final peso = m?.pesoKg;
    final grasaKg = (m?.grasaPct != null && peso != null)
        ? peso * m!.grasaPct! / 100
        : null;
    final musculo = m?.masaMuscularKg;
    final partes = <(String, double, Color)>[
      if (musculo != null) ('Masa muscular', musculo, const Color(0xFF1E88FF)),
      if (grasaKg != null) ('Grasa corporal', grasaKg, const Color(0xFFFFB627)),
      if (peso != null && (grasaKg != null || musculo != null))
        (
          musculo != null && grasaKg != null
              ? 'Otros (hueso, agua, etc.)'
              : (grasaKg != null ? 'Masa libre de grasa' : 'Resto'),
          math.max(0, peso - (grasaKg ?? 0) - (musculo ?? 0)),
          const Color(0xFFA35BFF),
        ),
    ];
    return PanelConfort(
      key: const Key('panel_composicion'),
      titulo: 'Composición corporal',
      icono: Icons.bar_chart_rounded,
      color: color,
      child: partes.isEmpty || peso == null
          ? Text(
              'Añade en Evolución una medición con grasa corporal y masa muscular (báscula) para ver tu composición.',
              style:
                  TextStyle(fontSize: 12.5, color: colorTextoPanelSecundario),
            )
          : Row(
              children: [
                // RA3-UX-08: el anillo se anuncia con sus cifras.
                Semantics(
                  label:
                      'Composición corporal: ${partes.map((p) => '${p.$1} ${_n(p.$2)} kg').join(', ')}. Peso total ${_n(peso)} kg',
                  child: ExcludeSemantics(
                    child: SizedBox(
                      width: 118,
                      height: 118,
                      child: CustomPaint(
                        painter:
                            _Anillo([for (final p in partes) (p.$2, p.$3)]),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${_n(peso)} kg',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 17,
                                  color: colorTextoPanel,
                                ),
                              ),
                              Text(
                                'Peso total',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colorTextoPanelSecundario,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (nombre, kg, c) in partes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 3),
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  '$nombre\n${_n(kg / peso * 100)} % (${_n(kg)} kg)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: colorTextoPanel,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Text(
                        'Estimación de la báscula (${m!.origen}).',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorTextoPanelSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _Anillo extends CustomPainter {
  _Anillo(this.partes);

  final List<(double, Color)> partes;

  @override
  void paint(Canvas canvas, Size s) {
    final total = partes.fold<double>(0, (a, p) => a + p.$1);
    if (total <= 0) return;
    final r = Rect.fromCircle(
      center: s.center(Offset.zero),
      radius: s.shortestSide / 2 - 9,
    );
    var inicio = -math.pi / 2;
    for (final (v, c) in partes) {
      final barrido = 2 * math.pi * v / total;
      canvas.drawArc(
        r,
        inicio + 0.03,
        math.max(0, barrido - 0.06),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.butt
          ..color = c,
      );
      inicio += barrido;
    }
  }

  @override
  bool shouldRepaint(covariant _Anillo o) => o.partes != partes;
}

/// EVOLUCIÓN: minigráfica de peso con la variación de peso y de grasa.
class PanelEvolucionMini extends StatelessWidget {
  const PanelEvolucionMini({
    super.key,
    required this.mediciones,
    required this.color,
    this.alAbrir,
  });

  final List<Medicion> mediciones;
  final Color color;
  final VoidCallback? alAbrir;

  @override
  Widget build(BuildContext context) {
    final m = mediciones;
    final cambioPeso = m.length >= 2 ? m.last.pesoKg - m.first.pesoKg : null;
    final conGrasa = [
      for (final x in m)
        if (x.grasaPct != null) x,
    ];
    final cambioGrasa = conGrasa.length >= 2
        ? conGrasa.last.grasaPct! - conGrasa.first.grasaPct!
        : null;
    Widget cifra(String t, double? v, String u) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: decoracionCristal(color, radio: 12),
            child: Column(
              children: [
                Text(
                  t,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  v == null
                      ? 'Sin datos'
                      : '${v > 0 ? '↑ +' : (v < 0 ? '↓ −' : '')}${_n(v.abs())} $u',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: v == null
                        ? Colors.blueGrey
                        : (v <= 0
                            ? const Color(0xFF1E9E1A)
                            : const Color(0xFFE2580B)),
                  ),
                ),
              ],
            ),
          ),
        );
    return PanelConfort(
      key: const Key('panel_evolucion_perfil'),
      titulo: 'Evolución',
      icono: Icons.show_chart_rounded,
      color: color,
      accion: alAbrir == null
          ? null
          : TextButton(
              key: const Key('perfil_evolucion'),
              onPressed: alAbrir,
              child: const Text('Abrir'),
            ),
      child: Column(
        children: [
          SizedBox(
            height: 70,
            child: m.length < 2
                ? Center(
                    child: Text(
                      'Con dos mediciones verás aquí tu tendencia.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12, color: colorTextoPanelSecundario),
                    ),
                  )
                : Semantics(
                    label:
                        'Tendencia de peso: de ${_n(m.first.pesoKg)} a ${_n(m.last.pesoKg)} kg en ${m.length} mediciones',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _Linea([for (final x in m) x.pesoKg], color),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              cifra('Peso', cambioPeso, 'kg'),
              const SizedBox(width: 8),
              cifra('Grasa', cambioGrasa, '%'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Linea extends CustomPainter {
  _Linea(this.v, this.color);

  final List<double> v;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final mn = v.reduce(math.min), mx = v.reduce(math.max);
    final rango = (mx - mn).abs() < 0.01 ? 1 : mx - mn;
    Offset p(int i) => Offset(
          s.width * i / (v.length - 1),
          s.height - 6 - (v[i] - mn) / rango * (s.height - 12),
        );
    final camino = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < v.length; i++) {
      camino.lineTo(p(i).dx, p(i).dy);
    }
    final relleno = Path.from(camino)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(
      relleno,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(
      camino,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = color,
    );
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(p(i), 3.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        p(i),
        3.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Linea o) => o.v != v;
}

/// Accesos del CUESTIONARIO INTELIGENTE (IA): cada uno abre su sección.
class AccesosCuestionario extends StatelessWidget {
  const AccesosCuestionario({
    super.key,
    required this.color,
    required this.alElegir,
  });

  final Color color;

  /// Índice de la sección del menú del Perfil.
  final ValueChanged<int> alElegir;

  static const _accesos = [
    (Icons.fitness_center_rounded, 'Deporte y\nactividad física', 1),
    (Icons.calendar_month_rounded, 'Frecuencia de\nentrenamiento', 1),
    (Icons.sports_mma_rounded, 'Tipo de\nentrenamiento', 1),
    (Icons.track_changes_rounded, 'Objetivos', 3),
    (Icons.eco_rounded, 'Preferencias\nalimentarias', 5),
    (Icons.assignment_late_rounded, 'Alergias /\nIntolerancias', 4),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, r) {
        final columnas = r.maxWidth >= 560 ? 6 : 3;
        final ancho = (r.maxWidth - (columnas - 1) * 8) / columnas;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (icono, texto, destino) in _accesos)
              SizedBox(
                width: ancho,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => alElegir(destino),
                  child: Container(
                    height: 84,
                    padding: const EdgeInsets.all(6),
                    decoration: decoracionCristal(color, radio: 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icono, color: color, size: 26),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            texto,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: colorTextoPanel,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// DOCUMENTACIÓN ADJUNTA: documentos clínicos ya subidos y acceso para añadir.
class PanelDocumentos extends StatelessWidget {
  const PanelDocumentos({
    super.key,
    required this.documentos,
    required this.color,
    this.alAnadir,
  });

  final List<DocumentoClinico> documentos;
  final Color color;
  final VoidCallback? alAnadir;

  @override
  Widget build(BuildContext context) {
    return PanelConfort(
      key: const Key('panel_documentos'),
      titulo: 'Documentación adjunta',
      icono: Icons.folder_open_rounded,
      color: color,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final d in documentos.take(6))
            Container(
              constraints: const BoxConstraints(maxWidth: 240),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: decoracionCristal(color, radio: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    d.nombre.toLowerCase().endsWith('.pdf')
                        ? Icons.picture_as_pdf_rounded
                        : Icons.description_rounded,
                    color: d.nombre.toLowerCase().endsWith('.pdf')
                        ? const Color(0xFFD62B3B)
                        : const Color(0xFF1E5BD8),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${d.nombre}\n${d.paginas} pág.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    d.estado == EstadoAnalisis.analizado
                        ? Icons.check_circle_rounded
                        : Icons.hourglass_top_rounded,
                    size: 18,
                    color: d.estado == EstadoAnalisis.analizado
                        ? const Color(0xFF1E9E1A)
                        : const Color(0xFFE2A20B),
                  ),
                ],
              ),
            ),
          if (alAnadir != null)
            InkWell(
              key: const Key('perfil_anadir_documento'),
              borderRadius: BorderRadius.circular(12),
              onTap: alAnadir,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color, width: 1.4),
                  color: Colors.white.withValues(alpha: 0.7),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: color),
                    const SizedBox(width: 4),
                    Text(
                      'Añadir documento',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (documentos.isEmpty && alAnadir == null)
            const Text('Aún no has adjuntado documentos.'),
        ],
      ),
    );
  }
}

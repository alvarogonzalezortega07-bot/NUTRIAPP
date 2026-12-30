import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/clinico/evaluacion_clinica.dart';
import '../tema/carpetas.dart';
import 'cabecera_carpeta.dart';
import 'estilo.dart';

/// Resumen clínico visual y animado: anillo de salud, resumen redactado por
/// Gemma 4, tarjetas de cada resultado con su barra de rango, ajustes de la
/// dieta y datos detectados. Se usa en INFORMES CLÍNICOS y en PERFIL.
class ResumenClinicoVisual extends StatelessWidget {
  const ResumenClinicoVisual({
    super.key,
    required this.perfil,
    this.narrativa,
    this.compacto = false,
    this.alDescartar,
  });

  final PerfilClinico perfil;

  /// Revisión del usuario: descartar un valor mal leído (con confirmación).
  final Future<void> Function(ResultadoEvaluado r)? alDescartar;
  final (String, DateTime)? narrativa;

  /// En PERFIL se muestra una versión más breve (máx. 4 resultados).
  final bool compacto;

  static Color colorNivel(Nivel n) => switch (n) {
        Nivel.normal => const Color(0xFF14A05A),
        // RA-08: sin valorar, gris: nunca verde sin referencia.
        Nivel.sinValorar => const Color(0xFF9E9E9E),
        Nivel.atencion => const Color(0xFFF08C00),
        Nivel.alerta => const Color(0xFFE5384F),
      };

  @override
  Widget build(BuildContext context) {
    final p = perfil;
    final total = p.resultados.length;
    final pct = total == 0 ? 0.0 : p.enRango / total;
    final folios = p.documentos.fold<int>(0, (s, d) => s + d.paginasAnalizadas);
    final resultados = compacto ? p.resultados.take(6).toList() : p.resultados;
    var orden = 0;
    return Column(
      key: const Key('resumen_clinico'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Aparicion(
          orden: orden++,
          child: _Panel(
            gradiente: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2F46D6), Color(0xFF7B2FF7), Color(0xFFE0389E)],
            ),
            child: Row(
              children: [
                _Anillo(valor: pct, total: total),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TU SALUD EN UN VISTAZO',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _Pastilla('${p.enRango} en rango'),
                          _Pastilla('${p.aVigilar} a vigilar'),
                          if (p.sinValorar > 0)
                            _Pastilla('${p.sinValorar} sin valorar'),
                          _Pastilla('${p.documentos.length} documentos'),
                          _Pastilla('$folios folios'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (narrativa != null && compacto) ...[
          const SizedBox(height: 12),
          Aparicion(orden: orden++, child: _GloboNarrativa(narrativa!.$1)),
        ] else if (narrativa != null) ...[
          const SizedBox(height: 12),
          Aparicion(
            orden: orden++,
            child: Card(
              key: const Key('narrativa_clinica'),
              color: const Color(0xFFF3F0FF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: acentoTexto(const Color(0xFF6B2FD1)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Resumen de la IA local',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: acentoTexto(const Color(0xFF4A1FA8)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(narrativa!.$1, style: const TextStyle(height: 1.35)),
                    const SizedBox(height: 6),
                    Text(
                      'Redactado a partir de datos ya validados por el motor. Es una '
                      'estimación orientativa, no un diagnóstico.',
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
        ],
        if (resultados.isNotEmpty) ...[
          const SizedBox(height: 14),
          const _Titulo('RESULTADOS ANALIZADOS'),
          if (compacto)
            Aparicion(
              orden: orden++,
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [for (final r in resultados) _BurbujaResultado(r)],
              ),
            )
          else
            for (final r in resultados)
              Aparicion(
                orden: orden++,
                child: _TarjetaResultado(r, alDescartar: alDescartar),
              ),
          if (compacto && p.resultados.length > resultados.length)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '+ ${p.resultados.length - resultados.length} resultados más en INFORMES CLÍNICOS',
                style: TextStyle(
                  fontSize: 12,
                  color: colorTextoPanelSecundario,
                ),
              ),
            ),
        ],
        if (p.ajustes.isNotEmpty) ...[
          const SizedBox(height: 14),
          const _Titulo('ASÍ SE ADAPTA TU DIETA'),
          Aparicion(
            orden: orden++,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in p.ajustes.keys)
                  Tooltip(
                    message: a.detalle,
                    child: Chip(
                      key: Key('ajuste_${a.name}'),
                      avatar: const Icon(
                        Icons.restaurant_menu_rounded,
                        size: 18,
                        color: Color(0xFF0A7FA8),
                      ),
                      label: Text(
                        a.etiqueta,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      backgroundColor: const Color(0xFFE3F7F4),
                      side: BorderSide.none,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (!compacto &&
            (p.diagnosticos.isNotEmpty ||
                p.medicaciones.isNotEmpty ||
                p.alergenos.isNotEmpty)) ...[
          const SizedBox(height: 14),
          const _Titulo('DATOS DETECTADOS EN TUS INFORMES'),
          Aparicion(
            orden: orden++,
            child: Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.diagnosticos.isNotEmpty)
                      _Lista('Diagnósticos', p.diagnosticos),
                    if (p.medicaciones.isNotEmpty)
                      _Lista('Medicación', p.medicaciones),
                    if (p.alergenos.isNotEmpty)
                      _Lista(
                        'Alergias e intolerancias (se excluyen de la dieta)',
                        [for (final a in p.alergenos) a.etiqueta],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'La IA lee los documentos y el motor nutricional valida cada valor '
          '(unidades y rangos). Las valoraciones son orientativas: revísalas '
          'siempre con tu médico.',
          style: TextStyle(fontSize: 11, color: colorTextoPanelSecundario),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.gradiente, required this.child});
  final Gradient gradiente;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: gradiente,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7B2FF7).withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: child,
      );
}

class _Pastilla extends StatelessWidget {
  const _Pastilla(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          texto,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      );
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
        child: Text(
          texto,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            fontSize: 13,
          ),
        ),
      );
}

class _Lista extends StatelessWidget {
  const _Lista(this.titulo, this.elementos);
  final String titulo;
  final List<String> elementos;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            for (final e in elementos) Text('• $e'),
          ],
        ),
      );
}

/// Anillo animado con el porcentaje de resultados en rango.
class _Anillo extends StatelessWidget {
  const _Anillo({required this.valor, required this.total});
  final double valor;
  final int total;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: valor),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox(
          width: 96,
          height: 96,
          child: CustomPaint(
            painter: _PintorAnillo(v),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    total == 0 ? '—' : '${(v * 100).round()} %',
                    key: const Key('porcentaje_salud'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                    ),
                  ),
                  const Text(
                    'en rango',
                    style: TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _PintorAnillo extends CustomPainter {
  _PintorAnillo(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 6;
    final fondo = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;
    canvas.drawCircle(c, r, fondo);
    final arco = Paint()
      ..shader = const SweepGradient(
        colors: [Color(0xFF7CFFB2), Color(0xFFFFE45E), Color(0xFF7CFFB2)],
      ).createShader(Rect.fromCircle(center: c, radius: r))
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 10;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * v,
      false,
      arco,
    );
  }

  @override
  bool shouldRepaint(_PintorAnillo old) => old.v != v;
}

class _TarjetaResultado extends StatelessWidget {
  const _TarjetaResultado(this.r, {this.alDescartar});
  final ResultadoEvaluado r;
  final Future<void> Function(ResultadoEvaluado r)? alDescartar;

  @override
  Widget build(BuildContext context) {
    final color = ResumenClinicoVisual.colorNivel(r.nivel);
    final pos = r.posicion;
    return Card(
      key: Key('resultado_${r.analito.clave}'),
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withValues(alpha: 0.45), width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.6),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.analito.nombre,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    r.nivel.etiqueta,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(r.mensaje),
            if (pos != null) ...[
              const SizedBox(height: 8),
              _BarraRango(posicion: pos, color: color),
            ],
            const SizedBox(height: 4),
            Text(
              '${r.fuente == null ? 'Rango del laboratorio' : 'Criterio: ${r.fuente}'} · '
              'Folio ${r.pagina} de «${r.documento}»',
              style: TextStyle(
                fontSize: 11,
                color: colorTextoPanelSecundario,
              ),
            ),
            if (alDescartar != null && r.documentoId != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: Key('descartar_${r.analito.clave}'),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('¿Valor mal leído?'),
                        content: Text(
                          'Se dejará de usar «${r.analito.nombre}» del folio ${r.pagina} de «${r.documento}» '
                          'en tu evaluación y en la dieta. El documento original no se modifica y podrás restaurarlo.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            key: const Key('confirmar_descartar'),
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Descartar'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) await alDescartar!(r);
                  },
                  icon: const Icon(Icons.flag_outlined, size: 16),
                  label: const Text('¿Mal leído? Revisar'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF28536A),
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Barra con la zona de referencia en verde y un marcador que se desliza
/// hasta el valor.
class _BarraRango extends StatelessWidget {
  const _BarraRango({required this.posicion, required this.color});
  final double posicion;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: posicion.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1000),
          curve: Curves.easeOutBack,
          builder: (context, v, _) => SizedBox(
            height: 18,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 6,
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFFF08C00),
                          Color(0xFF14A05A),
                          Color(0xFF14A05A),
                          Color(0xFFF08C00),
                        ],
                        stops: [0.0, 0.17, 0.83, 1.0],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: (c.maxWidth - 18) * v,
                  top: 0,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Recuadro de entrada cuando aún no hay informes analizados.
class ResumenClinicoVacio extends StatelessWidget {
  const ResumenClinicoVacio({super.key, required this.mensaje});
  final String mensaje;

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('resumen_clinico_vacio'),
        color: Carpeta.informes.fondoInterior,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const ExcludeSemantics(
                  child: Text('🧬', style: TextStyle(fontSize: 30))),
              const SizedBox(width: 12),
              Expanded(child: Text(mensaje)),
            ],
          ),
        ),
      );
}

/// Burbuja de color con el valor de un resultado (versión compacta, PERFIL).
class _BurbujaResultado extends StatelessWidget {
  const _BurbujaResultado(this.r);
  final ResultadoEvaluado r;

  @override
  Widget build(BuildContext context) {
    final color = ResumenClinicoVisual.colorNivel(r.nivel);
    final v =
        r.valor.toStringAsFixed(r.valor >= 100 ? 0 : 1).replaceAll('.', ',');
    return Tooltip(
      message: r.mensaje,
      child: Container(
        key: Key('burbuja_${r.analito.clave}'),
        width: 98,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: color.withValues(alpha: 0.55), width: 1.4),
        ),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.45),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(
                    v,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              r.analito.nombre,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
            Text(
              r.analito.unidad,
              style: TextStyle(
                fontSize: 9.5,
                color: colorTextoPanelSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Resumen de Gemma como globo plegable (versión compacta, PERFIL).
class _GloboNarrativa extends StatefulWidget {
  const _GloboNarrativa(this.texto);
  final String texto;
  @override
  State<_GloboNarrativa> createState() => _GloboNarrativaState();
}

class _GloboNarrativaState extends State<_GloboNarrativa> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) => InkWell(
        key: const Key('narrativa_clinica'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _abierto = !_abierto),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFF3EEFF), Color(0xFFEAF3FF)],
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomRight: Radius.circular(20),
              bottomLeft: Radius.circular(4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.texto,
                maxLines: _abierto ? null : 3,
                overflow:
                    _abierto ? TextOverflow.visible : TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 4),
              Text(
                _abierto
                    ? 'IA local · orientativo · toca para plegar'
                    : 'IA local · toca para leer todo',
                style:
                    const TextStyle(fontSize: 11.5, color: Color(0xFF7A6BA8)),
              ),
            ],
          ),
        ),
      );
}

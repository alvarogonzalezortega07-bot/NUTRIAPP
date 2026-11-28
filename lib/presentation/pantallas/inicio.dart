import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/icono_carpeta.dart';
import '../widgets/superficies.dart';
import '../widgets/procesamiento.dart';

const _meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', //
  'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

/// Título del plan del mes local vigente, p. ej. «DIETA - NOVIEMBRE 2026».
String tituloDietaDelMes(DateTime fecha) =>
    'DIETA - ${_meses[fecha.month - 1]} ${fecha.year}';

/// Portada en tres zonas: información personal, dieta actual y gestión.
class PantallaInicio extends StatelessWidget {
  const PantallaInicio({
    super.key,
    required this.alAbrir,
    required this.fecha,
    required this.alBuscarAlimentos,
    this.planDelMes,
  });

  final ValueChanged<Carpeta> alAbrir;
  final DateTime fecha;
  final VoidCallback alBuscarAlimentos;

  /// Plan vigente del mes (para mostrar su estado real en la tarjeta).
  final Future<PlanMensual?>? planDelMes;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final esTableta = r.maxWidth >= 700;
      final relleno = esTableta ? 32.0 : 18.0;
      final compacta = esTableta && r.maxHeight < 750;
      final altoPersonal = esTableta ? (compacta ? 154.0 : 202.0) : 164.0;
      final altoLateral = compacta ? 117.0 : 145.0;
      return FondoNutriapp(
        textura: true,
        child: ListView(
          padding: EdgeInsets.fromLTRB(relleno, 8, relleno, 24),
          children: [
            _BuscadorRapido(alPulsar: alBuscarAlimentos),
            const SizedBox(height: 16),
            const _TituloZona('MI INFORMACIÓN PERSONAL'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _TarjetaGrande(
                    key: const Key('portada_perfil'),
                    carpeta: Carpeta.perfil,
                    alto: altoPersonal,
                    alPulsar: () => alAbrir(Carpeta.perfil),
                  ),
                ),
                SizedBox(width: esTableta ? 20 : 12),
                Expanded(
                  child: _TarjetaGrande(
                    key: const Key('portada_informes'),
                    carpeta: Carpeta.informes,
                    alto: altoPersonal,
                    alPulsar: () => alAbrir(Carpeta.informes),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _TituloZona('GESTIÓN Y SEGUIMIENTO'),
            const SizedBox(height: 10),
            if (esTableta)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: Column(children: [
                    for (final carpeta in [
                      Carpeta.suplementacion,
                      Carpeta.compra
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: SizedBox(
                            height: altoLateral,
                            width: double.infinity,
                            child: _TarjetaGestion(
                                key: Key('portada_${carpeta.name}'),
                                carpeta: carpeta,
                                alPulsar: () => alAbrir(carpeta))),
                      ),
                  ])),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        _TarjetaDietaActual(
                          titulo: tituloDietaDelMes(fecha),
                          plan: planDelMes,
                          compacta: compacta,
                          alPulsar: () => alAbrir(Carpeta.dietaActual),
                        ),
                        const SizedBox(height: 12),
                        const NucleoHolografico(tamano: 42),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                      child: Column(children: [
                    for (final carpeta in [Carpeta.misDietas, Carpeta.escaner])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: SizedBox(
                            height: altoLateral,
                            width: double.infinity,
                            child: _TarjetaGestion(
                                key: Key('portada_${carpeta.name}'),
                                carpeta: carpeta,
                                alPulsar: () => alAbrir(carpeta))),
                      ),
                  ])),
                ],
              )
            else ...[
              _TarjetaDietaActual(
                  titulo: tituloDietaDelMes(fecha),
                  plan: planDelMes,
                  alPulsar: () => alAbrir(Carpeta.dietaActual)),
              const SizedBox(height: 18),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.15,
                children: [
                  for (final carpeta in [
                    Carpeta.suplementacion,
                    Carpeta.misDietas,
                    Carpeta.compra,
                    Carpeta.escaner
                  ])
                    _TarjetaGestion(
                        key: Key('portada_${carpeta.name}'),
                        carpeta: carpeta,
                        alPulsar: () => alAbrir(carpeta)),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
                height: 110,
                child: _TarjetaGestion(
                    key: const Key('portada_evolucion'),
                    carpeta: Carpeta.evolucion,
                    alPulsar: () => alAbrir(Carpeta.evolucion))),
            const SizedBox(height: 18),
          ],
        ),
      );
    });
  }
}

class _BuscadorRapido extends StatelessWidget {
  const _BuscadorRapido({required this.alPulsar});

  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('boton_buscar_alimentos'),
        borderRadius: BorderRadius.circular(18),
        onTap: alPulsar,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: ColoresApp.textoSecundario),
              SizedBox(width: 10),
              Expanded(
                child: Text('Buscar y analizar cualquier alimento',
                    style: TextStyle(color: ColoresApp.textoSecundario)),
              ),
              Icon(Icons.eco_rounded, color: Color(0xFF178A4C)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TituloZona extends StatelessWidget {
  const _TituloZona(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 12,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w800,
          color: Color(0xFFD6F5FF),
        ),
      ),
    );
  }
}

class _TarjetaGrande extends StatelessWidget {
  const _TarjetaGrande({
    super.key,
    required this.carpeta,
    required this.alto,
    required this.alPulsar,
  });

  final Carpeta carpeta;
  final double alto;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: alto,
      child: _CarpetaLuminosa(
        carpeta: carpeta,
        alPulsar: alPulsar,
        grande: true,
      ),
    );
  }
}

class _TarjetaDietaActual extends StatelessWidget {
  const _TarjetaDietaActual(
      {required this.titulo,
      required this.alPulsar,
      this.plan,
      this.compacta = false});

  final String titulo;
  final VoidCallback alPulsar;
  final Future<PlanMensual?>? plan;
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compacta ? 12 : 16),
      decoration: marcoLuminoso(
          context: context, acento: const Color(0xFFC4FF63), radio: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
              child: IconoCarpeta(
                  carpeta: Carpeta.dietaActual, tamano: compacta ? 66 : 86)),
          const SizedBox(height: 8),
          const Text(
            'DIETA ACTUAL',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
            ),
          ),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFD0F7AF),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: compacta ? 8 : 12),
          FutureBuilder<PlanMensual?>(
            future: plan,
            builder: (context, snap) {
              final p = snap.data;
              final (icono, color, texto) = p == null
                  ? (
                      Icons.schedule_rounded,
                      const Color(0xFFFFD36B),
                      'Pendiente de generar. Completa el perfil y pulsa '
                          'GENERAR DIETA dentro de la carpeta.'
                    )
                  : (
                      Icons.check_circle_rounded,
                      const Color(0xFF7FE0A6),
                      'Plan vigente · versión ${p.version} · '
                          '${p.kcalObjetivo} kcal/día · '
                          '${p.comidas.length} comidas'
                    );
              return Container(
                key: Key(p == null
                    ? 'estado_dieta_pendiente'
                    : 'estado_dieta_vigente'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(icono, color: color, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(texto,
                          style: const TextStyle(
                              color: Color(0xFFE2F2E8), fontSize: 12.5)),
                    ),
                  ],
                ),
              );
            },
          ),
          SizedBox(height: compacta ? 8 : 12),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [ColoresApp.naranjaBoton1, ColoresApp.naranjaBoton2],
              ),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x66FF7A1A),
                    blurRadius: 14,
                    offset: Offset(0, 6)),
              ],
            ),
            child: TextButton(
              key: const Key('portada_dietaActual'),
              onPressed: alPulsar,
              style: TextButton.styleFrom(
                minimumSize: Size.fromHeight(compacta ? 44 : 52),
                foregroundColor: const Color(0xFF2A1200),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
              ),
              child: const Text(
                'ABRIR DIETA ACTUAL',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaGestion extends StatelessWidget {
  const _TarjetaGestion(
      {super.key, required this.carpeta, required this.alPulsar});

  final Carpeta carpeta;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) =>
      _CarpetaLuminosa(carpeta: carpeta, alPulsar: alPulsar);
}

class _CarpetaLuminosa extends StatelessWidget {
  const _CarpetaLuminosa({
    required this.carpeta,
    required this.alPulsar,
    this.grande = false,
  });

  final Carpeta carpeta;
  final VoidCallback alPulsar;
  final bool grande;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: carpeta.titulo,
        onTap: alPulsar,
        excludeSemantics: true,
        child: CustomPaint(
          painter: _MarcoCarpeta(carpeta.colorClaro, carpeta.colorOscuro,
              intensidadLuminosidad(AmbienteVisual.de(context))),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(23),
              onTap: alPulsar,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 8, 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        child: IconoCarpeta(
                            carpeta: carpeta, tamano: grande ? 92 : 62),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      carpeta.titulo,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: grande ? 16 : 12,
                        height: 1.1,
                        shadows: const [
                          Shadow(color: Colors.black, blurRadius: 6)
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _MarcoCarpeta extends CustomPainter {
  const _MarcoCarpeta(this.acento, this.oscuro, this.brillo);
  final Color acento;
  final Color oscuro;
  final double brillo;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ruta = Path()
      ..moveTo(2, h - 24)
      ..lineTo(2, 35)
      ..quadraticBezierTo(2, 20, 18, 15)
      ..lineTo(w * .15, 4)
      ..quadraticBezierTo(w * .17, 2, w * .22, 2)
      ..lineTo(w * .34, 2)
      ..quadraticBezierTo(w * .39, 2, w * .42, 10)
      ..quadraticBezierTo(w * .45, 16, w * .50, 16)
      ..lineTo(w - 25, 16)
      ..quadraticBezierTo(w - 2, 16, w - 2, 39)
      ..lineTo(w - 2, h - 24)
      ..quadraticBezierTo(w - 2, h - 2, w - 25, h - 2)
      ..lineTo(25, h - 2)
      ..quadraticBezierTo(2, h - 2, 2, h - 24)
      ..close();
    final rect = Offset.zero & size;
    final luz = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Colors.white, acento, Colors.white, acento],
    ).createShader(rect);
    if (brillo > 0) {
      canvas.drawPath(
          ruta,
          Paint()
            ..color = acento.withValues(alpha: brillo)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    }
    canvas.drawPath(
        ruta,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -.45),
            radius: .84,
            colors: [
              oscuro,
              Color.lerp(oscuro, azulNutriapp, .69)!,
              azulNutriapp
            ],
          ).createShader(rect));
    canvas.drawPath(
        ruta,
        Paint()
          ..shader = luz
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
  }

  @override
  bool shouldRepaint(covariant _MarcoCarpeta oldDelegate) =>
      oldDelegate.acento != acento ||
      oldDelegate.oscuro != oscuro ||
      oldDelegate.brillo != brillo;
}

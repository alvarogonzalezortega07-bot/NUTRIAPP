import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/dieta/plan.dart';
import '../tema/carpetas.dart';
import '../widgets/icono_carpeta.dart';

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
      return DecoratedBox(
        decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.25), radius: 1.15, colors: [Color(0xFF176B91), Color(0xFF082E50), Color(0xFF04172B)])),
        child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _FondoNutricional())),
          ),
          ListView(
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
                      alto: esTableta ? 210 : 192,
                      alPulsar: () => alAbrir(Carpeta.perfil),
                    ),
                  ),
                  SizedBox(width: esTableta ? 20 : 12),
                  Expanded(
                    child: _TarjetaGrande(
                      key: const Key('portada_informes'),
                      carpeta: Carpeta.informes,
                      alto: esTableta ? 210 : 192,
                      alPulsar: () => alAbrir(Carpeta.informes),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (esTableta)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(children: [
                      for (final carpeta in [Carpeta.suplementacion, Carpeta.compra])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: SizedBox(height: 150, width: double.infinity,
                            child: _TarjetaGestion(key: Key('portada_${carpeta.name}'), carpeta: carpeta, alPulsar: () => alAbrir(carpeta))),
                        ),
                    ])),
                    const SizedBox(width: 18),
                    Expanded(flex: 2, child: _TarjetaDietaActual(
                      titulo: tituloDietaDelMes(fecha), plan: planDelMes,
                      alPulsar: () => alAbrir(Carpeta.dietaActual))),
                    const SizedBox(width: 18),
                    Expanded(child: Column(children: [
                      for (final carpeta in [Carpeta.misDietas, Carpeta.escaner])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: SizedBox(height: 150, width: double.infinity,
                            child: _TarjetaGestion(key: Key('portada_${carpeta.name}'), carpeta: carpeta, alPulsar: () => alAbrir(carpeta))),
                        ),
                    ])),
                  ],
                )
              else ...[
                _TarjetaDietaActual(titulo: tituloDietaDelMes(fecha), plan: planDelMes,
                    alPulsar: () => alAbrir(Carpeta.dietaActual)),
                const SizedBox(height: 18),
                GridView.count(
                  crossAxisCount: 2, shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 1.15,
                  children: [
                    for (final carpeta in [Carpeta.suplementacion, Carpeta.misDietas, Carpeta.compra, Carpeta.escaner])
                      _TarjetaGestion(key: Key('portada_${carpeta.name}'), carpeta: carpeta, alPulsar: () => alAbrir(carpeta)),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(height: 110, child: _TarjetaGestion(
                key: const Key('portada_evolucion'), carpeta: Carpeta.evolucion,
                alPulsar: () => alAbrir(Carpeta.evolucion))),
              const SizedBox(height: 18),
            ],
          ),
        ],
      ));
    });
  }
}

/// Fondo con formas suaves de temática nutricional (hojas y frutas) que no
/// compiten con el contenido.
class _FondoNutricional extends CustomPainter {
  const _FondoNutricional();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.fill;
    void hoja(Offset c, double l, double angulo, Color color) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(angulo);
      final camino = Path()
        ..moveTo(0, -l / 2)
        ..quadraticBezierTo(l * 0.42, 0, 0, l / 2)
        ..quadraticBezierTo(-l * 0.42, 0, 0, -l / 2);
      canvas.drawPath(camino, p..color = color);
      canvas.restore();
    }

    p.color = const Color(0x1F5ED38A);
    canvas.drawCircle(Offset(size.width * 0.92, 40), 110, p);
    p.color = const Color(0x1AFFB45C);
    canvas.drawCircle(Offset(size.width * 0.05, size.height * 0.55), 90, p);
    p.color = const Color(0x146AA8FF);
    canvas.drawCircle(Offset(size.width * 0.98, size.height * 0.78), 70, p);
    hoja(Offset(size.width * 0.80, 120), 70, math.pi / 5,
        const Color(0x245ED38A));
    hoja(Offset(size.width * 0.87, 150), 46, math.pi / 2.4,
        const Color(0x1F178A4C));
    hoja(Offset(size.width * 0.10, size.height * 0.92), 60, -math.pi / 6,
        const Color(0x1F5ED38A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
    return Semantics(
      button: true,
      label: carpeta.titulo,
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        elevation: 3,
        shadowColor: carpeta.colorOscuro.withValues(alpha: 0.35),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: alPulsar,
          child: Ink(
            height: alto,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: carpeta.degradadoVivo,
              border: Border.all(color: carpeta.colorClaro.withValues(alpha: 0.95), width: 2),
              boxShadow: [BoxShadow(color: carpeta.colorClaro.withValues(alpha: 0.55), blurRadius: 18, spreadRadius: 1)],
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconoCarpeta(
                      carpeta: carpeta, tamano: alto >= 200 ? 92 : 62),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        carpeta.titulo,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: carpeta.textoSobreColor,
                          fontWeight: FontWeight.w900,
                          fontSize: alto >= 200 ? 17 : 14,
                          height: 1.12,
                          shadows: _sombraTexto(carpeta),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        carpeta.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: carpeta.textoSobreColor.withValues(alpha: 0.9),
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TarjetaDietaActual extends StatelessWidget {
  const _TarjetaDietaActual(
      {required this.titulo, required this.alPulsar, this.plan});

  final String titulo;
  final VoidCallback alPulsar;
  final Future<PlanMensual?>? plan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF408C13), Color(0xFF215E08), Color(0xFF123B0A)],
        ),
        border: Border.all(color: const Color(0xFFA9FF48), width: 2),
        boxShadow: const [
          BoxShadow(
              color: Color(0x9979D51B), blurRadius: 20, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconoCarpeta(carpeta: Carpeta.dietaActual, tamano: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DIETA ACTUAL',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                          letterSpacing: 0.4),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      titulo,
                      style: const TextStyle(
                          color: Color(0xFFBFE8D2),
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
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
                key: Key(p == null ? 'estado_dieta_pendiente' : 'estado_dieta_vigente'),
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
          const SizedBox(height: 14),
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
                minimumSize: const Size.fromHeight(52),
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
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: carpeta.titulo,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        elevation: 3,
        shadowColor: carpeta.colorOscuro.withValues(alpha: 0.40),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: alPulsar,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: carpeta.degradadoVivo,
              border: Border.all(color: carpeta.colorClaro.withValues(alpha: 0.95), width: 2),
              boxShadow: [BoxShadow(color: carpeta.colorClaro.withValues(alpha: 0.55), blurRadius: 18, spreadRadius: 1)],
            ),
            child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconoCarpeta(carpeta: carpeta, tamano: 60),
                const SizedBox(height: 10),
                Text(
                  carpeta.titulo,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.2,
                    fontWeight: FontWeight.w900,
                    color: carpeta.textoSobreColor,
                    shadows: _sombraTexto(carpeta),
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
}

/// Sombra suave bajo el texto de los recuadros de color (legibilidad).
List<Shadow> _sombraTexto(Carpeta c) => c.textoSobreColor == Colors.white
    ? [Shadow(color: Colors.black.withValues(alpha: 0.30), blurRadius: 6, offset: const Offset(0, 1.5))]
    : const [];

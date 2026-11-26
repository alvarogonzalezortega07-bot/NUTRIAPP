import 'package:material_ui/material_ui.dart';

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
    required this.alAbrirAjustes,
    required this.fecha,
  });

  final ValueChanged<Carpeta> alAbrir;
  final VoidCallback alAbrirAjustes;
  final DateTime fecha;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, r) {
      final ancho = r.maxWidth;
      final esTableta = ancho >= 700;
      final relleno = esTableta ? 32.0 : 18.0;
      return ListView(
        padding: EdgeInsets.fromLTRB(relleno, 16, relleno, 24),
        children: [
          _Cabecera(alAbrirAjustes: alAbrirAjustes, esTableta: esTableta),
          const SizedBox(height: 18),
          const _TituloZona('MI INFORMACIÓN PERSONAL'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _TarjetaGrande(
                  carpeta: Carpeta.perfil,
                  subtitulo: 'Datos, objetivos y entrevista',
                  alto: esTableta ? 200 : 150,
                  alPulsar: () => alAbrir(Carpeta.perfil),
                ),
              ),
              SizedBox(width: esTableta ? 20 : 12),
              Expanded(
                child: _TarjetaGrande(
                  carpeta: Carpeta.informes,
                  subtitulo: 'Analíticas y estudios',
                  alto: esTableta ? 200 : 150,
                  alPulsar: () => alAbrir(Carpeta.informes),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _TarjetaDietaActual(
            titulo: tituloDietaDelMes(fecha),
            alPulsar: () => alAbrir(Carpeta.dietaActual),
          ),
          const SizedBox(height: 16),
          const _TituloZona('GESTIÓN Y SEGUIMIENTO'),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: esTableta ? 5 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: esTableta ? 0.95 : 1.0,
            children: [
              for (final c in Carpeta.gestion)
                _TarjetaGestion(carpeta: c, alPulsar: () => alAbrir(c)),
            ],
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'El informe completo estará disponible en la Fase 2.'),
              ),
            ),
            icon: const Icon(Icons.download_rounded),
            label: const Text('DESCARGAR INFORME NUTRICIONAL COMPLETO'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              side: BorderSide(color: Carpeta.perfil.colorOscuro, width: 2),
              foregroundColor: ColoresApp.texto,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ],
      );
    });
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.alAbrirAjustes, required this.esTableta});

  final VoidCallback alAbrirAjustes;
  final bool esTableta;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: esTableta ? 52 : 42,
          height: esTableta ? 52 : 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [Color(0xFF3CC27A), Color(0xFF0B8582)],
            ),
          ),
          child: const Icon(Icons.eco_rounded, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'NUTRIAPP',
            style: TextStyle(
              fontSize: esTableta ? 28 : 22,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: ColoresApp.texto,
            ),
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Ajustes',
          onPressed: alAbrirAjustes,
          icon: const Icon(Icons.settings_rounded),
        ),
      ],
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
          fontSize: 11.5,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: ColoresApp.textoSecundario,
        ),
      ),
    );
  }
}

class _TarjetaGrande extends StatelessWidget {
  const _TarjetaGrande({
    required this.carpeta,
    required this.subtitulo,
    required this.alto,
    required this.alPulsar,
  });

  final Carpeta carpeta;
  final String subtitulo;
  final double alto;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: carpeta.titulo,
      excludeSemantics: true,
      child: Material(
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        elevation: 6,
        shadowColor: carpeta.colorOscuro.withValues(alpha: 0.5),
        child: Ink(
          height: alto,
          decoration: BoxDecoration(gradient: carpeta.degradado),
          child: InkWell(
            onTap: alPulsar,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(carpeta.icono, color: Colors.white),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        carpeta.titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11.5),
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
  const _TarjetaDietaActual({required this.titulo, required this.alPulsar});

  final String titulo;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ColoresApp.dietaFondo1, ColoresApp.dietaFondo2],
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x660E2A21), blurRadius: 24, offset: Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconoCarpeta(carpeta: Carpeta.dietaActual, tamano: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DIETA ACTUAL',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 18),
                    ),
                    Text(
                      titulo,
                      style: const TextStyle(
                          color: Color(0xFFBFE3CF), fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Estado: pendiente de generar. Completa el perfil para preparar el plan.',
            style: TextStyle(color: Color(0xFFDDEFE4), fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [ColoresApp.naranjaBoton1, ColoresApp.naranjaBoton2],
              ),
            ),
            child: TextButton(
              onPressed: alPulsar,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: const Color(0xFF2A1200),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text(
                'ABRIR DIETA ACTUAL',
                style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaGestion extends StatelessWidget {
  const _TarjetaGestion({required this.carpeta, required this.alPulsar});

  final Carpeta carpeta;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: carpeta.titulo,
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        elevation: 2,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconoCarpeta(carpeta: carpeta),
                const SizedBox(height: 8),
                Text(
                  carpeta.titulo,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: ColoresApp.texto,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

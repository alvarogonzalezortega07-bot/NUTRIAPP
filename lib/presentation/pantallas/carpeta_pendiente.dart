import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';

/// Carpeta aún en desarrollo: cabecera temática animada y lo que incluirá.
/// Indica la fase del plan; nunca simula funciones inexistentes.
class PantallaCarpetaPendiente extends StatelessWidget {
  const PantallaCarpetaPendiente({
    super.key,
    required this.carpeta,
    required this.fase,
  });

  final Carpeta carpeta;
  final String fase;

  List<(IconData, String, String)> get _funciones => switch (carpeta) {
        Carpeta.informes => const [
            (
              Icons.upload_file_rounded,
              'Adjunta tus documentos',
              'PDF, Word e imágenes de analíticas e informes, de cualquier tamaño.',
            ),
            (
              Icons.memory_rounded,
              'IA local en el dispositivo',
              'Gemma 4 analiza por bloques documentos de 300–400 páginas en el propio teléfono, sin enviarlos a un servidor de IA.',
            ),
            (
              Icons.fact_check_rounded,
              'Valores con su fuente',
              'Cada dato extraído indica documento, fecha, página y unidad.',
            ),
            (
              Icons.summarize_rounded,
              'Síntesis clínica',
              'Resumen para tu perfil, la dieta y el informe completo.',
            ),
          ],
        Carpeta.suplementacion => const [
            (
              Icons.menu_book_rounded,
              'Fichas con evidencia',
              'Creatina, proteína, omega 3, vitaminas, minerales y electrolitos.',
            ),
            (
              Icons.event_repeat_rounded,
              'Evaluación mensual',
              'Vinculada a tu dieta vigente, analíticas y evolución.',
            ),
            (
              Icons.warning_amber_rounded,
              'Interacciones y precauciones',
              'Contraindicaciones y necesidad de supervisión profesional.',
            ),
            (
              Icons.block_rounded,
              'Sin recomendaciones automáticas',
              'Si no está indicada, se indica que no se recomienda suplementar.',
            ),
          ],
        Carpeta.evolucion => const [
            (
              Icons.monitor_weight_rounded,
              'Peso y medidas',
              'Registro con fecha, unidad, método y procedencia.',
            ),
            (
              Icons.show_chart_rounded,
              'Gráficas de tendencia',
              'Peso, perímetros y composición corporal mes a mes.',
            ),
            (
              Icons.upload_rounded,
              'Importar básculas e informes',
              'Datos de bioimpedancia con advertencias sobre estimaciones.',
            ),
            (
              Icons.timeline_rounded,
              'Proyecciones orientativas',
              'Sin garantizar resultados ni presentar estimaciones como certezas.',
            ),
          ],
        _ => const [],
      };

  @override
  Widget build(BuildContext context) {
    final f = _funciones;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
          orden: 0,
          child: CabeceraCarpeta(
            carpeta: carpeta,
            pie: ChipCabecera(
              icono: Icons.construction_rounded,
              texto: 'En desarrollo: $fase',
              carpeta: carpeta,
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < f.length; i++)
          Aparicion(
            orden: i + 1,
            child: Card(
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: carpeta.colorClaro.withValues(alpha: 0.5),
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: carpeta.degradadoAccesible,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: carpeta.colorOscuro.withValues(alpha: 0.30),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(f[i].$1, color: carpeta.textoSobreColor),
                ),
                title: Text(
                  f[i].$2,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(f[i].$3),
              ),
            ),
          ),
      ],
    );
  }
}

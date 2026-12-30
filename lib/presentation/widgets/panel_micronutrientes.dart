import 'package:material_ui/material_ui.dart';

import '../../domain/micronutrientes/cobertura.dart';
import '../tema/carpetas.dart';

String _n(double v) => (v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1))
    .replaceAll('.', ',');

/// Panel de vitaminas y minerales del plan (módulo 19).
class PanelMicronutrientes extends StatelessWidget {
  const PanelMicronutrientes({super.key, required this.coberturas});

  final List<Cobertura> coberturas;

  @override
  Widget build(BuildContext context) {
    final bajos =
        coberturas.where((c) => c.atencion || c.noVerificable).toList();
    return Card(
      key: const Key('panel_micronutrientes'),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFC371), Color(0xFFFF5F6D)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.science_rounded, color: Colors.white),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'VITAMINAS Y MINERALES DEL PLAN',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Media diaria estimada frente a las referencias EFSA',
              style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario),
            ),
            const SizedBox(height: 10),
            for (final c in coberturas) _Fila(c),
            if (bajos.isNotEmpty) ...[
              const Divider(height: 22),
              for (final c in bajos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    c.noVerificable
                        ? '${c.referencia.nombre}: no verificable con los datos del plan (faltan datos de sodio en algunos alimentos); la cifra es una cota inferior.'
                        : c.referencia.tipo == TipoReferencia.limite
                            ? '${c.referencia.nombre}: por encima del límite. Reduce sal y envasados.'
                            : '${c.referencia.nombre}: aporte bajo. Alimentos que lo aportan: '
                                '${c.fuentes.join(', ')}.',
                    key: Key('sugerencia_${c.referencia.clave}'),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
            const SizedBox(height: 6),
            const Text(
              'Estimación con los datos USDA de los alimentos del plan. Una ingesta '
              'baja no diagnostica una deficiencia: ante dudas, analítica y '
              'consulta profesional. La vitamina D también se obtiene con el sol.',
              style: TextStyle(
                fontSize: 11.5,
                color: ColoresApp.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.c);
  final Cobertura c;

  @override
  Widget build(BuildContext context) {
    final r = c.referencia;
    final pct = c.porcentaje;
    final limite = r.tipo == TipoReferencia.limite;
    final color = limite
        ? (pct > 100 ? const Color(0xFFC62828) : const Color(0xFF2E9D57))
        : pct >= 100
            ? const Color(0xFF2E9D57)
            : pct >= 80
                ? const Color(0xFF8BC34A)
                : pct >= 50
                    ? const Color(0xFFE3A008)
                    : const Color(0xFFD32F2F);
    return Padding(
      key: Key('cobertura_${r.clave}'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${r.nombre}${c.datosCompletos ? '' : ' *'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              // ARQ-22: cota inferior si faltan datos; rango si la
              // referencia depende de sexo/edad no conocidos.
              Flexible(
                child: Text(
                  c.porcentajeTexto,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontWeight: FontWeight.w900, color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (pct / 100).clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 9,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${_n(c.ingesta)} de ${_n(r.valor)} ${r.unidad} (${r.siglas})',
            style: const TextStyle(
              fontSize: 11.5,
              color: ColoresApp.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

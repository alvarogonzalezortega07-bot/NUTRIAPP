import 'package:material_ui/material_ui.dart';

import '../../domain/alimentos/valoracion.dart';
import '../tema/carpetas.dart';

/// Colores e iconos del veredicto (bueno / con moderación / ocasional).
extension EstiloVeredicto on Veredicto {
  Color get color => switch (this) {
        Veredicto.recomendable => const Color(0xFF178A4C),
        Veredicto.moderacion => const Color(0xFFD97A00),
        Veredicto.ocasional => const Color(0xFFC62828),
      };

  IconData get icono => switch (this) {
        Veredicto.recomendable => Icons.verified_rounded,
        Veredicto.moderacion => Icons.error_outline_rounded,
        Veredicto.ocasional => Icons.do_not_disturb_on_rounded,
      };
}

/// Resumen breve «¿es bueno o malo para la salud y por qué?», con semáforo
/// y motivos. Animado al aparecer.
class TarjetaValoracion extends StatelessWidget {
  const TarjetaValoracion({super.key, required this.valoracion});

  final ValoracionSalud valoracion;

  static const _nombres = {
    'grasa': 'Grasa',
    'saturada': 'Saturada',
    'azucares': 'Azúcares',
    'sal': 'Sal',
  };

  @override
  Widget build(BuildContext context) {
    final v = valoracion;
    final color = v.veredicto.color;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: child,
        ),
      ),
      child: Container(
        key: const Key('tarjeta_valoracion'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: 0.45), width: 1.6),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(v.veredicto.icono, color: color, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    v.resumen,
                    key: const Key('resumen_valoracion'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final e in v.semaforo.entries)
                  Expanded(child: _Luz(_nombres[e.key]!, e.value)),
              ],
            ),
            const SizedBox(height: 10),
            for (final m in v.motivos.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      m.positivo
                          ? Icons.add_circle_rounded
                          : Icons.remove_circle_rounded,
                      size: 18,
                      color: m.positivo
                          ? const Color(0xFF178A4C)
                          : const Color(0xFFC62828),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(m.texto)),
                  ],
                ),
              ),
            for (final n in v.notas)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'ⓘ $n',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ColoresApp.textoSecundario,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            const Text(
              ValoracionSalud.fuentes,
              style: TextStyle(
                fontSize: 10.5,
                color: ColoresApp.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Luz extends StatelessWidget {
  const _Luz(this.nombre, this.nivel);

  final String nombre;
  final Nivel nivel;

  @override
  Widget build(BuildContext context) {
    final (color, texto) = switch (nivel) {
      Nivel.bajo => (const Color(0xFF2E9D57), 'Bajo'),
      Nivel.medio => (const Color(0xFFE3A008), 'Medio'),
      Nivel.alto => (const Color(0xFFD32F2F), 'Alto'),
      Nivel.sinDato => (const Color(0xFF9E9E9E), 's/d'),
    };
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            nombre,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          Text(
            texto,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../application/suplementacion/servicio_suplementacion.dart';
import '../../domain/suplementacion/suplementos.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/vista_plan.dart';

/// Carpeta 4 — SUPLEMENTACIÓN: evaluación mensual vinculada a la dieta
/// vigente, con fichas, evidencia, dosis y precauciones.
class PantallaSuplementacion extends StatelessWidget {
  const PantallaSuplementacion({super.key, required this.servicio, required this.reloj});

  final ServicioSuplementacion servicio;
  final DateTime Function() reloj;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.suplementacion;
    return FutureBuilder<ResultadoSuplementacion>(
      future: servicio.evaluar(reloj()),
      builder: (context, s) {
        final r = s.data;
        if (r == null) return const Center(child: CircularProgressIndicator());
        final plan = r.plan;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Aparicion(
              orden: 0,
              child: CabeceraCarpeta(
                carpeta: c,
                subtitulo: plan == null
                    ? 'Evaluación mensual vinculada a tu dieta'
                    : 'Evaluación de ${tituloPlan(plan)}',
                pie: plan == null
                    ? null
                    : ChipCabecera(
                        icono: r.ningunoAValorar
                            ? Icons.verified_rounded
                            : Icons.health_and_safety_rounded,
                        texto: r.ningunoAValorar
                            ? 'No se recomienda suplementación adicional'
                            : '${r.evaluaciones.where((e) => e.estado == EstadoSuplemento.valorar).length} para valorar con un profesional',
                        carpeta: c),
              ),
            ),
            const SizedBox(height: 14),
            if (plan == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Genera la dieta del mes en DIETA ACTUAL para evaluar la '
                  'suplementación con tu plan y tu perfil.',
                  key: Key('suplementos_sin_plan'),
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              if (r.ningunoAValorar)
                const Aparicion(
                  orden: 1,
                  child: Card(
                    color: Color(0xFFE8F7EE),
                    child: ListTile(
                      key: Key('sin_suplementos'),
                      leading: Icon(Icons.verified_rounded, color: Color(0xFF178A4C)),
                      title: Text('No se recomienda suplementación adicional',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('Tu plan de este mes cubre las necesidades evaluadas.'),
                    ),
                  ),
                ),
              Builder(builder: (context) {
                final (clave, instruccion) = comentarioSuplementos(r.evaluaciones);
                return ComentarioIa(clave: clave, instruccion: instruccion);
              }),
              for (var i = 0; i < r.evaluaciones.length; i++)
                Aparicion(orden: i + 1, child: _Tarjeta(r.evaluaciones[i])),
              const SizedBox(height: 8),
              const Text(
                'NUTRIAPP no prescribe suplementos. Sin analíticas ni valoración '
                'profesional solo indica cuáles conviene valorar y por qué. Las '
                'analíticas de INFORMES CLÍNICOS se incorporarán a esta evaluación.',
                style: TextStyle(fontSize: 11, color: ColoresApp.textoSecundario),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.e);
  final Evaluacion e;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.suplementacion;
    final valorar = e.estado == EstadoSuplemento.valorar;
    final color = valorar ? const Color(0xFFD97A00) : const Color(0xFF178A4C);
    final f = e.ficha;
    return Card(
      key: Key('suplemento_${f.id}'),
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: (valorar ? color : c.colorClaro).withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(gradient: c.degradadoVivo, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.medication_rounded, color: Colors.white),
        ),
        title: Text(f.nombre, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text('${e.estado.etiqueta} · ${e.motivo}',
            style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12.5)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Apartado('Para qué sirve', f.utilidad),
          _Apartado('Dosis estudiada', f.dosis),
          _Apartado('Precauciones e interacciones', f.precauciones.map((p) => '• $p').join('\n')),
          _Apartado('Fuente', f.fuente),
        ],
      ),
    );
  }
}

class _Apartado extends StatelessWidget {
  const _Apartado(this.titulo, this.texto);
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo.toUpperCase(),
              style: const TextStyle(
                  fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w800,
                  color: ColoresApp.textoSecundario)),
          const SizedBox(height: 2),
          Text(texto),
        ]),
      );
}

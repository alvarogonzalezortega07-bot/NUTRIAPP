import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../application/clinico/servicio_clinico.dart';

/// Progreso real en la cabecera de INFORMES: solo mientras se analiza
/// («IA 12/92») o se prepara la IA local («IA 45 %»). Cuando todo
/// funciona no hay insignia ni espacio reservado.
class InsigniaIa extends StatefulWidget {
  const InsigniaIa({super.key, required this.servicio});

  final ServicioClinico servicio;

  @override
  State<InsigniaIa> createState() => _InsigniaIaState();
}

class _InsigniaIaState extends State<InsigniaIa> {
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.servicio.cambios.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servicio;
    final p = s.progreso;
    final prep = s.preparacionIa;
    if (p == null && prep == null) return const SizedBox.shrink();
    final texto = p != null ? 'IA ${p.pagina}/${p.total}' : 'IA $prep %';
    return Semantics(
      label: p != null
          ? 'Analizando folio ${p.pagina} de ${p.total}'
          : 'Preparando la IA local, $prep %',
      child: Container(
        key: const Key('insignia_ia'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

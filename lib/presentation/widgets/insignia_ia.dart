import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ai/motor_analisis.dart';
import '../../application/clinico/servicio_clinico.dart';

/// Indicador mínimo (esquina superior derecha de INFORMES): estado de la IA
/// y del cifrado en pocas letras. «IA ✓ · 🔒» cuando todo va bien; «IA 12/92»
/// mientras analiza; «IA 45 %» mientras se prepara.
class InsigniaIa extends StatefulWidget {
  const InsigniaIa({super.key, required this.servicio});

  final ServicioClinico servicio;

  @override
  State<InsigniaIa> createState() => _InsigniaIaState();
}

class _InsigniaIaState extends State<InsigniaIa> {
  StreamSubscription<void>? _sub;
  InfoIa? _ia;

  @override
  void initState() {
    super.initState();
    _actualizar();
    _sub = widget.servicio.cambios.listen((_) => _actualizar());
  }

  Future<void> _actualizar() async {
    final i = await widget.servicio.infoIa();
    if (mounted) setState(() => _ia = i);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servicio;
    final p = s.progreso;
    final prep = s.preparacionIa;
    final ok = _ia?.listaParaInferir == true;
    final texto = p != null
        ? 'IA ${p.pagina}/${p.total}'
        : prep != null
            ? 'IA $prep %'
            : ok
                ? 'IA ✓'
                : 'IA …';
    final modelo = _ia?.modelo ?? 'Gemma 4';
    return Tooltip(
      message: p != null
          ? '$modelo analizando «${p.documento}»: folio ${p.pagina} de ${p.total}. Datos cifrados (AES-256-GCM).'
          : '$modelo ${ok ? 'activa' : 'preparándose'} · datos cifrados en el dispositivo (AES-256-GCM)',
      child: Container(
        key: const Key('insignia_ia'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$texto · 🔒',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

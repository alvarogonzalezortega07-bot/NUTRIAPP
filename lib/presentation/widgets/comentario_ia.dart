import 'package:material_ui/material_ui.dart';

import '../../application/asistente/servicio_asistente.dart';

/// Da acceso al asistente Gemma en cualquier pantalla.
class AmbitoAsistente extends InheritedWidget {
  const AmbitoAsistente({super.key, required this.servicio, required super.child});

  final ServicioAsistente servicio;

  static ServicioAsistente? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmbitoAsistente>()?.servicio;

  @override
  bool updateShouldNotify(AmbitoAsistente old) => old.servicio != servicio;
}

/// Comentario breve de Gemma sobre datos ya calculados por el motor. Si la
/// IA no está lista, no muestra nada (sin avisos ni recuadros vacíos).
class ComentarioIa extends StatefulWidget {
  const ComentarioIa({super.key, required this.clave, required this.instruccion});

  final String clave;
  final String instruccion;

  @override
  State<ComentarioIa> createState() => _ComentarioIaState();
}

class _ComentarioIaState extends State<ComentarioIa> {
  Future<String?>? _texto;
  String? _clave;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cargar();
  }

  @override
  void didUpdateWidget(ComentarioIa old) {
    super.didUpdateWidget(old);
    if (old.clave != widget.clave) _cargar();
  }

  void _cargar() {
    if (_clave == widget.clave && _texto != null) return;
    _clave = widget.clave;
    _texto = AmbitoAsistente.de(context)?.comentar(widget.clave, widget.instruccion);
  }

  @override
  Widget build(BuildContext context) {
    final f = _texto;
    if (f == null) return const SizedBox.shrink();
    return FutureBuilder<String?>(
      future: f,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text('✨ Gemma está redactando…',
                style: TextStyle(fontSize: 11, color: Color(0xFF6B2FD1))),
          );
        }
        final t = s.data;
        if (t == null) return const SizedBox.shrink();
        return Container(
          key: Key('comentario_ia_${widget.clave}'),
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: const Color(0xFFF3F0FF),
            border: Border.all(color: const Color(0xFFD9CCFF)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('✨', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontSize: 13, height: 1.35)),
                const SizedBox(height: 4),
                const Text('Gemma 4 · orientativo, sobre datos validados por el motor',
                    style: TextStyle(fontSize: 10, color: Color(0xFF7A6BA8))),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../application/asistente/servicio_asistente.dart';
import 'estilo.dart';

/// Da acceso al asistente Gemma en cualquier pantalla.
class AmbitoAsistente extends InheritedWidget {
  const AmbitoAsistente({
    super.key,
    required this.servicio,
    required super.child,
  });

  final ServicioAsistente servicio;

  static ServicioAsistente? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmbitoAsistente>()?.servicio;

  @override
  bool updateShouldNotify(AmbitoAsistente old) => old.servicio != servicio;
}

/// Comentario breve y opcional de Gemma sobre datos ya calculados por el motor.
/// Construir o mostrar la pantalla no activa la IA: el usuario debe solicitarlo.
class ComentarioIa extends StatefulWidget {
  const ComentarioIa({
    super.key,
    required this.clave,
    required this.instruccion,
  });

  final String clave;
  final String instruccion;

  @override
  State<ComentarioIa> createState() => _ComentarioIaState();
}

class _ComentarioIaState extends State<ComentarioIa> {
  bool _solicitado = false;
  Future<String?>? _texto;

  @override
  void didUpdateWidget(ComentarioIa old) {
    super.didUpdateWidget(old);
    if (old.clave != widget.clave || old.instruccion != widget.instruccion) {
      _texto = null;
      _solicitado = false;
    }
  }

  void _consultar() {
    if (_solicitado) return;
    final servicio = AmbitoAsistente.de(context);
    if (servicio == null) return;
    setState(() {
      _solicitado = true;
      _texto = servicio.comentar(widget.clave, widget.instruccion);
    });
  }

  void _reintentar() {
    final servicio = AmbitoAsistente.de(context);
    if (servicio == null) return;
    setState(() {
      _solicitado = true;
      _texto = servicio.comentar(widget.clave, widget.instruccion);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_solicitado) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: Key('consultar_ia_${widget.clave}'),
          onPressed: _consultar,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Consultar a la IA local'),
        ),
      );
    }
    final f = _texto;
    if (f == null) return const SizedBox.shrink();
    return FutureBuilder<String?>(
      future: f,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Redactando…',
              style: TextStyle(
                  fontSize: 11, color: acentoTexto(const Color(0xFF6B2FD1))),
            ),
          );
        }
        final t = s.data;
        if (t == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Flexible(
                    child: Text('La IA local no está disponible ahora.')),
                TextButton(
                  onPressed: _reintentar,
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          );
        }
        return Padding(
          key: Key('comentario_ia_${widget.clave}'),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF8E5CFF), Color(0xFF4FA3FF)],
                  ),
                ),
                child: const Icon(Icons.auto_awesome_rounded,
                    size: 16, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        fondoSuave(const Color(0xFFF3EEFF)),
                        fondoSuave(const Color(0xFFEAF3FF)),
                      ],
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomRight: Radius.circular(20),
                      bottomLeft: Radius.circular(4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t,
                        style: const TextStyle(fontSize: 13, height: 1.35),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'IA local · orientativo, sobre datos validados por el motor',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorTextoPanelSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

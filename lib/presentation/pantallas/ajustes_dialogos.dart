import 'package:material_ui/material_ui.dart';

import '../widgets/estilo.dart';

/// RA3-UX-10/14: controles y diálogos de Ajustes con estado propio,
/// separados de la pantalla (que superaba el ratchet de tamaño QA-22).
int construccionesSliderIntensidad = 0;

/// Avatar de la cuenta (iniciales del nombre de Ajustes → General): abre
/// PERFIL NUTRICIONAL.
/// Diálogo de contraseña de copia (SEG-14): los controladores viven en el
/// estado del diálogo y se limpian y liberan al desmontarlo, nunca durante
/// la animación de cierre.
class DialogoContrasenaCopia extends StatefulWidget {
  const DialogoContrasenaCopia(
      {super.key, required this.nueva, required this.validar});

  final bool nueva;
  final String? Function(String, String) validar;

  @override
  State<DialogoContrasenaCopia> createState() => DialogoContrasenaCopiaState();
}

class DialogoContrasenaCopiaState extends State<DialogoContrasenaCopia> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;
  var _ver = false;

  @override
  void dispose() {
    _a.clear();
    _b.clear();
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nueva = widget.nueva;
    return AlertDialog(
      title: const Text('Contraseña de la copia'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (nueva)
              const Text(
                'Protege la copia con una contraseña de al menos 12 '
                'caracteres. Guárdala en lugar seguro: sin ella no se '
                'puede recuperar la copia.',
                style: TextStyle(fontSize: 13),
              ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('contrasena_copia'),
              controller: _a,
              obscureText: !_ver,
              autofillHints: [
                nueva ? AutofillHints.newPassword : AutofillHints.password,
              ],
              decoration: InputDecoration(
                labelText: 'Contraseña',
                suffixIcon: IconButton(
                  key: const Key('ojo_contrasena_copia'),
                  tooltip: _ver ? 'Ocultar contraseña' : 'Mostrar contraseña',
                  icon: Icon(_ver
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded),
                  onPressed: () => setState(() => _ver = !_ver),
                ),
              ),
            ),
            if (nueva) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('contrasena_copia_2'),
                controller: _b,
                obscureText: !_ver,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Repite la contraseña',
                ),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: const Key('error_contrasena'),
                  style: const TextStyle(color: Color(0xFFC62828)),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('confirmar_contrasena'),
          onPressed: () {
            final e = nueva
                ? widget.validar(_a.text, _b.text)
                : (_a.text.isEmpty ? 'Escribe la contraseña.' : null);
            if (e != null) {
              setState(() => _error = e);
            } else {
              Navigator.pop(context, _a.text);
            }
          },
          child: const Text('Aceptar'),
        ),
      ],
    );
  }
}

/// RA3-UX-10: slider de intensidad con estado LOCAL. Antes cada paso
/// del arrastre hacía setState de toda la pantalla de Ajustes (diez
/// paneles); ahora solo se reconstruye este control y se guarda al
/// soltar, como antes.
class SliderIntensidad extends StatefulWidget {
  const SliderIntensidad(
      {super.key, required this.valor, required this.alSoltar});

  final double valor;
  final ValueChanged<double> alSoltar;

  @override
  State<SliderIntensidad> createState() => SliderIntensidadState();
}

class SliderIntensidadState extends State<SliderIntensidad> {
  double? _enCurso;

  @override
  Widget build(BuildContext context) {
    construccionesSliderIntensidad++;
    final valor = _enCurso ?? widget.valor;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      decoration: decoracionCristal(neonCian, radio: 14),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.wb_sunny_outlined,
                color: Color(0xFF0E4FB8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Intensidad de efectos luminosos',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colorTextoPanel,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: decoracionValor(),
                child: Text(
                  '${(valor * 100).round()} %',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          Slider(
            key: const Key('ajuste_intensidad'),
            value: valor,
            divisions: 20,
            onChanged: (x) => setState(() => _enCurso = x),
            onChangeEnd: (x) {
              setState(() => _enCurso = null);
              widget.alSoltar(x);
            },
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Suave',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Intenso',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// RA3-UX-14: diálogos con controladores propios que se liberan en
/// dispose (antes se creaban en el método, se limpiaban el texto pero
/// nunca se disponían: fuga por cada apertura).
class DialogoFraseDrive extends StatefulWidget {
  const DialogoFraseDrive({super.key, required this.crear});
  final bool crear;

  @override
  State<DialogoFraseDrive> createState() => DialogoFraseDriveState();
}

class DialogoFraseDriveState extends State<DialogoFraseDrive> {
  final _a = TextEditingController();
  final _b = TextEditingController();

  @override
  void dispose() {
    _a.clear();
    _b.clear();
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final crear = widget.crear;
    return AlertDialog(
      title: Text(crear ? 'Frase de la copia en Drive' : 'Tu frase de copia'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            crear
                ? 'Elige una frase de al menos 12 caracteres. Cifra tu '
                    'copia en Drive: sin ella no se puede recuperar, ni '
                    'con tu cuenta Google. No es tu contraseña de '
                    'acceso local ni la de la copia exportada.'
                : 'Escribe la frase con la que cifraste tu copia en Drive.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('frase_drive'),
            controller: _a,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(
              labelText: 'Frase de la copia en Drive',
            ),
          ),
          if (crear) ...[
            const SizedBox(height: 8),
            TextField(
              key: const Key('frase_drive_2'),
              controller: _b,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'Repite la frase',
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('confirmar_frase_drive'),
          onPressed: () {
            if (_a.text.length < 12 || (crear && _a.text != _b.text)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Usa al menos 12 caracteres y repite la misma frase.',
                  ),
                ),
              );
              return;
            }
            Navigator.pop(context, _a.text);
          },
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}

class DialogoConfirmarBorrado extends StatefulWidget {
  const DialogoConfirmarBorrado(
      {super.key, required this.titulo, required this.texto});
  final String titulo;
  final String texto;

  @override
  State<DialogoConfirmarBorrado> createState() =>
      DialogoConfirmarBorradoState();
}

class DialogoConfirmarBorradoState extends State<DialogoConfirmarBorrado> {
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.texto),
            const SizedBox(height: 12),
            TextField(
              key: const Key('confirmar_borrar_texto'),
              controller: _campo,
              decoration: const InputDecoration(
                labelText: 'Escribe BORRAR para confirmar',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_borrado'),
            onPressed: () =>
                Navigator.pop(context, _campo.text.trim() == 'BORRAR'),
            child: const Text('Borrar'),
          ),
        ],
      );
}

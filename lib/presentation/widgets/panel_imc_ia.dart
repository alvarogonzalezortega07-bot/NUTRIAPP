import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../application/perfil/interpretacion_imc.dart';
import '../../domain/motor/modelos.dart';
import 'estilo.dart';

/// PERFIL: IMC calculado por el motor (fórmula OMS) y, debajo, su
/// interpretación contextual por Gemma con fecha. La IA nunca cambia la
/// cifra; si los datos cambian, el análisis se marca como desactualizado y
/// se renueva con un toque, en segundo plano, sin bloquear la pantalla.
class PanelImcIa extends StatefulWidget {
  const PanelImcIa({super.key, required this.servicio, required this.color});

  final ServicioInterpretacionImc servicio;
  final Color color;

  @override
  State<PanelImcIa> createState() => _PanelImcIaState();
}

class _PanelImcIaState extends State<PanelImcIa> {
  EstadoInterpretacion? _estado;
  bool _analizando = false;
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    try {
      final e = await widget.servicio.estado();
      if (!mounted) return;
      setState(() => _estado = e);
      // Sin análisis automático al entrar: cargar Gemma (3,7 GB) mientras
      // se rellenan los campos ralentizaba PERFIL. Si está desactualizado se
      // indica y se renueva con un toque en «Actualizar análisis».
    } on Object {
      if (mounted) setState(() => _fallo = true);
    }
  }

  Future<void> _analizar() async {
    setState(() {
      _analizando = true;
      _fallo = false;
    });
    final i = await widget.servicio.analizar().catchError((Object _) => null);
    if (!mounted) return;
    setState(() {
      _analizando = false;
      _fallo = i == null;
    });
    await _cargar();
  }

  static String _fecha(DateTime f) =>
      '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year} '
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final e = _estado;
    final c = widget.color;
    final texto = colorTextoPanel;
    if (e == null) {
      return PanelConfort(
        titulo: 'IMC y análisis de la IA',
        icono: Icons.speed_rounded,
        color: c,
        // Si la lectura falla no se queda una barra de carga infinita.
        child: _fallo
            ? Row(
                children: [
                  Expanded(
                    child: Text(
                      'No se pudo leer el perfil ahora mismo; tus datos no se han tocado.',
                      style: TextStyle(
                          fontSize: 12,
                          color: acentoTexto(const Color(0xFF9E1F4B))),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => _fallo = false);
                      unawaited(_cargar());
                    },
                    child: const Text('Reintentar'),
                  ),
                ],
              )
            : const LinearProgressIndicator(minHeight: 3),
      );
    }
    final r = e.imc.resultado;
    final i = e.interpretacion;
    return PanelConfort(
      key: const Key('panel_imc_ia'),
      titulo: 'IMC y análisis de la IA',
      subtitulo: 'Cálculo exacto del motor · interpretación de la IA local',
      icono: Icons.speed_rounded,
      color: c,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r == null)
            Text(
              e.imc.motivo ?? 'Faltan datos para calcular el IMC.',
              key: const Key('imc_falta'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF8A4A00),
              ),
            )
          else
            Text.rich(
              key: const Key('imc_canonico'),
              TextSpan(
                children: [
                  TextSpan(
                    text: 'IMC ${r.texto} kg/m² · ${r.categoria.etiqueta}\n',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: _colorCategoria(r.categoria),
                    ),
                  ),
                  TextSpan(
                    text:
                        'Peso ${r.pesoKg.toStringAsFixed(1).replaceAll('.', ',')} kg / '
                        '(${(r.alturaCm / 100).toStringAsFixed(2).replaceAll('.', ',')} m)² · fórmula OMS. '
                        'Solo usa peso y altura: no distingue músculo y grasa.',
                    style: TextStyle(fontSize: 12, color: texto),
                  ),
                ],
              ),
            ),
          const Divider(height: 18),
          if (_analizando)
            const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'La IA local está analizando tu perfil en el dispositivo… puedes seguir usando la app.',
                  ),
                ),
              ],
            )
          else if (i != null) ...[
            Row(
              children: [
                Icon(
                  e.actualizada
                      ? Icons.verified_rounded
                      : Icons.history_rounded,
                  size: 18,
                  color: e.actualizada
                      ? const Color(0xFF1E9E1A)
                      : const Color(0xFFE2780B),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    e.actualizada
                        ? 'Análisis del ${_fecha(i.fecha)}'
                        : 'Análisis del ${_fecha(i.fecha)} · DESACTUALIZADO: tus datos han cambiado',
                    key: const Key('imc_ia_fecha'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: e.actualizada ? texto : const Color(0xFF8A4A00),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: e.actualizada ? 1 : 0.6,
              child: Text(
                i.texto,
                key: const Key('imc_ia_texto'),
                style: TextStyle(height: 1.35, color: texto),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Estimación orientativa de la IA: revísala con un profesional sanitario.',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: colorTextoPanelSecundario,
              ),
            ),
          ] else
            Text(
              'Aún no hay análisis de la IA.',
              style: TextStyle(color: texto),
            ),
          if (!_analizando && e.faltan.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final f in e.faltan)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '• ${f.mensaje}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorTextoPanelSecundario,
                  ),
                ),
              ),
          ],
          if (_fallo && !_analizando)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'La IA no dio una respuesta válida; el IMC sigue calculado. Puedes reintentarlo.',
                style: TextStyle(
                    fontSize: 12, color: acentoTexto(const Color(0xFF9E1F4B))),
              ),
            ),
          if (e.puedeAnalizar && !_analizando)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('boton_imc_ia'),
                onPressed: _analizar,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(
                  i == null ? 'Analizar con IA' : 'Actualizar análisis',
                ),
              ),
            ),
        ],
      ),
    );
  }

  static Color _colorCategoria(CategoriaImc c) => switch (c) {
        CategoriaImc.normopeso => const Color(0xFF1E9E1A),
        CategoriaImc.sobrepeso => const Color(0xFFE2780B),
        CategoriaImc.obesidad => const Color(0xFFD62B3B),
        CategoriaImc.bajoPeso => const Color(0xFF1252C4),
      };
}

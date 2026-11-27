import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ai/motor_analisis.dart';
import '../../application/clinico/servicio_clinico.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../tema/carpetas.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/resumen_clinico.dart';

/// INFORMES CLÍNICOS PERSONALES: el usuario solo adjunta documentos. Gemma 4
/// lee todos los folios, los clasifica sola (sin carpetas visibles) y la
/// app genera el resumen visual con lo analizado.
class PantallaInformesClinicos extends StatefulWidget {
  const PantallaInformesClinicos({super.key, required this.servicio});

  final ServicioClinico servicio;

  @override
  State<PantallaInformesClinicos> createState() => _PantallaInformesClinicosState();
}

class _PantallaInformesClinicosState extends State<PantallaInformesClinicos> {
  PerfilClinico? _perfil;
  (String, DateTime)? _narrativa;
  InfoIa? _ia;
  bool _guardando = false;
  List<String> _errores = const [];
  StreamSubscription<void>? _sub;

  ServicioClinico get _s => widget.servicio;

  @override
  void initState() {
    super.initState();
    _cargar();
    _sub = _s.cambios.listen((_) => _cargar());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _cargar() async {
    final p = await _s.perfil();
    final n = await _s.narrativa();
    final ia = await _s.infoIa();
    if (!mounted) return;
    setState(() {
      _perfil = p;
      _narrativa = n;
      _ia = ia;
    });
  }

  /// Adjuntar es inmediato: se cifra y guarda cada archivo y el análisis
  /// sigue en segundo plano aunque cambies de pantalla.
  Future<void> _adjuntar() async {
    final sel = _s.selector;
    if (sel == null) return;
    final archivos = await sel.elegir();
    if (archivos.isEmpty || !mounted) return;
    setState(() {
      _guardando = true;
      _errores = const [];
    });
    final errores = await _s.adjuntar(archivos);
    if (!mounted) return;
    setState(() {
      _guardando = false;
      _errores = errores;
    });
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final p = _perfil;
    if (p == null) return const Center(child: CircularProgressIndicator());
    final ia = _ia;
    final preparando = _s.preparacionIa;
    final progreso = _s.progreso;
    final pendientes =
        p.documentos.where((d) => d.estado != EstadoAnalisis.analizado).length;
    final avisos = [..._errores, ..._s.avisos];
    var orden = 0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
            orden: orden++,
            child: _BotonAdjuntar(alPulsar: _guardando ? null : _adjuntar, guardando: _guardando)),
        if (progreso != null) ...[
          const SizedBox(height: 8),
          _LineaEstado(
              key: const Key('progreso_analisis'),
              texto: 'Analizando «${progreso.documento}» · folio ${progreso.pagina}/${progreso.total}',
              valor: progreso.total == 0 ? null : progreso.pagina / progreso.total),
        ] else if (preparando != null && pendientes > 0) ...[
          const SizedBox(height: 8),
          _LineaEstado(
              key: const Key('tarjeta_preparando_ia'),
              texto: 'Preparando Gemma 4 · $preparando % · $pendientes en cola',
              valor: preparando / 100),
        ],
        for (final a in avisos) ...[
          const SizedBox(height: 6),
          Text(a,
              key: const Key('aviso_informes'),
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFB45F00))),
        ],
        const SizedBox(height: 16),
        if (p.resultados.isEmpty && p.ajustes.isEmpty && p.diagnosticos.isEmpty)
          ResumenClinicoVacio(
              mensaje: p.vacio
                  ? 'Adjunta analíticas o informes: aquí verás tu resumen.'
                  : pendientes > 0
                      ? 'Tu resumen aparecerá aquí al terminar el análisis.'
                      : 'Sin datos con repercusión nutricional.')
        else
          ResumenClinicoVisual(perfil: p, narrativa: _narrativa),
        if (!p.vacio) ...[
          const SizedBox(height: 16),
          _Documentos(
            documentos: p.documentos,
            enCurso: progreso?.documento,
            alBorrar: (d) async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('¿Eliminar este documento?'),
                  content: Text('Se borrará «${d.nombre}» y todo lo extraído de él.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                    FilledButton(
                        key: const Key('confirmar_borrar_documento'),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Eliminar')),
                  ],
                ),
              );
              if (ok == true) await _s.borrar(d.id);
            },
            alReanalizar: (d) => _s.reanalizar(d.id),
            iaLista: ia?.estado == EstadoIa.lista,
          ),
        ],
      ],
    );
  }
}

class _BotonAdjuntar extends StatelessWidget {
  const _BotonAdjuntar({required this.alPulsar, this.guardando = false});
  final VoidCallback? alPulsar;
  final bool guardando;

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.informes;
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: c.degradadoVivo,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: c.colorOscuro.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        ),
        child: InkWell(
          key: const Key('boton_adjuntar'),
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              if (guardando)
                const SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
              else
                const Icon(Icons.upload_file_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(guardando ? 'GUARDANDO Y CIFRANDO…' : 'ADJUNTAR DOCUMENTOS',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5)),
                  const SizedBox(height: 2),
                  const Text('PDF, fotos, Word o texto',
                      style: TextStyle(color: Colors.white, fontSize: 11.5)),
                ]),
              ),
              const Icon(Icons.add_circle_rounded, color: Colors.white, size: 24),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Una sola línea con barra fina: lo que hace la IA, sin ocupar pantalla.
class _LineaEstado extends StatelessWidget {
  const _LineaEstado({super.key, required this.texto, required this.valor});
  final String texto;
  final double? valor;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: ColoresApp.textoSecundario)),
          const SizedBox(height: 4),
          LinearProgressIndicator(
              value: valor, minHeight: 3, borderRadius: BorderRadius.circular(3)),
        ],
      );
}

class _Documentos extends StatelessWidget {
  const _Documentos({
    required this.documentos,
    required this.enCurso,
    required this.alBorrar,
    required this.alReanalizar,
    required this.iaLista,
  });

  final List<DocumentoClinico> documentos;
  final String? enCurso;
  final void Function(DocumentoClinico) alBorrar;
  final void Function(DocumentoClinico) alReanalizar;
  final bool iaLista;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: const Key('lista_documentos'),
          leading: const Icon(Icons.folder_special_rounded, color: Color(0xFF2F46D6)),
          title: Text('Documentos analizados (${documentos.length})',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: const Text('Clasificados automáticamente por la IA'),
          children: [
            for (final d in documentos)
              ListTile(
                key: Key('documento_${d.id}'),
                title: Text(d.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text([
                  d.tipo.etiqueta,
                  '${d.paginasAnalizadas}/${d.paginas} folios',
                  switch (d.estado) {
                    EstadoAnalisis.analizado => 'analizado${d.motor == null ? '' : ' con ${d.motor}'}',
                    EstadoAnalisis.pendiente => d.nombre == enCurso ? 'analizando ahora' : 'en cola',
                    EstadoAnalisis.sinIa => 'en cola (preparando la IA)',
                    EstadoAnalisis.error => 'análisis detenido: pulsa ↻',
                  },
                ].join(' · ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (d.estado == EstadoAnalisis.error && iaLista)
                    IconButton(
                      tooltip: 'Analizar de nuevo',
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: () => alReanalizar(d),
                    ),
                  IconButton(
                    key: Key('borrar_${d.id}'),
                    tooltip: 'Eliminar',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => alBorrar(d),
                  ),
                ]),
              ),
          ],
        ),
      );
}

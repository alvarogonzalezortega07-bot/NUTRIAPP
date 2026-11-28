import '../widgets/procesamiento.dart';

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
  State<PantallaInformesClinicos> createState() =>
      _PantallaInformesClinicosState();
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
            child: _BotonAdjuntar(
                alPulsar: _guardando ? null : _adjuntar,
                guardando: _guardando)),
        if (!p.vacio) ...[
          const SizedBox(height: 10),
          _Documentos(
            documentos: p.documentos,
            progreso: progreso,
            preparando: preparando,
            alBorrar: (d) async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('¿Eliminar este documento?'),
                  content: Text(
                      'Se borrará «${d.nombre}» y todo lo extraído de él.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancelar')),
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
            alAbrir: (d) => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => _VisorDocumento(documento: d, servicio: _s),
            )),
            iaLista: ia?.estado == EstadoIa.lista,
          ),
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
            BoxShadow(
                color: c.colorOscuro.withValues(alpha: 0.4),
                blurRadius: 18,
                offset: const Offset(0, 8)),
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
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 3))
              else
                const Icon(Icons.upload_file_rounded,
                    color: Colors.white, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          guardando
                              ? 'GUARDANDO Y CIFRANDO…'
                              : 'ADJUNTAR DOCUMENTOS',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              letterSpacing: 0.5)),
                      const SizedBox(height: 2),
                      const Text('PDF, fotos, Word o texto',
                          style:
                              TextStyle(color: Colors.white, fontSize: 11.5)),
                    ]),
              ),
              const Icon(Icons.add_circle_rounded,
                  color: Colors.white, size: 24),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Documentos extends StatelessWidget {
  const _Documentos({
    required this.documentos,
    required this.progreso,
    required this.preparando,
    required this.alBorrar,
    required this.alReanalizar,
    required this.alAbrir,
    required this.iaLista,
  });

  final List<DocumentoClinico> documentos;
  final ProgresoAnalisis? progreso;
  final int? preparando;
  final void Function(DocumentoClinico) alBorrar;
  final void Function(DocumentoClinico) alReanalizar;
  final void Function(DocumentoClinico) alAbrir;
  final bool iaLista;

  static IconData _icono(TipoDocumento t) => switch (t) {
        TipoDocumento.analitica => Icons.science_rounded,
        TipoDocumento.informeMedico => Icons.description_rounded,
        TipoDocumento.prescripcion => Icons.medication_rounded,
        TipoDocumento.alergologia => Icons.no_food_rounded,
        TipoDocumento.pruebaImagen => Icons.image_search_rounded,
        TipoDocumento.composicionCorporal => Icons.monitor_weight_rounded,
        TipoDocumento.otro => Icons.insert_drive_file_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final esperando = documentos
        .where((d) =>
            d.estado == EstadoAnalisis.sinIa ||
            d.estado == EstadoAnalisis.pendiente)
        .map((d) => d.id)
        .toList();
    return Column(
      key: const Key('lista_documentos'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in documentos)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Icon(_icono(d.tipo),
                            size: 20, color: const Color(0xFF2F46D6)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.nombre,
                                    key: Key('documento_${d.id}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5)),
                                Text('${d.tipo.etiqueta} · ${d.paginas} folios',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: ColoresApp.textoSecundario)),
                              ]),
                        ),
                        IconButton(
                          key: Key('ver_original_${d.id}'),
                          tooltip: 'Ver documento original',
                          icon: const Icon(Icons.visibility_outlined, size: 20),
                          onPressed: () => alAbrir(d),
                        ),
                        if (d.estado == EstadoAnalisis.error && iaLista)
                          IconButton(
                            tooltip: 'Reanudar el análisis',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.refresh_rounded, size: 20),
                            onPressed: () => alReanalizar(d),
                          ),
                        IconButton(
                          key: Key('borrar_${d.id}'),
                          tooltip: 'Eliminar',
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 20),
                          onPressed: () => alBorrar(d),
                        ),
                      ]),
                      // Aviso SOLO mientras se analiza (o espera a la IA).
                      if (progreso != null &&
                          progreso!.documento == d.nombre &&
                          d.estado != EstadoAnalisis.analizado)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(30, 2, 8, 4),
                          child: EstadoProcesamiento(
                              key: const Key('progreso_analisis'),
                              fase:
                                  'Gemma está analizando · folio ${progreso!.pagina}/${progreso!.total}',
                              progreso: progreso!.total == 0
                                  ? null
                                  : progreso!.pagina / progreso!.total),
                        )
                      else if (preparando != null &&
                          esperando.isNotEmpty &&
                          esperando.first == d.id)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(30, 2, 8, 4),
                          child: EstadoProcesamiento(
                              key: const Key('tarjeta_preparando_ia'),
                              fase:
                                  'Preparando Gemma 4 · $preparando % (solo la primera vez)',
                              progreso: preparando! / 100),
                        )
                      else if (d.estado == EstadoAnalisis.analizado)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(30, 2, 8, 4),
                          child: Row(key: Key('analizado_${d.id}'), children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                  color: const Color(0xFFE6F6EC),
                                  borderRadius: BorderRadius.circular(10)),
                              child: const Text('Analizado ✅',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF14663C))),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                  '${d.hallazgos.length} ${d.hallazgos.length == 1 ? 'dato extraído' : 'datos extraídos'}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: ColoresApp.textoSecundario)),
                            ),
                          ]),
                        )
                      else if (d.estado == EstadoAnalisis.error)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(30, 0, 8, 4),
                          child: Text('Análisis detenido: se reanudará solo',
                              style: TextStyle(
                                  fontSize: 11, color: Color(0xFFB45F00))),
                        ),
                    ]),
              ),
            ),
          ),
      ],
    );
  }
}

class _VisorDocumento extends StatefulWidget {
  const _VisorDocumento({required this.documento, required this.servicio});

  final DocumentoClinico documento;
  final ServicioClinico servicio;

  @override
  State<_VisorDocumento> createState() => _VisorDocumentoState();
}

class _VisorDocumentoState extends State<_VisorDocumento> {
  late final _original = widget.servicio.abrirOriginal(widget.documento);
  Future<PaginaDocumento>? _folio;
  int _indice = 0;

  void _ir(DocumentoAbierto documento, int indice) {
    setState(() {
      _indice = indice;
      _folio = documento.pagina(indice);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.documento.nombre)),
        body: FutureBuilder<DocumentoAbierto?>(
          future: _original,
          builder: (context, estado) {
            if (estado.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final documento = estado.data;
            if (estado.hasError || documento == null || documento.total == 0) {
              return const Center(
                  child: Text('No se pudo abrir el documento original.'));
            }
            _folio ??= documento.pagina(_indice);
            return Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Folio anterior',
                      onPressed: _indice > 0
                          ? () => _ir(documento, _indice - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('Folio ${_indice + 1} de ${documento.total}'),
                    IconButton(
                      tooltip: 'Folio siguiente',
                      onPressed: _indice + 1 < documento.total
                          ? () => _ir(documento, _indice + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Expanded(
                  child: FutureBuilder<PaginaDocumento>(
                    key: ValueKey(_indice),
                    future: _folio,
                    builder: (context, estadoFolio) {
                      if (estadoFolio.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final folio = estadoFolio.data;
                      if (folio == null) {
                        return const Center(
                            child: Text('No se pudo leer este folio.'));
                      }
                      if (folio.imagen case final imagen?) {
                        return InteractiveViewer(
                          child: Center(child: Image.memory(imagen)),
                        );
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(18),
                        child: SelectableText(
                            folio.texto ?? 'Folio sin contenido visible.'),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      );
}

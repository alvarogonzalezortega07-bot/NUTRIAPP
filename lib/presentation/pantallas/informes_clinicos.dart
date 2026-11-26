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
  ProgresoAnalisis? _progreso;
  int? _descarga;
  String? _aviso;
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

  Future<void> _seguir(Stream<ProgresoAnalisis> s) async {
    await for (final p in s) {
      if (!mounted) return;
      setState(() => _progreso = p.fin ? null : p);
      if (p.fin && p.error != null) setState(() => _aviso = '«${p.documento}»: ${p.error}');
    }
    await _cargar();
  }

  Future<void> _adjuntar() async {
    final sel = _s.selector;
    if (sel == null) return;
    final archivos = await sel.elegir();
    if (archivos.isEmpty || !mounted) return;
    setState(() => _aviso = null);
    for (final a in archivos) {
      await _seguir(_s.adjuntar(a));
    }
    if (!mounted) return;
    if ((_ia?.estado ?? EstadoIa.noDisponible) != EstadoIa.lista) {
      setState(() => _aviso = 'Documentos guardados y cifrados. Se analizarán en cuanto '
          'la IA local esté activa.');
    }
  }

  Future<void> _instalarIa() async {
    setState(() => _descarga = 0);
    try {
      await for (final p in _s.instalarIa()) {
        if (mounted) setState(() => _descarga = p);
      }
    } on Object catch (e) {
      if (mounted) setState(() => _aviso = 'La descarga no se completó: $e');
    }
    if (!mounted) return;
    setState(() => _descarga = null);
    await _cargar();
    if (_ia?.estado == EstadoIa.lista) await _seguir(_s.analizarPendientes());
  }

  @override
  Widget build(BuildContext context) {
    const c = Carpeta.informes;
    final p = _perfil;
    if (p == null) return const Center(child: CircularProgressIndicator());
    final ia = _ia;
    final pendientes =
        p.documentos.where((d) => d.estado != EstadoAnalisis.analizado).length;
    var orden = 0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
          orden: orden++,
          child: CabeceraCarpeta(
            carpeta: c,
            subtitulo: p.vacio
                ? 'Adjunta tus analíticas e informes: la IA hace el resto'
                : '${p.documentos.length} documentos · todo cifrado en tu dispositivo',
            pie: Wrap(spacing: 8, runSpacing: 8, children: [
              ChipCabecera(
                  icono: Icons.memory_rounded,
                  texto: switch (ia?.estado) {
                    EstadoIa.lista => '${ia!.modelo} activa',
                    EstadoIa.descargando => 'Descargando ${ia!.modelo}',
                    EstadoIa.noInstalada => '${ia!.modelo} sin activar',
                    EstadoIa.error => 'IA con incidencia',
                    _ => 'IA local en la app Android',
                  },
                  carpeta: c),
              const ChipCabecera(icono: Icons.lock_rounded, texto: 'Cifrado AES-256', carpeta: c),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Aparicion(orden: orden++, child: _BotonAdjuntar(alPulsar: _progreso == null ? _adjuntar : null)),
        if (_progreso != null) ...[
          const SizedBox(height: 12),
          _TarjetaProgreso(p: _progreso!),
        ],
        if (ia != null && (ia.estado == EstadoIa.noInstalada || ia.estado == EstadoIa.descargando || _descarga != null)) ...[
          const SizedBox(height: 12),
          _TarjetaIa(ia: ia, descarga: _descarga ?? ia.progreso, alInstalar: _descarga == null ? _instalarIa : null),
        ],
        if (_aviso != null) ...[
          const SizedBox(height: 12),
          Card(
            key: const Key('aviso_informes'),
            color: const Color(0xFFFFF4E0),
            child: Padding(padding: const EdgeInsets.all(12), child: Text(_aviso!)),
          ),
        ],
        const SizedBox(height: 16),
        if (p.resultados.isEmpty && p.ajustes.isEmpty && p.diagnosticos.isEmpty)
          ResumenClinicoVacio(
              mensaje: p.vacio
                  ? 'Aún no hay informes. Adjunta analíticas, informes médicos, '
                      'tratamientos o pruebas en PDF, foto, Word o texto: Gemma 4 '
                      'leerá todos los folios y aquí verás tu resumen visual.'
                  : pendientes > 0
                      ? 'Tienes $pendientes documentos esperando el análisis de la IA.'
                      : 'Los documentos analizados no contienen datos con repercusión '
                          'nutricional.')
        else
          ResumenClinicoVisual(perfil: p, narrativa: _narrativa),
        if (!p.vacio) ...[
          const SizedBox(height: 16),
          _Documentos(
            documentos: p.documentos,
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
            alReanalizar: (d) => _seguir(_s.reanalizar(d.id)),
            iaLista: ia?.estado == EstadoIa.lista,
          ),
        ],
      ],
    );
  }
}

class _BotonAdjuntar extends StatelessWidget {
  const _BotonAdjuntar({required this.alPulsar});
  final VoidCallback? alPulsar;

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
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: Row(children: [
              Icon(Icons.upload_file_rounded, color: Colors.white, size: 38),
              SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ADJUNTAR DOCUMENTOS',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: 0.6)),
                  SizedBox(height: 3),
                  Text('PDF, fotos, Word o texto · varios a la vez',
                      style: TextStyle(color: Colors.white, fontSize: 12.5)),
                ]),
              ),
              Icon(Icons.add_circle_rounded, color: Colors.white, size: 30),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TarjetaProgreso extends StatelessWidget {
  const _TarjetaProgreso({required this.p});
  final ProgresoAnalisis p;

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('progreso_analisis'),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('🧠 Gemma 4 está leyendo «${p.documento}»',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(p.total == 0 ? 'Preparando páginas…' : 'Folio ${p.pagina} de ${p.total}'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: p.total == 0 ? null : p.pagina / p.total,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
          ]),
        ),
      );
}

class _TarjetaIa extends StatelessWidget {
  const _TarjetaIa({required this.ia, required this.descarga, required this.alInstalar});
  final InfoIa ia;
  final int? descarga;
  final VoidCallback? alInstalar;

  @override
  Widget build(BuildContext context) {
    final gb = ia.tamanoGb == null ? '' : ' (${ia.tamanoGb!.toStringAsFixed(1).replaceAll('.', ',')} GB)';
    return Card(
      key: const Key('tarjeta_ia'),
      color: const Color(0xFFF3F0FF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('🧠 Activa la IA local ${ia.modelo}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 6),
          Text('Descarga única$gb desde el repositorio oficial de Google (licencia '
              'Apache 2.0). Funciona sin internet y tus informes nunca salen del '
              'dispositivo. Usa Wi-Fi y deja la tablet cargando.'),
          if (ia.detalle != null) ...[
            const SizedBox(height: 6),
            Text(ia.detalle!, style: const TextStyle(color: Color(0xFFB45F00))),
          ],
          const SizedBox(height: 10),
          if (descarga != null)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Descargando… $descarga %', key: const Key('progreso_ia')),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: descarga! / 100, minHeight: 8, borderRadius: BorderRadius.circular(8)),
            ])
          else
            FilledButton.icon(
              key: const Key('boton_instalar_ia'),
              onPressed: alInstalar,
              icon: const Icon(Icons.download_rounded),
              label: const Text('DESCARGAR Y ACTIVAR'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            ),
        ]),
      ),
    );
  }
}

class _Documentos extends StatelessWidget {
  const _Documentos({
    required this.documentos,
    required this.alBorrar,
    required this.alReanalizar,
    required this.iaLista,
  });

  final List<DocumentoClinico> documentos;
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
                    EstadoAnalisis.pendiente => 'en análisis',
                    EstadoAnalisis.sinIa => 'esperando a la IA',
                    EstadoAnalisis.error => 'análisis incompleto',
                  },
                ].join(' · ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (d.estado != EstadoAnalisis.analizado && iaLista)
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

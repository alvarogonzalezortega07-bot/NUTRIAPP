import '../widgets/procesamiento.dart';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../application/escaner/servicio_escaner.dart';
import '../../domain/escaner/producto.dart';
import '../tema/carpetas.dart';
import '../../application/asistente/instrucciones.dart';
import '../widgets/comentario_ia.dart';
import '../widgets/cabecera_carpeta.dart';
import '../widgets/tarjeta_valoracion.dart';

/// Abre la cámara y devuelve el código leído (o null si se cancela).
typedef AbrirCamara = Future<String?> Function(BuildContext context);

Future<String?> abrirCamaraEscaner(BuildContext context) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PantallaCamara()),
    );

/// Carpeta ESCÁNER DE ALIMENTOS (módulo 09): código de barras con la cámara
/// o tecleado, ficha del producto, valoración y alertas de alérgenos.
class PantallaEscaner extends StatefulWidget {
  const PantallaEscaner({
    super.key,
    required this.servicio,
    this.abrirCamara = abrirCamaraEscaner,
  });

  final ServicioEscaner servicio;
  final AbrirCamara abrirCamara;

  @override
  State<PantallaEscaner> createState() => _PantallaEscanerState();
}

class _PantallaEscanerState extends State<PantallaEscaner> {
  final _codigo = TextEditingController();
  bool _consultando = false;
  ResultadoEscaneo? _resultado;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _consultar(String codigo) async {
    _codigo.text = codigo;
    setState(() => _consultando = true);
    final r = await widget.servicio.consultar(codigo);
    if (!mounted) return;
    setState(() {
      _consultando = false;
      _resultado = r;
    });
  }

  Future<void> _escanear() async {
    final c = await widget.abrirCamara(context);
    if (c != null && mounted) await _consultar(c);
  }

  @override
  Widget build(BuildContext context) {
    const carpeta = Carpeta.escaner;
    final r = _resultado;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Aparicion(
          orden: 0,
          child: CabeceraCarpeta(
            carpeta: carpeta,
            subtitulo: 'Escanea el código de barras en la tienda y descubre si '
                'el producto es recomendable para ti.',
            pie: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('boton_escanear'),
                onPressed: _consultando ? null : _escanear,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 26),
                label: const Text('ESCANEAR CON LA CÁMARA',
                    style: TextStyle(
                        fontWeight: FontWeight.w900, letterSpacing: 0.8)),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: carpeta.colorOscuro,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Aparicion(
          orden: 1,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('campo_codigo'),
                  controller: _codigo,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'O escribe el código de barras',
                    prefixIcon: Icon(Icons.dialpad_rounded),
                  ),
                  onSubmitted: _consultar,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                key: const Key('boton_consultar_codigo'),
                tooltip: 'Consultar',
                iconSize: 26,
                style: IconButton.styleFrom(
                    backgroundColor: carpeta.colorOscuro,
                    minimumSize: const Size(56, 56)),
                onPressed: _consultando ? null : () => _consultar(_codigo.text),
                icon: const Icon(Icons.search_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_consultando)
          const Padding(
            padding: EdgeInsets.all(24),
            child: EstadoProcesamiento(
                fase: 'Consultando el producto en Open Food Facts'),
          )
        else if (r?.error != null)
          Aparicion(
            orden: 0,
            child: Card(
              color: const Color(0xFFFDE7EE),
              child: ListTile(
                key: const Key('error_escaner'),
                leading:
                    const Icon(Icons.info_rounded, color: Color(0xFFC2185B)),
                title: Text(r!.error!),
              ),
            ),
          )
        else if (r?.producto != null)
          ..._ficha(r!)
        else
          Aparicion(orden: 2, child: _Consejos()),
        if (widget.servicio.historial.length > 1 && !_consultando) ...[
          const SizedBox(height: 14),
          const Text('CONSULTADOS RECIENTEMENTE',
              style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w800,
                  color: ColoresApp.textoSecundario)),
          for (final p in widget.servicio.historial.skip(1).take(5))
            ListTile(
              leading: const Icon(Icons.history_rounded),
              title: Text(p.nombre),
              subtitle: Text(p.codigo),
              onTap: () => _consultar(p.codigo),
            ),
        ],
      ],
    );
  }

  List<Widget> _ficha(ResultadoEscaneo r) {
    final p = r.producto!;
    final d = p.datos;
    String v(double? x, String u) => x == null
        ? 'sin dato'
        : '${x.toStringAsFixed(x >= 10 ? 0 : 1).replaceAll('.', ',')} $u';
    return [
      if (r.alergias.isNotEmpty)
        Aparicion(
          orden: 0,
          child: _Alerta(
            key: const Key('alerta_alergenos'),
            color: const Color(0xFFC62828),
            icono: Icons.dangerous_rounded,
            texto:
                'CONTIENE ${r.alergias.map((a) => a.etiqueta.toUpperCase()).join(', ')}: '
                'no apto según tu perfil.',
          ),
        ),
      if (r.trazas.isNotEmpty)
        Aparicion(
          orden: 0,
          child: _Alerta(
            key: const Key('alerta_trazas'),
            color: const Color(0xFFD97A00),
            icono: Icons.warning_amber_rounded,
            texto: 'Puede contener trazas de '
                '${r.trazas.map((a) => a.etiqueta.toLowerCase()).join(', ')}.',
          ),
        ),
      Aparicion(
        orden: 1,
        child: Card(
          color: Colors.white,
          child: ListTile(
            key: const Key('producto_escaneado'),
            leading: Icon(Icons.inventory_2_rounded,
                color: Carpeta.escaner.colorOscuro, size: 34),
            title: Text(p.nombre,
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            subtitle: Text([
              if (p.marca != null) p.marca!,
              if (p.cantidad != null) p.cantidad!,
              p.codigo,
            ].join(' · ')),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Aparicion(orden: 2, child: TarjetaValoracion(valoracion: r.valoracion!)),
      Builder(builder: (context) {
        final (clave, instruccion) =
            comentarioAlimento(p.nombre, r.valoracion!);
        return ComentarioIa(clave: clave, instruccion: instruccion);
      }),
      const SizedBox(height: 10),
      Aparicion(
        orden: 3,
        child: Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('POR 100 ${d.esBebida ? 'ML' : 'G'}',
                    style: const TextStyle(
                        fontSize: 11.5,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w800,
                        color: ColoresApp.textoSecundario)),
                for (final (n, x) in [
                  ('Energía', v(d.kcal, 'kcal')),
                  ('Grasas', v(d.grasaG, 'g')),
                  ('  de las cuales saturadas', v(d.saturadaG, 'g')),
                  ('Azúcares', v(d.azucaresG, 'g')),
                  ('Fibra', v(d.fibraG, 'g')),
                  ('Proteínas', v(d.proteinaG, 'g')),
                  ('Sal', v(d.salG, 'g')),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(child: Text(n)),
                      Text(x,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                if (p.ingredientes != null) ...[
                  const Divider(),
                  Text('Ingredientes: ${p.ingredientes}',
                      style: const TextStyle(fontSize: 12.5)),
                ],
                const SizedBox(height: 8),
                const Text(ProductoEscaneado.fuente,
                    style: TextStyle(
                        fontSize: 10.5, color: ColoresApp.textoSecundario)),
              ],
            ),
          ),
        ),
      ),
    ];
  }
}

class _Alerta extends StatelessWidget {
  const _Alerta(
      {super.key,
      required this.color,
      required this.icono,
      required this.texto});

  final Color color;
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Row(children: [
        Icon(icono, color: Colors.white, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Text(texto,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 14.5)),
        ),
      ]),
    );
  }
}

class _Consejos extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const c = Carpeta.escaner;
    Widget paso(IconData i, String t) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: c.colorClaro.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(i, color: c.colorOscuro),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(t)),
          ]),
        );
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          paso(Icons.photo_camera_rounded,
              'Pulsa ESCANEAR y enfoca el código de barras del envase.'),
          paso(Icons.verified_rounded,
              'Verás si es recomendable, con calorías, azúcares, sal, grasas y aditivos.'),
          paso(Icons.health_and_safety_rounded,
              'Te avisamos si contiene alérgenos de tu perfil.'),
          paso(Icons.lock_rounded,
              'Solo se consulta el código de barras: tus datos no salen del dispositivo.'),
        ]),
      ),
    );
  }
}

/// Visor de cámara con marco de enfoque, linterna y cierre.
class PantallaCamara extends StatefulWidget {
  const PantallaCamara({super.key});

  @override
  State<PantallaCamara> createState() => _PantallaCamaraState();
}

class _PantallaCamaraState extends State<PantallaCamara> {
  final _control = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _devuelto = false;

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  void _detectado(BarcodeCapture captura) {
    if (_devuelto) return;
    for (final b in captura.barcodes) {
      final v = b.rawValue;
      if (v != null && codigoBarrasValido(_normalizar(v))) {
        _devuelto = true;
        Navigator.of(context).pop(_normalizar(v));
        return;
      }
    }
  }

  /// UPC-E/UPC-A leídos como 12 dígitos se aceptan tal cual.
  String _normalizar(String v) => v.trim();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Escanear código de barras'),
        actions: [
          IconButton(
            tooltip: 'Linterna',
            icon: const Icon(Icons.flashlight_on_rounded),
            onPressed: _control.toggleTorch,
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _control,
            onDetect: _detectado,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied
                      ? 'Permiso de cámara denegado. Actívalo en Ajustes de '
                          'Android > Aplicaciones > NUTRIAPP > Permisos, o '
                          'escribe el código a mano.'
                      : 'No se pudo abrir la cámara. Escribe el código a mano.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 280,
                height: 170,
                decoration: BoxDecoration(
                  border:
                      Border.all(color: Carpeta.escaner.colorClaro, width: 4),
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 24,
            right: 24,
            bottom: 40,
            child: Text(
              'Centra el código de barras dentro del marco',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

/// Versión publicada de la app (manifiesto `version.json` de cada versión).
class VersionDisponible {
  const VersionDisponible({
    required this.version,
    required this.build,
    required this.url,
    required this.tamano,
    required this.sha256,
    this.notas,
  });

  final String version;
  final int build;
  final String url;
  final int tamano;
  final String sha256;

  /// UX-15: novedades publicadas en el manifiesto (opcional).
  final String? notas;

  /// Hosts fijados del manifiesto y la APK (QA-10), espejo de
  /// VerificacionActualizacion.kt.
  static const hostsPermitidos = {
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  /// Cota absoluta de la APK declarada (QA-12).
  static const maxApkBytes = 600 * 1024 * 1024;

  static bool _hex64(String? s) =>
      s != null && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(s);

  static VersionDisponible? deJson(Map<String, Object?> j) {
    // RA3-SEG-26/28: tipos comprobados, sin casts que lancen.
    final b = j['build'] is num ? (j['build'] as num).toInt() : null;
    final url = j['apk'] is String ? j['apk'] as String : null;
    final t = j['tamano'] is num ? (j['tamano'] as num).toInt() : null;
    final h = j['sha256'] is String ? j['sha256'] as String : null;
    final firma =
        j['firma_sha256'] is String ? j['firma_sha256'] as String : null;
    if (b == null || b <= 0 || url == null || t == null) return null;
    if (t <= 0 || t > maxApkBytes) return null; // QA-12
    if (!_hex64(h) || !_hex64(firma)) return null; // QA-10: firma obligatoria
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        !hostsPermitidos.contains(uri.host) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        (uri.hasPort && uri.port != 443)) {
      // QA-10/RA3-SEG-28: host fijado, puerto 443 o ausente, sin
      // credenciales ni fragmento.
      return null;
    }
    final notas = j['notas'] ?? j['novedades'];
    return VersionDisponible(
      version: j['version'] is String ? j['version'] as String : '0.1.$b',
      build: b,
      url: url,
      tamano: t,
      sha256: h!.toLowerCase(),
      notas: notas is String ? notas : null,
    );
  }
}

abstract interface class FuenteActualizaciones {
  /// Última versión publicada, o null si no se puede consultar.
  Future<VersionDisponible?> ultima();
}

abstract interface class InstaladorApk {
  /// La plataforma gestiona sola todo el proceso (Android: Actualizador.kt,
  /// también con la app cerrada). Entonces la parte Flutter solo lo avisa.
  bool get nativo;

  /// Pide a la plataforma una comprobación inmediata (solo si [nativo]).
  Future<void> comprobarNativo();

  /// Android permite a NUTRIAPP instalar sus propias actualizaciones.
  Future<bool> permisoConcedido();

  /// Abre el ajuste «Instalar apps desconocidas» de NUTRIAPP (una sola vez).
  Future<void> pedirPermiso();

  /// La app es su propia instaladora: Android actualiza sin preguntar.
  Future<bool> silenciosa();

  /// Descarga (reanudable) y verifica la huella SHA-256. Devuelve la ruta.
  Future<String> descargar(
    VersionDisponible v,
    void Function(int porcentaje) progreso,
  );

  Future<void> instalar(String ruta);

  /// Diagnóstico del sistema: instalador de registro y último resultado.
  Future<String?> diagnostico();

  /// ACT-01: estado nativo estructurado (publicada, permiso, confirmación
  /// pendiente). Sin él, Ajustes nunca sabía que había versión nueva y el
  /// botón de instalar no aparecía en Android.
  Future<Map<String, Object?>?> estadoNativo() async => null;

  /// ACT-01: instala ahora por la vía nativa (relanza la confirmación de
  /// Android si ya existe; nunca crea una sesión que abandone la suya).
  Future<void> instalarAhoraNativo() async {}
}

enum FaseActualizacion {
  /// Sin versión de publicación (desarrollo o web): no se actualiza.
  desactivada,
  alDia,
  descargando,

  /// Descargada y verificada: se instala sola al salir de la app.
  lista,

  /// Falta el permiso de Android (una vez) o confirmar la primera vez.
  requiereToque,
  error,
}

/// Actualización automática: al abrir la app comprueba si hay versión
/// nueva, la descarga en segundo plano y verifica su huella. ACT-07:
/// en cuanto es accionable se ofrece al entrar con «Actualizar ahora»
/// (sin buscarla en Ajustes); si no se acepta, queda lista para
/// instalarse al dejar la app en segundo plano (sin preguntar desde la
/// segunda vez:
/// Android solo pide confirmación la primera, porque la versión instalada a
/// mano tiene como instalador al navegador). Android comprueba además que la
/// firma coincide antes de reemplazar la app, así que tus datos se conservan.
class ServicioActualizacion {
  ServicioActualizacion({
    required this.buildInstalado,
    required this.fuente,
    required this.instalador,
  });

  final int buildInstalado;
  final FuenteActualizaciones fuente;
  final InstaladorApk instalador;

  final _cambios = StreamController<void>.broadcast();
  Stream<void> get cambios => _cambios.stream;

  FaseActualizacion _fase = FaseActualizacion.alDia;
  FaseActualizacion get fase =>
      buildInstalado <= 0 ? FaseActualizacion.desactivada : _fase;

  VersionDisponible? _disponible;
  VersionDisponible? get disponible => _disponible;

  int? _progreso;
  int? get progreso => _progreso;

  String? _ruta;
  bool _comprobando = false;

  /// Diagnóstico (solo se muestra en Ajustes).
  DateTime? ultimaComprobacion;
  int? ultimaPublicada;
  String? ultimoError;

  /// La app está en segundo plano (el usuario salió): si la descarga termina
  /// entonces, se instala en el acto y al volver ya está actualizada.
  bool _fuera = false;

  void _poner(FaseActualizacion f, {bool forzarEmision = false}) {
    // PERF2-09: sin cambio de fase no se reconstruye la interfaz.
    // RA3-SEG-22: pero si cambió la versión disponible/publicada, la
    // UI debe enterarse aunque la fase sea la misma.
    if (_fase == f && !forzarEmision) return;
    _fase = f;
    _cambios.add(null);
  }

  Timer? _sondeoNativo;
  int _sondeosNativo = 0;

  /// RA3-SEG-22: la comprobación nativa corre en su hilo y el estado
  /// leído al volver era el de antes de descargar. Sondeo acotado
  /// (cada 3 s, máx. 10 min) mientras descarga o requiere toque.
  void _sondearNativoSiHaceFalta() {
    if (!instalador.nativo) return;
    if (_fase != FaseActualizacion.descargando &&
        _fase != FaseActualizacion.requiereToque) {
      _sondeoNativo?.cancel();
      _sondeoNativo = null;
      _sondeosNativo = 0;
      return;
    }
    if (_sondeoNativo != null) return;
    _sondeosNativo = 0;
    _sondeoNativo = Timer.periodic(const Duration(seconds: 3), (_) async {
      _sondeosNativo++;
      await refrescarEstadoNativo();
      if (_sondeosNativo >= 200 ||
          (_fase != FaseActualizacion.descargando &&
              _fase != FaseActualizacion.requiereToque)) {
        _sondeoNativo?.cancel();
        _sondeoNativo = null;
      }
    });
  }

  Future<void> comprobar() async {
    if (buildInstalado <= 0 || _comprobando) return;
    if (instalador.nativo) {
      // PERF2-09: single-flight también en nativo (arranque + vuelta
      // + temporizador lanzaban comprobaciones en paralelo).
      _comprobando = true;
      ultimaComprobacion = DateTime.now();
      try {
        await instalador.comprobarNativo();
        await refrescarEstadoNativo();
      } on Object {
        ultimoError = 'No se pudo comprobar si hay una versión nueva.';
      } finally {
        _comprobando = false;
      }
      return;
    }
    if (_fase == FaseActualizacion.lista ||
        _fase == FaseActualizacion.requiereToque) {
      return;
    }
    _comprobando = true;
    try {
      final v = await fuente.ultima();
      ultimaComprobacion = DateTime.now();
      ultimaPublicada = v?.build;
      ultimoError = v == null
          ? 'No se pudo consultar la última versión publicada.'
          : null;
      if (v == null || v.build <= buildInstalado) {
        _poner(FaseActualizacion.alDia);
        return;
      }
      _disponible = v;
      _poner(FaseActualizacion.descargando);
      _ruta = await instalador.descargar(v, (p) {
        _progreso = p;
        _cambios.add(null);
      });
      _progreso = null;
      final automatica =
          await instalador.permisoConcedido() && await instalador.silenciosa();
      if (automatica) {
        _poner(FaseActualizacion.lista); // se instala sola al salir de la app
        if (_fuera) await alPasarASegundoPlano();
      } else {
        // Primera vez: la app no muestra ningún aviso propio; lanza la
        // instalación y es Android quien pide confirmarla (una sola vez).
        _poner(FaseActualizacion.requiereToque);
        await instalador.instalar(_ruta!);
      }
    } on Object {
      _progreso = null;
      ultimoError =
          'No se pudo descargar la actualización. Se reintentará solo.';
      _poner(FaseActualizacion.error);
    } finally {
      _comprobando = false;
    }
  }

  /// ACT-01: refleja el estado nativo en fase/disponible para la UI.
  Future<void> refrescarEstadoNativo() async {
    if (!instalador.nativo) return;
    final e = await instalador.estadoNativo();
    if (e == null) return;
    // RA3-SEG-22/26: tipos del canal comprobados, sin casts.
    final publicada =
        e['publicada'] is num ? (e['publicada'] as num).toInt() : 0;
    final cambioPublicada = publicada > 0 && ultimaPublicada != publicada;
    ultimaPublicada = publicada > 0 ? publicada : ultimaPublicada;
    if (publicada <= buildInstalado) {
      final habia = _disponible != null;
      _disponible = null;
      _poner(FaseActualizacion.alDia, forzarEmision: habia || cambioPublicada);
      _sondearNativoSiHaceFalta();
      return;
    }
    var cambioDisponible = false;
    if (_disponible?.build != publicada) {
      cambioDisponible = true;
      _disponible = VersionDisponible(
        version: '0.1.$publicada',
        build: publicada,
        url: '',
        tamano: 0,
        sha256: '',
      );
    }
    final permiso = e['permiso'] == true;
    // ACT-06: sin APK descargada no es «lista», está descargando.
    _poner(
      !permiso ||
              e['necesitaConfirmar'] == true ||
              e['confirmacionPendiente'] == true
          ? FaseActualizacion.requiereToque
          : e['descargada'] == true
              ? FaseActualizacion.lista
              : FaseActualizacion.descargando,
      forzarEmision: cambioDisponible || cambioPublicada,
    );
    _sondearNativoSiHaceFalta();
  }

  /// Botón del aviso: da el permiso o confirma la instalación.
  Future<void> actualizarAhora() async {
    if (instalador.nativo) {
      await instalador.instalarAhoraNativo();
      await refrescarEstadoNativo();
      return;
    }
    final r = _ruta;
    if (r == null) return;
    if (!await instalador.permisoConcedido()) {
      await instalador.pedirPermiso();
      return;
    }
    await instalador.instalar(r);
  }

  /// El usuario vuelve a la app.
  void alVolver() => _fuera = false;

  /// Al salir de la app: instalación sin preguntas si Android lo permite.
  Future<void> alPasarASegundoPlano() async {
    _fuera = true;
    if (instalador.nativo) return; // lo hace Android al salir (onPause)
    final r = _ruta;
    if (r == null || _fase != FaseActualizacion.lista) return;
    try {
      await instalador.instalar(r);
    } on Object {
      ultimoError = 'Android no pudo instalarla todavía.';
      _poner(FaseActualizacion.requiereToque);
    }
  }
}

/// Número de compilación a partir de la versión «0.1.N» (0 = desarrollo).
int buildDeVersion(String v) {
  final m = RegExp(r'^\d+\.\d+\.(\d+)$').firstMatch(v.trim());
  return m == null ? 0 : int.parse(m.group(1)!);
}

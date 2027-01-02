import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../ai/estado_agente.dart';
import '../../ai/motor_analisis.dart';
import '../../ai/reintentos_ia.dart';
import '../../ai/telemetria_ia.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../clinico/servicio_clinico.dart';
import '../sistema/estado_red.dart';

/// Agente único de Gemma: descarga automática, cola, ciclo de vida y estado
/// visible. Reutiliza [MotorAnalisis] y [ServicioClinico]; no duplica la cola
/// de inferencias ni la protección térmica.
class AgenteIa {
  AgenteIa({
    required this.ia,
    required this.clinico,
    this.red,
    TelemetriaIa? telemetria,
    this.politicaReintentos = const PoliticaReintentosIa(),
    Timer Function(Duration, void Function())? crearTemporizador,
  })  : telemetria = telemetria ?? TelemetriaIa(),
        _crearTemporizador = crearTemporizador ?? Timer.new;

  final MotorAnalisis ia;
  final ServicioClinico clinico;
  final ValueListenable<EstadoRed>? red;
  final TelemetriaIa telemetria;
  final PoliticaReintentosIa politicaReintentos;
  final Timer Function(Duration, void Function()) _crearTemporizador;

  int _intentosReintento = 0;
  String? _mensajeReintento;

  /// Reintentos automáticos seguidos ya programados (IA-02).
  int get intentosReintento => _intentosReintento;

  final _cambios = StreamController<void>.broadcast();
  Stream<void> get cambios => _cambios.stream;

  bool _arrancado = false;
  int _generacionCiclo = 0; // IA-03
  bool _pausadoPorUsuario = false;
  Future<void>? _ciclo;
  Timer? _reintento;
  StreamSubscription<void>? _subClinico;
  VoidCallback? _alRed;
  EstadoAgente _estado = const EstadoAgente(FaseAgente.descargando);

  EstadoAgente get estado => _estado;
  bool get pausadoPorUsuario => _pausadoPorUsuario;

  void _avisar() {
    if (!_cambios.isClosed) _cambios.add(null);
  }

  /// Primera entrada a la app: descarga sola, verifica, humo y analiza la cola.
  Future<void> arrancar() {
    if (_arrancado) return _ciclo ?? Future<void>.value();
    _arrancado = true;
    _subClinico = clinico.cambios.listen((_) => _programarRefresco());
    _alRed = () => unawaited(_siHayRedReanudar());
    red?.addListener(_alRed!);
    return _lanzarCiclo();
  }

  Future<void> alVolver() async {
    if (!_arrancado) return arrancar();
    // IA-01: la pausa persistida manda también al volver a la app.
    if (await _sincronizarPausaPersistida()) {
      await refrescar();
      return;
    }
    // Volver a la app es el evento que reactiva esperas por espacio o el
    // tope de reintentos agotado (IA-02).
    if (_intentosReintento > politicaReintentos.maxIntentos) {
      _intentosReintento = 0;
    }
    await _lanzarCiclo();
  }

  /// IA-01: inicializa la pausa desde el estado nativo persistido. Si el
  /// usuario pausó y la app se reinició, no se reanuda sola (tampoco con
  /// datos móviles ni al recuperar la red).
  Future<bool> _sincronizarPausaPersistida() async {
    if (_pausadoPorUsuario) return true;
    final info = await ia.info();
    if (info.estado == EstadoIa.enPausa) {
      _pausadoPorUsuario = true;
      _reintento?.cancel();
      return true;
    }
    return false;
  }

  Future<void> pausar() async {
    _pausadoPorUsuario = true;
    _reintento?.cancel();
    await ia.pausarDescarga();
    await refrescar();
  }

  Future<void> reanudar() async {
    _pausadoPorUsuario = false;
    _intentosReintento = 0;
    _mensajeReintento = null;
    await ia.reanudarDescarga();
    await _lanzarCiclo();
  }

  Future<void> cancelarAnalisis() async {
    await clinico.cancelarAnalisis();
    await ia.cancelarFondo();
  }

  /// IA-14: precargar solo con intención probable (documentos pendientes);
  /// navegar sin trabajo no carga 3,66 GB en RAM.
  Future<void> precargarInformes() async {
    final docs = await clinico.documentos();
    final hayTrabajo = docs.any(
      (d) =>
          d.estado != EstadoAnalisis.analizado &&
          d.estado != EstadoAnalisis.error &&
          !d.excluidoPorUsuario,
    );
    if (!hayTrabajo) return;
    telemetria.contarPrecarga();
    await ia.precargar();
  }

  bool _refrescando = false;
  bool _refrescoPendiente = false;
  Timer? _temporizadorRefresco;

  /// PERF2-05: ráfagas de cambios clínicos (checkpoints, marcas)
  /// se agrupan en un cálculo; antes cada aviso recalculaba estado
  /// con info() nativo + listado clínico.
  void _programarRefresco() {
    _temporizadorRefresco ??= Timer(
      const Duration(milliseconds: 300),
      () {
        _temporizadorRefresco = null;
        unawaited(refrescar());
      },
    );
  }

  /// PERF-IA-05: coalescing; ráfagas de cambios clínicos = un cálculo.
  Future<void> refrescar() async {
    if (_refrescando) {
      _refrescoPendiente = true;
      return;
    }
    _refrescando = true;
    try {
      do {
        _refrescoPendiente = false;
        final nuevo = await _calcular();
        if (nuevo != _estado) {
          _estado = nuevo;
          _avisar();
        }
      } while (_refrescoPendiente);
    } finally {
      _refrescando = false;
    }
  }

  Future<void> _siHayRedReanudar() async {
    final r = red?.value;
    if (r == null || r.sinConexion) return;
    if (_pausadoPorUsuario) return;
    final info = await ia.info();
    // IA-01/IA-02: recuperar la red no levanta la pausa del usuario.
    if (info.estado == EstadoIa.enPausa) {
      _pausadoPorUsuario = true;
      return;
    }
    _intentosReintento = 0;
    if (info.estado == EstadoIa.sinConexion ||
        info.estado == EstadoIa.sinEspacio ||
        info.estado == EstadoIa.noInstalada) {
      unawaited(_lanzarCiclo());
    }
  }

  /// IA-03: single-flight con token de generación. Todos los disparadores
  /// (arranque, red, temporizador, reanudar) se unen al ciclo en curso y el
  /// finally de un ciclo viejo nunca anula la referencia del nuevo.
  Future<void> _lanzarCiclo() {
    final enCurso = _cicloEnCurso;
    if (enCurso != null) return enCurso;
    final generacion = ++_generacionCiclo;
    late final Future<void> ciclo;
    ciclo = _ejecutarCicloUnaVez().whenComplete(() {
      if (generacion == _generacionCiclo && identical(_cicloEnCurso, ciclo)) {
        _cicloEnCurso = null;
        _ciclo = null;
      }
    });
    _cicloEnCurso = ciclo;
    _ciclo = ciclo;
    return ciclo;
  }

  Future<void>? _cicloEnCurso;

  Future<void> _ejecutarCicloUnaVez() async {
    try {
      if (await _sincronizarPausaPersistida()) {
        await refrescar();
        return;
      }
      await telemetria.medirAsync(EtapaIa.preparacion, () async {
        var info = await ia.info();
        if (info.estado == EstadoIa.noDisponible) {
          await refrescar();
          return;
        }
        if (_pausadoPorUsuario) {
          await refrescar();
          return;
        }
        if (!info.modeloEnDispositivo) {
          await refrescar();
          try {
            await for (final _ in ia.instalar()) {
              await refrescar();
            }
          } on Object {
            await refrescar();
            await _reintentarSiProcede();
            return;
          }
        }
        info = await ia.info();
        if (!info.modeloEnDispositivo) {
          await refrescar();
          await _reintentarSiProcede();
          return;
        }
        // PERF3-IA-01: ya comprobada y sin trabajo no se carga Gemma
        // al entrar; el humo solo si falta comprobación o hay trabajo.
        final docsPrevios = await clinico.documentos();
        final hayTrabajo = docsPrevios.any(
          (d) =>
              d.estado != EstadoAnalisis.analizado &&
              d.estado != EstadoAnalisis.error &&
              !d.excluidoPorUsuario,
        );
        if (hayTrabajo || info.estado == EstadoIa.disponible) {
          await telemetria.medirAsync(EtapaIa.humo, ia.precalentar);
        }
        final foliosAntes = (await clinico.documentos())
            .fold<int>(0, (s, d) => s + d.paginasAnalizadas);
        await clinico.reanudarPendientes();
        await clinico.esperar();
        // IA2-16: si hubo progreso real, el contador de reintentos se
        // reinicia. Antes, pausas de sesión repetidas en un documento
        // largo agotaban los 6 reintentos y el análisis se detenía
        // hasta volver a la app pese a avanzar en cada ciclo.
        final foliosDespues = (await clinico.documentos())
            .fold<int>(0, (s, d) => s + d.paginasAnalizadas);
        if (foliosDespues > foliosAntes) _intentosReintento = 0;
        await refrescar();
        final docsTrasAnalisis = await clinico.documentos();
        final quedan = docsTrasAnalisis.any(
          (d) =>
              d.estado != EstadoAnalisis.analizado &&
              d.estado != EstadoAnalisis.error &&
              !d.excluidoPorUsuario,
        );
        final pausaRecuperable = clinico.avisos.any(
          (a) =>
              a.contains('temperatura') ||
              a.contains('Batería') ||
              a.contains('memoria'),
        );
        if (quedan && pausaRecuperable) {
          // IA-49: contar causa de pausa sin datos clínicos.
          if (clinico.avisos.any((a) => a.contains('temperatura'))) {
            telemetria.pausasTermicas++;
          }
          if (clinico.avisos.any((a) => a.contains('memoria'))) {
            telemetria.pausasRam++;
          }
        }
        if (quedan && pausaRecuperable && !_pausadoPorUsuario) {
          // Pausa térmica o de recursos: backoff creciente entre ciclos
          // (IA-02), sin martillear la cola.
          _programarReintento();
        } else {
          _intentosReintento = 0;
          _mensajeReintento = null;
        }
      });
    } on Object {
      await refrescar();
      await _reintentarSiProcede();
    }
  }

  Future<void> _reintentarSiProcede() async {
    final info = await ia.info();
    _programarReintento(clasificarFalloIa(info.estado, info.detalle));
  }

  /// IA-02: backoff exponencial con jitter y tope; sin temporizador para
  /// fallos terminales, pausa del usuario o esperas por evento.
  void _programarReintento([ClaseFalloIa clase = ClaseFalloIa.recursos]) {
    _reintento?.cancel();
    if (_pausadoPorUsuario || clase == ClaseFalloIa.pausaUsuario) {
      _pausadoPorUsuario = true;
      return;
    }
    _intentosReintento++;
    _mensajeReintento = politicaReintentos.mensajePara(
      clase,
      _intentosReintento,
    );
    final espera = politicaReintentos.esperaPara(
      clase,
      _intentosReintento,
      hayEventoRed: red != null,
    );
    if (espera == null) return;
    _reintento = _crearTemporizador(espera, () {
      unawaited(_lanzarCiclo());
    });
  }

  Future<EstadoAgente> _calcular() async {
    final info = await ia.info();
    final docs = await clinico.documentos();
    final pendientes = docs.any(
      (d) =>
          d.estado != EstadoAnalisis.analizado &&
          d.estado != EstadoAnalisis.error &&
          !d.excluidoPorUsuario,
    );
    final movil = red?.value.esMovil == true || info.datosMoviles;
    FaseAgente fase;
    if (info.estado == EstadoIa.noDisponible) {
      fase = FaseAgente.noDisponible;
    } else if (_pausadoPorUsuario || info.estado == EstadoIa.enPausa) {
      fase = FaseAgente.enPausa;
    } else if (info.estado == EstadoIa.verificando ||
        info.estado == EstadoIa.disponible ||
        info.estado == EstadoIa.cargando) {
      fase = FaseAgente.verificando;
    } else if (info.estado == EstadoIa.descargando ||
        info.estado == EstadoIa.noInstalada) {
      fase = FaseAgente.descargando;
    } else if (info.estado == EstadoIa.sinConexion ||
        info.estado == EstadoIa.sinEspacio ||
        info.estado == EstadoIa.error) {
      fase = FaseAgente.error;
    } else if (clinico.procesando) {
      fase = FaseAgente.analizando;
    } else if (pendientes && info.estado == EstadoIa.lista) {
      fase = FaseAgente.enCola;
    } else {
      fase = FaseAgente.lista;
    }
    return EstadoAgente(
      fase,
      modelo: info.modelo,
      progreso: info.progreso ?? clinico.preparacionIa,
      bytes: info.bytes,
      bytesTotales: info.bytesTotales,
      restante: info.restante,
      detalle: info.detalle ??
          _mensajeReintento ??
          clinico.avisos
              .where(
                (a) =>
                    a.contains('temperatura') ||
                    a.contains('Batería') ||
                    a.contains('memoria'),
              )
              .lastOrNull ??
          (movil && fase == FaseAgente.descargando
              ? 'Estás usando datos móviles: la descarga ocupa ${info.tamanoGb?.toStringAsFixed(2) ?? '3,66'} GB.'
              : null),
      datosMoviles: movil,
      tamanoGb: info.tamanoGb,
      inferencias: info.inferencias + telemetria.inferencias,
      folio: clinico.progreso?.pagina,
      foliosTotales: clinico.progreso?.total,
    );
  }

  Future<void> dispose() async {
    _temporizadorRefresco?.cancel();
    _temporizadorRefresco = null;
    _reintento?.cancel();
    _reintento = null;
    await _subClinico?.cancel();
    _subClinico = null;
    final alRed = _alRed;
    if (alRed != null) red?.removeListener(alRed);
    _alRed = null;
    await _cambios.close();
  }
}

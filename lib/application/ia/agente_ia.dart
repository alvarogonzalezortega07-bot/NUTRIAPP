import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../ai/estado_agente.dart';
import '../../ai/motor_analisis.dart';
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
  }) : telemetria = telemetria ?? TelemetriaIa();

  final MotorAnalisis ia;
  final ServicioClinico clinico;
  final ValueListenable<EstadoRed>? red;
  final TelemetriaIa telemetria;

  final _cambios = StreamController<void>.broadcast();
  Stream<void> get cambios => _cambios.stream;

  bool _arrancado = false;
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
    _subClinico = clinico.cambios.listen((_) => unawaited(refrescar()));
    _alRed = () => unawaited(_siHayRedReanudar());
    red?.addListener(_alRed!);
    return _ciclo = _ejecutarCiclo();
  }

  Future<void> alVolver() async {
    if (!_arrancado) return arrancar();
    if (_pausadoPorUsuario) {
      await refrescar();
      return;
    }
    _ciclo ??= _ejecutarCiclo();
    await _ciclo;
  }

  Future<void> pausar() async {
    _pausadoPorUsuario = true;
    _reintento?.cancel();
    await ia.pausarDescarga();
    await refrescar();
  }

  Future<void> reanudar() async {
    _pausadoPorUsuario = false;
    await ia.reanudarDescarga();
    _ciclo = _ejecutarCiclo();
    await _ciclo;
  }

  Future<void> cancelarAnalisis() async {
    await clinico.cancelarAnalisis();
    await ia.cancelarFondo();
  }

  Future<void> precargarInformes() async {
    telemetria.contarPrecarga();
    await ia.precargar();
  }

  Future<void> refrescar() async {
    _estado = await _calcular();
    _avisar();
  }

  Future<void> _siHayRedReanudar() async {
    final r = red?.value;
    if (r == null || r.sinConexion) return;
    if (_pausadoPorUsuario) return;
    final info = await ia.info();
    if (info.estado == EstadoIa.sinConexion ||
        info.estado == EstadoIa.sinEspacio ||
        info.estado == EstadoIa.noInstalada) {
      _ciclo = _ejecutarCiclo();
    }
  }

  Future<void> _ejecutarCiclo() async {
    try {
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
        await telemetria.medirAsync(EtapaIa.humo, ia.precalentar);
        await clinico.reanudarPendientes();
        await clinico.esperar();
        await refrescar();
        final docsTrasAnalisis = await clinico.documentos();
        final quedan = docsTrasAnalisis.any(
          (d) =>
              d.estado != EstadoAnalisis.analizado &&
              d.estado != EstadoAnalisis.error,
        );
        final pausaRecuperable = clinico.avisos.any(
          (a) =>
              a.contains('temperatura') ||
              a.contains('Batería') ||
              a.contains('memoria'),
        );
        if (quedan && pausaRecuperable && !_pausadoPorUsuario) {
          // Pausa térmica o de recursos: reintentar cuando el dispositivo
          // se enfríe, sin martillear la cola.
          _programarReintento();
        }
      });
    } on Object {
      await refrescar();
      await _reintentarSiProcede();
    } finally {
      _ciclo = null;
    }
  }

  Future<void> _reintentarSiProcede() async {
    final info = await ia.info();
    final detalle = info.detalle ?? '';
    // SHA-256 agotado u otro fallo terminal: no reintentar en bucle.
    if (info.estado == EstadoIa.error &&
        (detalle.contains('SHA-256') ||
            detalle.contains('desde Ajustes') ||
            detalle.contains('no supera'))) {
      return;
    }
    _programarReintento();
  }

  void _programarReintento() {
    _reintento?.cancel();
    if (_pausadoPorUsuario) return;
    _reintento = Timer(const Duration(seconds: 20), () {
      _ciclo = _ejecutarCiclo();
    });
  }

  Future<EstadoAgente> _calcular() async {
    final info = await ia.info();
    final docs = await clinico.documentos();
    final pendientes = docs.any(
      (d) =>
          d.estado != EstadoAnalisis.analizado &&
          d.estado != EstadoAnalisis.error,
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
    );
  }

  Future<void> dispose() async {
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

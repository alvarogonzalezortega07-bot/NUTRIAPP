import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../application/sistema/estado_red.dart';

/// Escucha el estado real de la red que publica Android (Red.kt).
class RedAndroid {
  RedAndroid() {
    _canal.receiveBroadcastStream().listen(
          (e) => estado.value = EstadoRed.deCodigo(e),
          onError: (Object _) => estado.value = EstadoRed.desconocida,
        );
  }

  static const _canal = EventChannel('nutriapp/red');
  final ValueNotifier<EstadoRed> estado = ValueNotifier(EstadoRed.desconocida);
}

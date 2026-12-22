import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../application/sistema/estado_red.dart';

/// Franja discreta que aparece solo sin conexión real. No bloquea nada.
class AvisoSinConexion extends StatelessWidget {
  const AvisoSinConexion({super.key, required this.red});

  final ValueListenable<EstadoRed> red;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EstadoRed>(
        valueListenable: red,
        builder: (context, e, _) => AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: !e.sinConexion
              ? const SizedBox(width: double.infinity)
              : Container(
                  key: const Key('aviso_sin_conexion'),
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xE6FFF4D6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2A20B)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.wifi_off_rounded,
                        size: 18,
                        color: Color(0xFF8A4A00),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          e.mensaje,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF5A3200),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      );
}

import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import '../tema/version.dart';
import 'icono_carpeta.dart';
import 'superficies.dart';

class BarraSuperior extends StatelessWidget {
  const BarraSuperior({
    super.key,
    required this.carpeta,
    required this.alInicio,
    required this.alAtras,
    required this.alAjustes,
    this.insignia,
    this.alRecordatorios,
  });

  final Carpeta carpeta;
  final VoidCallback alInicio;
  final VoidCallback alAtras;
  final VoidCallback alAjustes;
  final Widget? insignia;
  final VoidCallback? alRecordatorios;

  @override
  Widget build(BuildContext context) {
    final inicio = carpeta == Carpeta.inicio;
    final amplia = MediaQuery.sizeOf(context).width >= 700;
    final casa = BotonLuminoso(
      key: const Key('boton_inicio'),
      icono: Icons.home_outlined,
      etiqueta: 'Inicio',
      alPulsar: alInicio,
    );
    return FondoNutriapp(
      key: inicio ? null : Key('cabecera_${carpeta.name}'),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding:
              EdgeInsets.fromLTRB(amplia ? 20 : 10, 7, amplia ? 20 : 10, 10),
          child: Row(
            children: [
              if (inicio)
                casa
              else ...[
                BotonLuminoso(
                  key: const Key('boton_atras'),
                  icono: Icons.chevron_left_rounded,
                  etiqueta: 'Atrás',
                  alPulsar: alAtras,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DecoratedBox(
                    decoration: marcoLuminoso(
                        context: context, acento: carpeta.colorClaro),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 5),
                      child: Row(
                        children: [
                          IconoCarpeta(carpeta: carpeta, tamano: 33),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                carpeta.titulo,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (inicio || amplia)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MarcaNutriapp(grande: inicio && amplia),
                      if (inicio)
                        Text(
                          versionCorta,
                          key: const Key('version_portada'),
                          style: const TextStyle(
                              color: cianNutriapp, fontSize: 10),
                        ),
                    ],
                  ),
                ),
              if (insignia != null) ...[
                const SizedBox(width: 8),
                insignia!,
              ],
              const SizedBox(width: 8),
              if (!inicio) casa,
              if (!inicio && amplia) const SizedBox(width: 8),
              if ((inicio || amplia) && alRecordatorios != null) ...[
                BotonLuminoso(
                  key: const Key('boton_notificaciones'),
                  icono: Icons.notifications_outlined,
                  etiqueta: 'Notificaciones',
                  alPulsar: alRecordatorios!,
                ),
                const SizedBox(width: 8),
              ],
              if (inicio || amplia)
                BotonLuminoso(
                  key: const Key('boton_ajustes'),
                  icono: Icons.settings_rounded,
                  etiqueta: 'Ajustes',
                  alPulsar: alAjustes,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class BotonLuminoso extends StatelessWidget {
  const BotonLuminoso({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.alPulsar,
  });

  final IconData icono;
  final String etiqueta;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: marcoLuminoso(context: context, radio: 14),
        child: IconButton(
          tooltip: etiqueta,
          onPressed: alPulsar,
          color: Colors.white,
          icon: Icon(icono),
          constraints: const BoxConstraints.tightFor(width: 46, height: 46),
        ),
      );
}

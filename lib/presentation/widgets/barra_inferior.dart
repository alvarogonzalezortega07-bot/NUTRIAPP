import 'package:material_ui/material_ui.dart';

import '../tema/carpetas.dart';
import 'icono_carpeta.dart';

/// Barra inferior ligera con los mismos iconos 3D de la portada: Perfil,
/// Informes, DIETA ACTUAL (central y destacada), Mis dietas y «Más»
/// (Suplementos, Evolución y buscador). Compra y Escáner no van aquí.
class BarraInferior extends StatelessWidget {
  const BarraInferior({
    super.key,
    required this.activa,
    required this.alSeleccionar,
    required this.alAbrirAlimentos,
  });

  final Carpeta activa;
  final ValueChanged<Carpeta> alSeleccionar;
  final VoidCallback alAbrirAlimentos;

  Future<void> _abrirMas(BuildContext context) async {
    final elegida = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 12),
                child: Text('Más carpetas',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.78,
                children: [
                  for (final c in Carpeta.mas)
                    InkWell(
                      key: Key('mas_${c.name}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(ctx, c),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconoCarpeta(carpeta: c, tamano: 52),
                          const SizedBox(height: 8),
                          Text(c.etiquetaCorta,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: ColoresApp.texto)),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ListTile(
                key: const Key('mas_alimentos'),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                tileColor: ColoresApp.fondo,
                leading: const Icon(Icons.search_rounded),
                title: const Text('Buscador de alimentos',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('Base nutricional completa USDA'),
                onTap: () => Navigator.pop(ctx, 'alimentos'),
              ),
            ],
          ),
        ),
      ),
    );
    if (elegida is Carpeta) alSeleccionar(elegida);
    if (elegida == 'alimentos') alAbrirAlimentos();
  }

  @override
  Widget build(BuildContext context) {
    final masActiva = Carpeta.mas.contains(activa);
    return Material(
      color: Colors.white,
      elevation: 16,
      shadowColor: const Color(0x33000000),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              for (final c in Carpeta.barraIzquierda)
                Expanded(
                  child: _Elemento(
                    key: Key('barra_${c.name}'),
                    etiqueta: c.etiquetaCorta,
                    carpeta: c,
                    color: c.colorOscuro,
                    activa: c == activa,
                    alPulsar: () => alSeleccionar(c),
                  ),
                ),
              Expanded(
                child: _BotonCentral(
                  activa: activa == Carpeta.dietaActual,
                  alPulsar: () => alSeleccionar(Carpeta.dietaActual),
                ),
              ),
              for (final c in Carpeta.barraDerecha)
                Expanded(
                  child: _Elemento(
                    key: Key('barra_${c.name}'),
                    etiqueta: c.etiquetaCorta,
                    carpeta: c,
                    color: c.colorOscuro,
                    activa: c == activa,
                    alPulsar: () => alSeleccionar(c),
                  ),
                ),
              Expanded(
                child: _Elemento(
                  key: const Key('barra_mas'),
                  etiqueta: 'Más',
                  color: ColoresApp.texto,
                  activa: masActiva,
                  alPulsar: () => _abrirMas(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Elemento extends StatelessWidget {
  const _Elemento({
    super.key,
    required this.etiqueta,
    this.carpeta,
    required this.color,
    required this.activa,
    required this.alPulsar,
  });

  final String etiqueta;

  /// Carpeta cuyo icono 3D se muestra; null = botón «Más».
  final Carpeta? carpeta;
  final Color color;
  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final c = carpeta;
    return Semantics(
      button: true,
      selected: activa,
      label: etiqueta,
      excludeSemantics: true,
      child: InkWell(
        onTap: alPulsar,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: activa ? color.withValues(alpha: 0.14) : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: activa ? 1.12 : 1.0,
                child: c != null
                    ? IconoCarpeta(carpeta: c, tamano: 30)
                    : const _IconoMas(),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: activa ? FontWeight.w800 : FontWeight.w500,
                color: activa ? color : ColoresApp.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonCentral extends StatelessWidget {
  const _BotonCentral({required this.activa, required this.alPulsar});

  final bool activa;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activa,
      label: Carpeta.dietaActual.etiquetaCorta,
      excludeSemantics: true,
      child: InkWell(
        onTap: alPulsar,
        customBorder: const CircleBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: activa ? 1.06 : 1.0,
              child: const IconoCarpeta(carpeta: Carpeta.dietaActual, tamano: 42),
            ),
            const SizedBox(height: 1),
            Text(
              Carpeta.dietaActual.etiquetaCorta,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Carpeta.dietaActual.colorOscuro,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón «Más»: cuatro pastillas 3D con los colores de sus carpetas.
class _IconoMas extends StatelessWidget {
  const _IconoMas();

  @override
  Widget build(BuildContext context) {
    Widget pastilla(Carpeta c) => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            gradient: c.degradado,
            borderRadius: BorderRadius.circular(4),
            boxShadow: [
              BoxShadow(
                  color: c.colorOscuro.withValues(alpha: 0.45),
                  blurRadius: 3,
                  offset: const Offset(0, 1.5)),
            ],
          ),
        );
    return SizedBox(
      width: 30,
      height: 32,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            pastilla(Carpeta.suplementacion),
            const SizedBox(width: 3),
            pastilla(Carpeta.evolucion),
          ]),
          const SizedBox(height: 3),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            pastilla(Carpeta.perfil),
            const SizedBox(width: 3),
            pastilla(Carpeta.dietaActual),
          ]),
        ],
      ),
    );
  }
}

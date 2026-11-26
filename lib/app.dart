import 'package:material_ui/material_ui.dart';

import 'application/perfil/repositorio_perfil.dart';
import 'presentation/pantallas/ajustes.dart';
import 'presentation/pantallas/carpeta_pendiente.dart';
import 'presentation/pantallas/inicio.dart';
import 'presentation/pantallas/perfil.dart';
import 'presentation/tema/carpetas.dart';
import 'presentation/tema/tema.dart';
import 'presentation/widgets/barra_inferior.dart';

class NutriApp extends StatelessWidget {
  const NutriApp({super.key, required this.repositorioPerfil, this.reloj});

  final RepositorioPerfil repositorioPerfil;

  /// Permite fijar la fecha en las pruebas. Por defecto, la fecha local.
  final DateTime Function()? reloj;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NUTRIAPP',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(),
      darkTheme: temaOscuro(),
      themeMode: ThemeMode.light,
      home: Armazon(
          reloj: reloj ?? DateTime.now, repositorioPerfil: repositorioPerfil),
    );
  }
}

/// Estructura común: contenido de la carpeta activa + barra inferior.
class Armazon extends StatefulWidget {
  const Armazon(
      {super.key, required this.reloj, required this.repositorioPerfil});

  final DateTime Function() reloj;
  final RepositorioPerfil repositorioPerfil;

  @override
  State<Armazon> createState() => _ArmazonState();
}

class _ArmazonState extends State<Armazon> {
  Carpeta _activa = Carpeta.inicio;

  void _abrir(Carpeta c) => setState(() => _activa = c);

  void _abrirAjustes() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PantallaAjustes()),
    );
  }

  Widget _contenido() {
    switch (_activa) {
      case Carpeta.inicio:
        return PantallaInicio(
          alAbrir: _abrir,
          alAbrirAjustes: _abrirAjustes,
          fecha: widget.reloj(),
        );
      case Carpeta.perfil:
        return PantallaPerfil(repositorio: widget.repositorioPerfil);
      case Carpeta.informes:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.informes, fase: 'Fase 2 (IA local y documentos)');
      case Carpeta.dietaActual:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.dietaActual, fase: 'Fase 1 (generador autónomo)');
      case Carpeta.misDietas:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.misDietas, fase: 'Fase 1 (archivo mensual)');
      case Carpeta.suplementacion:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.suplementacion, fase: 'Fase 4');
      case Carpeta.evolucion:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.evolucion, fase: 'Fase 1 (seguimiento básico)');
      case Carpeta.escaner:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.escaner, fase: 'Fase 3');
      case Carpeta.compra:
        return const PantallaCarpetaPendiente(
            carpeta: Carpeta.compra, fase: 'Fase 3');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _activa == Carpeta.inicio,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _abrir(Carpeta.inicio);
      },
      child: Scaffold(
        body: SafeArea(top: _activa == Carpeta.inicio, child: _contenido()),
        bottomNavigationBar:
            BarraInferior(activa: _activa, alSeleccionar: _abrir),
      ),
    );
  }
}

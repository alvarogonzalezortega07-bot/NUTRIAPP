import 'package:material_ui/material_ui.dart';

/// Ajustes (Fase 1: estructura). La persistencia por usuario se añade junto
/// con la base de datos local cifrada.
class PantallaAjustes extends StatelessWidget {
  const PantallaAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    const opciones = [
      ('Perfil de usuario', 'Nombre, foto o avatar', Icons.account_circle),
      ('Apariencia', 'Clara, oscura o automática', Icons.palette),
      ('Idioma', 'Español', Icons.language),
      ('Tamaño de texto', 'Accesibilidad', Icons.text_fields),
      ('Unidades', 'kg · ml · kcal', Icons.straighten),
      ('Notificaciones', 'Comidas, hidratación, nuevo mes', Icons.notifications),
      ('IA local', 'Gemma 4 E4B · pendiente de descarga', Icons.memory),
      ('Sincronización cifrada', 'Google Drive del usuario', Icons.sync),
      ('Privacidad', 'Consentimientos y datos', Icons.privacy_tip),
      ('Diagnóstico', 'Registro de errores exportable', Icons.bug_report),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('AJUSTES')),
      body: ListView(
        children: [
          for (final (titulo, sub, icono) in opciones)
            ListTile(
              leading: Icon(icono),
              title: Text(titulo),
              subtitle: Text(sub),
              trailing: const Icon(Icons.chevron_right),
              enabled: false,
            ),
        ],
      ),
    );
  }
}

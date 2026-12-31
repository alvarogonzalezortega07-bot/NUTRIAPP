import 'package:material_ui/material_ui.dart';

/// Política de privacidad interna, versionada (SEG-16). La URL pública
/// estable y el correo de contacto los debe aportar Álvaro; no se
/// inventan aquí.
class PantallaPrivacidad extends StatelessWidget {
  const PantallaPrivacidad({super.key});

  static const version = '1';
  static const fecha = '25 de diciembre de 2026';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidad y tus datos')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Text(
            'Política de privacidad de NUTRIAPP',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          SizedBox(height: 4),
          Text('Versión $version · $fecha'),
          SizedBox(height: 16),
          _Apartado(
            'Qué guarda la app',
            'Tu perfil nutricional, planes, mediciones, documentos '
                'clínicos que importes y los ajustes. En modo local se '
                'guardan cifrados en este dispositivo, en un espacio '
                'separado del de cada cuenta Google.',
          ),
          _Apartado(
            'Contraseña de acceso local',
            'Envuelve criptográficamente la clave de tus datos locales. '
                'Sin ella no se pueden abrir, y no hay recuperación: '
                'nadie puede restablecerla por ti.',
          ),
          _Apartado(
            'Continuar con Google',
            'Usa Firebase Authentication: Google/Firebase reciben tu '
                'identificador, correo y nombre para abrir la sesión, '
                'no tus datos de salud. Entrar con Google no pide '
                'permiso de Drive.',
          ),
          _Apartado(
            'Copia en Google Drive',
            'Solo si la activas. Se cifra en el móvil con tu frase de '
                'copia y se guarda en la carpeta privada de la app '
                'privada de la app. Google guarda el archivo cifrado y '
                'metadatos (tamaño y fecha), pero no puede leer su '
                'contenido. Sin tu frase no hay recuperación, ni con '
                'la cuenta Google. Puedes borrarla en Ajustes.',
          ),
          _Apartado(
            'Inteligencia artificial local',
            'La IA local se descarga al dispositivo (unos 3,66 GB desde '
                'Hugging Face) y analiza en el propio teléfono. Tus '
                'documentos no se envían a un servidor de IA. Solo '
                'salen del dispositivo si activas la copia en Drive o '
                'si exportas o compartes un archivo.',
          ),
          _Apartado(
            'Health Connect',
            'Si lo conectas, NUTRIAPP importa las mediciones que '
                'autorizas al abrir la app y al volver a ella. Puedes '
                'revocar el permiso en Health Connect y borrar las '
                'mediciones importadas desde Evolución.',
          ),
          _Apartado(
            'Exportaciones y PDF',
            'Las copias .nutriapp van cifradas con la contraseña que '
                'elijas. Los PDF que compartes no van cifrados: quien '
                'los reciba podrá leerlos.',
          ),
          _Apartado(
            'Borrar tus datos',
            'En Ajustes → Cuenta y seguridad puedes bloquear el acceso, '
                'borrar la copia de Drive, borrar los datos de este '
                'dispositivo y eliminar la cuenta de NUTRIAPP (usuario '
                'de Firebase y permiso OAuth). Eso no borra tu cuenta '
                'de Google, ni archivos que ya hayas exportado o '
                'compartido, ni los datos en Health Connect.',
          ),
        ],
      ),
    );
  }
}

class _Apartado extends StatelessWidget {
  const _Apartado(this.titulo, this.texto);
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(texto, style: const TextStyle(height: 1.4)),
        ],
      ),
    );
  }
}

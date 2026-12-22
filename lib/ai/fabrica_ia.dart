/// Elige el motor de IA según la plataforma: Gemma 4 en Android; sin IA en
/// la vista previa web.
library;

export 'fabrica_ia_web.dart' if (dart.library.io) 'gemma/motor_gemma.dart'
    show crearMotorIa;

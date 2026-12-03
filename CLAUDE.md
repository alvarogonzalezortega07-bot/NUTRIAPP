# NUTRIAPP — reglas del repositorio

Fuente de requisitos: documento maestro NUTRIAPP v2.2 (módulos 01–28). Diseño de
referencia: lienzo «NUTRIAPP — Diseño smartphone y tablet».

## Arquitectura por capas (obligatoria)
- `lib/domain/` — Dart puro. Motor nutricional, reglas, restricciones. Sin Flutter, sin IA, sin E/S.
- `lib/application/` — casos de uso (pendiente).
- `lib/data/` — base local cifrada, archivos, sincronización (pendiente).
- `lib/ai/` — interfaz `MotorAnalisis`; implementación Gemma 4 E4B con retroceso a E2B (pendiente).
- `lib/presentation/` — interfaz Flutter. Solo depende de las capas inferiores.
- Las dependencias apuntan siempre hacia el dominio.

## Calidad
- Cada cambio debe pasar en CI: `flutter analyze`, `flutter test` y, si el mensaje del commit contiene `[apk]`, `flutter build apk`.
- El estado y los registros de CI se publican en la rama `ci-status` (STATUS.md + *.log).
- Toda fórmula del motor lleva prueba unitaria con valores comprobados a mano.
- La IA propone; el motor calcula y valida. Nunca presentar estimaciones como certezas.
- Datos sanitarios nunca en el repositorio. Modelos de IA nunca en el repositorio.
- Revisión profunda (código, datos, arquitectura, interfaz, seguridad) al cerrar cada fase.

## Plataforma
- Android primero (dispositivo de referencia: Xiaomi Pad 6S Pro, 8 GB RAM). iOS después.
- La carpeta `android/` la genera CI con `flutter create`; solo se versionan los archivos que se personalicen.

## Pendientes obligatorios (no olvidar)
- HECHO: generador con 326 alimentos mediterráneos (USDA CC0), roles culinarios, raciones, frecuencia y pruebas.
- HECHO: licencia BEDCA verificada — exige autorización expresa de AESAN/BEDCA para reproducción electrónica; no se incorpora sin ella.
- HECHO: PDF mensual del plan; lista de la compra desde el plan vigente.
- HECHO: sustitución inteligente, analizador de salud de alimentos (FSA 2016 + Reg. 1924/2006), informe nutricional completo (botón en PERFIL), carpetas 3D realistas, interiores animados, recorrido de interacción con pautas de accesibilidad.
- Calidad CI: bash con pipefail; capturas visuales en ci-status/capturas para revisar el diseño.
- HECHO: suplementación, evolución, hidratación (dentro de DIETA ACTUAL), copia de seguridad 100 % automática (llave_auto.json + reglas clientSideEncryption).
- HECHO: INFORMES CLÍNICOS con Gemma 4 E4B→E2B (flutter_edge_ai + LiteRT-LM, modelo descargado en el dispositivo): todos los folios, clasificación automática, motor clínico con umbrales verificados, resumen visual en Informes y Perfil, dieta personalizada.
- Cabecera única por apartado (título + Inicio/Atrás) en la barra superior; pulsadores cuadrados.
- HECHO: actualización automática NATIVA (Actualizador.kt): CI publica APK + version.json (SHA-256) en el repo público NUTRIAPP-actualizaciones (secreto ACTUALIZACIONES_TOKEN); Android comprueba al abrir/volver y cada 30 min con JobScheduler (también con la app cerrada y tras reiniciar), descarga reanudable, verifica la huella e instala con PackageInstaller (USER_ACTION_NOT_REQUIRED) al salir de la app. Botón INICIO central en la barra inferior.
- HECHO: prueba E2E real de la autoactualización (workflow e2e.yml, emulador Android 14 y 15, commit con `[e2e]`): sin permiso abre la pantalla de Android; v1000→1001 al salir de la app; 1001→1002 con la app cerrada. No publicar cambios del actualizador sin E2E verde.
- HECHO: iconos 3D renderizados con Blender/Cycles en CI (herramientas/iconos3d, workflow iconos.yml → rama iconos-render); mismos en portada, barra inferior y cabeceras.
- HECHO: Ajustes funcionales: tamaño de texto persistente, IA local (estado + prueba real de Gemma), diagnóstico copiable, botón de permiso de actualizaciones.
- HECHO: modelo Gemma descargado por la propia app en un servicio en primer plano (DescargaModelo.kt; NO usar DownloadManager: HyperOS deja en espera descargas grandes por datos). Arranca al abrir la app y tras cada actualización (MY_PACKAGE_REPLACED), reanuda, verifica SHA-256 y persiste entre versiones. E2E con descarga real (job «modelo»). Lectura rápida del motor para analíticas (lectura_rapida.dart), Gemma solo para lo clínico.
- Lección (v98): Android 15 congela el proceso al salir de la app; toda descarga que deba seguir en segundo plano va en un trabajo de JobScheduler o un servicio en primer plano, nunca en un hilo suelto. El E2E de actualización usa Skia (NUTRIAPP_IMPELLER=false) porque Impeller tumba la GPU por software del emulador; el APK publicado lleva Impeller.
- HECHO: publicación sin correos: una sola release fija «actual» en NUTRIAPP-actualizaciones cuyos archivos se sustituyen (no crear releases nuevas).
- HECHO: iconos de estilo IA/holográfico (referencia del usuario): escenas propias por apartado, colores vivos.
- DECISIÓN (v140): el apartado ESCÁNER DE ALIMENTOS se eliminó a petición del usuario (pantalla, servicio, Open Food Facts, mobile_scanner y permiso de cámara). EVOLUCIÓN Y PROGRESO ocupa su lugar en la portada y en la barra inferior. La portada usa las imágenes del diseño de referencia (assets/portada) con zonas táctiles encima.
- DECISIÓN (v16x): portada con piezas separadas — carpetas dibujadas con Flutter (CarpetaHolografica), ilustraciones HD (assets/portada/ilu_*), rótulos y marca con Montserrat (OFL, assets/fonts), holograma IA vectorial y distribución calculada (DistribucionPortada, vertical/horizontal) probada en 13 formatos (test/presentation, capturas portada_*). Copia previa en la rama respaldo-v161.
- HECHO (v17x): copias diarias como instantáneas inmutables (application/copias/instantaneas.dart): ID y fecha, SHA-256 del contenido, verificación tras escribir, restauración que antes guarda el estado actual, retención 30 días + 1/mes 12 meses, cifradas con la clave del dispositivo en `instantaneas/` (excluida de la copia en la nube por el límite de 25 MB). Registro de auditoría de cambios (registro/cambios.bin: fecha, documento, tipo, propietario, versión anterior). Sin backend: no hay sincronización entre dispositivos ni separación por cuentas en servidor (un único perfil local).
- HECHO (v17x): notificaciones reales (Avisos.kt, AlarmManager inexacto + POST_NOTIFICATIONS, reprogramación tras reinicio con ReceptorArranqueAvisos; horas de comidas editables) y Health Connect real (Salud.kt, connect-client 1.1.0, solo LECTURA de peso, grasa y altura; importa a Evolución sin duplicar ni sobrescribir). Decisiones del usuario: el escáner sigue eliminado y la barra inferior se mantiene con 6 accesos + INICIO.
- HECHO (v176): icono nuevo (mipmap + icono adaptable mipmap-anydpi-v26, fondo #031026); portada con ilustraciones completas (rótulos del diseño retirados de la imagen) y rótulos con un único tamaño y estilo (CarpetaHolografica.tamanoComun); estilo de las referencias de Ajustes y Perfil en toda la app (FondoConfort azul tecnológico, decoracionPanel, FilaAjuste, pildora, PanelInterior, TarjetaHolograma, tema de campos e interruptores verdes).
- HECHO (v18x, prompt premium): paleta del documento (azul noche/petróleo, vidrio azul hielo #DDF8FF→#9AD8EC, campos #EFFBFF/#8CC8DA, texto #092A43, interruptor #17C943); portada con la composición de la referencia también en tableta horizontal (móvil horizontal: tres columnas); cabeceras e iconos interiores con la misma ilustración de la portada (ilu_*); interruptor real de copia automática (PreferenciasGenerales.copiaDiaria). Copia previa en la rama respaldo-v176.
- HECHO (v19x, prompt correcciones portada/Gemma): fondo ÚNICO del ecosistema (assets/portada/fondo_ecosistema.jpg, limpio de la referencia; FondoEcosistema en la raíz de app.dart, también en interiores con velo) en lugar de fondo_cabecera/medio y decos recortadas; portada con marca compacta y lema aparte, DIETA ACTUAL ≤ 1,28 y plataforma IA bajo ella, rótulos por grupos (superiores, laterales, DIETA) sin guiones; pestañas de Ajustes grandes; familia de iconos por significado (iconos_color.dart). Gemma: especificación FIJADA en lib/ai/gemma/modelos_gemma.dart (no del catálogo del paquete, que cambia de revisión), «Lista» solo tras inferencia de comprobación, StatFs antes de descargar, retroceso a E2B tras 2 fallos en sesiones distintas; contador `descargas` en estado_ia.txt y E2E que comprueba que no se redescarga. Informes: el usuario puede descartar (y restaurar) un valor mal leído. Decisiones del usuario (3 dic): escáner sigue eliminado; barra 6 + INICIO.
- HECHO (v20x, portada = diseño matriz): carpetas, plataforma IA, marca y pulsadores RECORTADOS del propio diseño (assets/portada/c2_*, m_logo, boton_*), colocados con las proporciones exactas (DisenoMatriz); EVOLUCIÓN sobre la carpeta turquesa del escáner vaciada; fondo del diseño alineado con las carpetas en tableta vertical; móviles alargados en filas de dos (ModoPortada.movil) con las mismas piezas; barra con filo cian y ámbar.
- HECHO (v21x, prompt seguridad/copias/cuentas): portada 8.1 — fondo global único en la raíz (sin capa repetida en Inicio), misma composición del modelo en móvil y tableta (sin reordenar; ModoPortada.movil eliminado), bandas de rótulo limpias en c2_*. Servidor Firebase en firebase/ (reglas por cuenta, copias diarias 03:15 Madrid inmutables y verificadas con SHA-256, retención 30 d + 12 mensuales, vigilancia de cuentas sin copia en 26 h, restauración que guarda antes el estado, eliminación de cuenta con confirmación) con 11 pruebas en emuladores (workflow firebase.yml, rama firebase-status). Despliegue automático cuando exista el secreto FIREBASE_SERVICE_ACCOUNT. Decisión del usuario: solo Android con cuentas de Google (sin iOS/Apple).
- HECHO (v22x, portada desde cero): fondo vectorial «red neuronal» (FondoIA, sin imágenes; fondo_ecosistema.jpg y recortes c2_* retirados), carpetas vectoriales idénticas (CarpetaHolografica con `unidad` común: mismo radio, pestaña y borde), laterales altas, núcleo IA vectorial (PintorNucleoIa) y red de conexiones por los huecos (PintorConexiones). Vertical si alto > ancho; en horizontal (también tableta) tres columnas a todo el ancho. Ilustraciones (v226): SIEMPRE enteras (BoxFit.contain, sin recortes), la mayor caja con su proporción dentro del panel con margen, parte baja por detrás del título y conjunto dibujo+título centrado (CarpetaHolografica.colocacion, probado en los 13 formatos).
- PENDIENTE (requiere proyecto Firebase del usuario: plan Blaze + google-services.json + secreto): cliente con «Continuar con Google», espacio local por uid, cola de sincronización y restauración en otro dispositivo.
- Siguientes: modo oscuro completo, multiperfil con PIN, sincronización cifrada con backend (requiere servicio con autenticación por usuario), recetario.

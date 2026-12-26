# Seguridad NUTRIAPP — decisiones y política (Fase 6C)

## Cifrado local (SEG-17)
- Documentos: AES-256-GCM v2 con AAD `NUTRIAPP-DOC-v2:<documento>`.
  Los archivos v1 (sin AAD) se siguen leyendo y se reescriben como v2
  en la siguiente escritura. Un documento trasplantado a otro nombre
  no descifra.
- Binarios (originales, instantáneas, registro): cabecera `NA2` con
  AAD `NUTRIAPP-BIN-v2:<archivo>`; el formato legado se sigue leyendo.
- La clave en memoria y la caché de documentos caducan tras 15 min
  sin uso. Con contraseña de acceso local hay que desbloquear de
  nuevo; con Keystore se relee la clave.
- Opciones de `flutter_secure_storage` explícitas con
  `resetOnError: false` (un error nunca borra la clave). No se activa
  EncryptedSharedPreferences ni se cambian algoritmos en caliente:
  hacerlo huérfanaría la clave de las instalaciones existentes. Una
  migración futura debe leer con las opciones antiguas, escribir con
  las nuevas y verificar antes de borrar la antigua.
- Contraseñas nuevas (acceso local y copia exportada): mínimo 12
  caracteres. Las existentes más cortas siguen entrando/abriendo.

## Rotación de clave
La clave de datos rota cuando: se migra el respaldo en claro legado
(SEG-01), el usuario cambia la contraseña que la envuelve, o se
detecta compromiso del dispositivo. La rotación recifra todo el
espacio (documentos, historial, binarios, instantáneas y registro)
con diario reanudable. No hay rotación periódica automática: sin
compromiso, rotar no aporta y arriesga los datos; se revisa en cada
auditoría.

## Drive (SEG-09)
Duplicados con el mismo nombre se resuelven de forma determinista
(más reciente, mayor `version`, menor id). Antes de sobrescribir se
relee la `version` remota (precondición): si otro dispositivo
escribió, la subida se rechaza (412) y se pide resolución explícita.
Un dispositivo nuevo con copia en Drive avisa antes de sobrescribir.

## Residuos (SEG-13) y pantalla (SEG-14)
`sesion.json` guarda solo método y uid. Las notificaciones no llevan
kcal y en pantalla bloqueada muestran un aviso genérico
(VISIBILITY_PRIVATE). El diagnóstico copiable sanea nombres de
archivo, correos y rutas. Cancelar compartir no marca la copia como
hecha. La privacidad visual opcional (Ajustes → Cuenta y seguridad)
aplica FLAG_SECURE: sin capturas ni miniatura en recientes.

## Android (SEG-18) y logs (SEG-20)
Receptores exportados solo para BOOT_COMPLETED/MY_PACKAGE_REPLACED,
con validación de acción en código; el resto no exportados y con
validación de extras. El extra E2E solo se honra en arranque
explícito sin acción/datos (laboratorio); su impacto residual es
omitir actualización/reanudación del modelo en esa sesión. Sin
trazas Log/debugPrint en producción (solo depurable o define E2E).
El registro de cambios e instantáneas llevan el propietario real del
espacio (huella corta de cuenta en Google, sin uid en claro).

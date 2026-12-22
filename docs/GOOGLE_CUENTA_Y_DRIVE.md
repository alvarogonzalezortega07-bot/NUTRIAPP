# Cuenta Google y copia cifrada en Drive `appDataFolder`

Bot 5 · DAT-02 y DAT-03. Plan **Spark** (gratis). Firebase solo autentica.
Ningún dato personal o clínico se guarda en Firestore, Storage, Realtime
Database ni Functions del proyecto.

## Acceso

- **Usuario y contraseña (modo local):** carpeta `cuentas/local/`. La
  credencial se deriva con Argon2id y se guarda en
  `cuentas/local/credencial_acceso.json` (nunca la contraseña). Funciona
  sin red y sin `google-services.json`.
- **Continuar sin cuenta** en Ajustes cierra la sesión de Google y vuelve
  al modo local, sin mezclar carpetas.
- **Continuar con Google:** Firebase Authentication + Google Sign-In.
  Carpeta `cuentas/google/<uid>/`. Pedir el alcance
  `https://www.googleapis.com/auth/drive.appdata`.
- Al entrar, salir o cambiar de cuenta **no** se copian datos de una
  carpeta a otra.

Si Firebase no está configurado (falta el JSON), el botón informa y el
modo local sigue igual.

## Cifrado de la copia en Drive

Diseño `NUTRIAPP-DRIVE` v1 (`lib/data/copias/cifrador_drive.dart`):

1. **DEK** de 32 bytes aleatorios por cuenta. Cifra el paquete (documentos
   y originales) con **AES-256-GCM** y un nonce de 12 bytes nuevo en cada
   copia. El texto claro no sale del dispositivo.
2. **Sobre** `nutriapp.sobre` en `appDataFolder`: envuelve la DEK con
   AES-256-GCM. La KEK se deriva así:
   `KEK = HKDF-SHA256(ikm = UTF-8(uid Firebase), salt = 16 bytes,
   info = "NUTRIAPP-DRIVE-KEK-v1")`.
3. El `uid` no es un secreto. El sobre liga el criptograma a esa cuenta y
   permite restaurar en otro aparato (Xiaomi 18 Pro ↔ Xiaomi Pad 6S Pro)
   con el mismo inicio de sesión, sin otra contraseña.
4. En el teléfono, la DEK vive también en el almacén cifrado de
   `cuentas/google/<uid>/`. En un móvil nuevo se recupera desde el sobre.
5. Si cambia un byte del criptograma, del nonce o del MAC, AES-GCM falla
   y no se restaura nada.

Archivos en `appDataFolder`: `nutriapp.sobre` y `nutriapp.copia`.

Amenaza aceptada: quien comprometa por completo la cuenta Google y esa
carpeta podría desenvolver la DEK. Drive ya limita `appDataFolder` a esta
aplicación y a esa cuenta. El cifrado en el cliente impide que Drive
guarde datos clínicos en claro.

## Cola sin red

Si no hay conexión o Drive responde 5xx, la petición queda en
`drive_cola` de la cuenta Google. Al volver la red se reintenta sola,
como máximo 5 veces; después hay que pulsar «Hacer copia ahora».
Los datos locales no se pierden.

Si Drive tiene una copia más reciente que la última subida correcta, la
primera pulsación de «Hacer copia ahora» avisa del conflicto; la segunda
sustituye.

## Secreto de CI

El repositorio es público. **No** se versiona `google-services.json`.

1. En Firebase Console (Spark): Authentication → Google; app Android
   `es.nutriapp.nutriapp` con SHA-1/SHA-256 de la firma; Drive API;
   pantalla de consentimiento con el alcance `drive.appdata`.
2. Codificar el JSON: `base64 -w0 google-services.json`.
3. Guardarlo como secreto de Actions `GOOGLE_SERVICES_JSON_BASE64`.
4. CI ejecuta `.github/scripts/inyectar_google_services.sh`. Si el
   secreto no está (PR, fork), Gradle omite el plugin
   `com.google.gms.google-services` y la APK de depuración compila.

No hace falta el plan Blaze ni `FIREBASE_SERVICE_ACCOUNT` para este
cliente.

## Pendiente físico

La descarga real, el consentimiento OAuth y la restauración cruzada
Xiaomi 18 Pro ↔ Pad 6S Pro solo se pueden dar por buenos en los
dispositivos de Álvaro, con el proyecto Spark ya configurado.

# Cuenta Google y copia cifrada en Drive `appDataFolder`

Bot 5 · DAT-02 y DAT-03. Plan **Spark** (gratis). Firebase solo autentica.
Ningún dato personal o clínico se guarda en Firestore, Storage, Realtime
Database ni Functions del proyecto.

## Acceso

- **Usuario y contraseña (modo local):** carpeta `cuentas/local/`. La
  contraseña envuelve criptográficamente la clave de datos (Argon2id +
  AES-256-GCM con AAD, registro v2 en `credencial_acceso.json`; el v1 se
  migra al primer acceso correcto). Sin ella la clave no está en el
  Keystore ni en memoria; hay freno de intentos, rebloqueo a los 5 min en
  segundo plano y botón «Bloquear ahora» (SEG-04). Funciona sin red.
- **Continuar sin cuenta** en Ajustes cierra la sesión de Google y vuelve
  al modo local, sin mezclar carpetas.
- **Continuar con Google:** Firebase Authentication + Google Sign-In.
  Carpeta `cuentas/google/<uid>/`. Entrar **no** pide el alcance de Drive;
  solo se pide al activar/hacer la copia, con gesto del usuario, y el
  token se vincula a la identidad Firebase activa (SEG-06/16).
- Al entrar, salir o cambiar de cuenta **no** se copian datos de una
  carpeta a otra.

Si Firebase no está configurado (falta el JSON), el botón informa y el
modo local sigue igual.

## Cifrado de la copia en Drive

Diseño `NUTRIAPP-DRIVE` v2 (SEG-02, `lib/data/copias/cifrador_drive.dart`):

1. **DEK** de 32 bytes aleatorios por cuenta. Cifra el paquete con
   **AES-256-GCM**, nonce nuevo y AAD ligado a cuenta y fecha.
2. **Sobre v2** `nutriapp.sobre`: envuelve la DEK con una KEK derivada de
   la **frase de copia del usuario** (mín. 12 caracteres, Argon2id OWASP)
   y AAD ligado al `uid`. Con los dos archivos de Drive, sin la frase, no
   se puede descifrar nada. Google guarda criptogramas y metadatos.
3. **Sobre v1 heredado** (KEK derivada del `uid`, autodescifrable): solo se
   lee para no perder copias antiguas, con aviso. Al crear la frase se
   migra rotando la DEK y subiendo sobre v2 + copia nueva; mientras tanto
   las subidas se pausan. Sin frase no hay recuperación, ni con la cuenta.
4. En el dispositivo la DEK vive en el almacén cifrado de
   `cuentas/google/<uid>/` y nunca se exporta (SEG-05). En un móvil nuevo
   se recupera desde el sobre con la frase.
5. Cualquier alteración hace fallar AES-GCM: no se restaura nada.
6. Borrado (SEG-08): Ajustes permite borrar la copia de Drive, los datos
   del dispositivo por espacio y eliminar la cuenta (Drive → revocar
   OAuth → usuario Firebase → datos locales de esa cuenta), con
   confirmación escribiendo BORRAR. No borra la cuenta de Google.

Archivos en `appDataFolder`: `nutriapp.sobre` y `nutriapp.copia`.

## Cola sin red

Si no hay conexión o Drive responde 5xx, la petición queda en
`drive_cola` de la cuenta Google. Al volver la red se reintenta sola,
como máximo 5 veces y sin UI OAuth en segundo plano; después hay que pulsar «Hacer copia ahora». Si falta la frase de copia, la cola se pausa.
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

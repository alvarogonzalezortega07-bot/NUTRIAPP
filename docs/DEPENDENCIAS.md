# Dependencias y deuda (QA-19)

Estado tras la Fase 6D (26 dic 2026). `pubspec.lock` versionado y
`pub get --enforce-lockfile` en CI: nada se resuelve «a lo último» sin PR.

## Fijadas a propósito (no subir sin validación)

| Dependencia | Versión | Motivo |
|---|---|---|
| `flutter_edge_ai` | 2.9.1 | Runtime Gemma publicado en 0.1.363; subir exige validación física E4B/E2B. |
| `flutter_edge_ai_litertlm` | 1.24.0 | Ídem; el lock impide 1.24.1/1.25 sin validar. |
| `share_plus` | ≥11 <13.1 | 13.1+ exige win32 6, incompatible con el complemento Windows de `flutter_secure_storage` 9. |
| `flutter_secure_storage` | ^9.2.2 | Almacén de claves; migrar a 10 exige probar migración de datos en dispositivo. |
| `archive` | ^4.7.1 | QA-19: antes `any`; ahora fijado y vigilado por Dependabot. |

Dependabot ignora el runtime IA y `share_plus` (ver `.github/dependabot.yml`);
el resto llega por PR semanal revisado con la batería completa.

## Plan de actualización por incompatibilidad

1. **`flutter_secure_storage` 9 → 10** (desbloquea `share_plus` 13 y
   `file_picker` 13): probar en Xiaomi 18 Pro que la clave existente se lee
   tras actualizar (migración de `EncryptedSharedPreferences`); solo
   entonces subir `share_plus` y retirar el cap.
2. **`flutter_lints` 5 → 6**: al cerrar 6D, `flutter analyze` está a 0
   infos; subir en PR propio y corregir los lints nuevos sin mezclar con
   funcionalidad.
3. **Variante web legacy** (`flutter_secure_storage_web` rompe WASM): el
   producto es Android y la preview web es manual (QA-23); se revisa si la
   web pasa a ser producto.
4. **Duplicidades transitivas**: revisar con `flutter pub deps` en cada PR
   de Dependabot; ninguna dependencia git/path (verificado en auditoría).

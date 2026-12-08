# NUTRIAPP — auditoría y relevo v0.1.359

**Fecha:** 8 de diciembre de 2026  
**Producción:** 0.1.359 (build 359), release fija `actual`  
**Código publicado:** `main` SHA `51ac57780dfae54252d0435dd1d0249cd62687ad` (PR #22)  
**Actions de producción:** run `48045855469` (run 377), concluido correctamente.  
**Modelo/runtime declarados en el manifiesto:** Gemma 4 E4B, revisión `2eee7ac325f20eb8c9ac1d0e972f7c84663062da`; `flutter_edge_ai_litertlm@1.23.1`.

## 1. 📊 Resumen ejecutivo, IA y estado térmico

Se publicó v0.1.359 con un cambio acotado: Gemma ya no redacta el comentario opcional de dieta/evolución al abrir una pantalla. Solo empieza si el usuario toca **Consultar a Gemma**. Si la inferencia falla, **Reintentar** inicia una nueva solicitud. La suite widget cubre navegación sin IA, solicitud explícita y recuperación tras un fallo transitorio.

El resto de la auditoría integral no está certificado como terminado. La gestión existente serializa inferencias, limita contexto, libera recursos por inactividad/presión de memoria y consulta el estado térmico antes/durante operaciones. Sin embargo, no se midieron temperatura, CPU, RAM, batería ni coexistencia en un teléfono físico en esta iteración. El SHA del modelo se verificó en runner Linux en una ejecución anterior, pero no se completó carga e inferencia de ese E4B en Android. Por ello no asigno una probabilidad global del 95 %: no hay evidencia física suficiente para sostenerla.

**Firebase queda expresamente pendiente**, según la indicación del usuario. La versión publicada no incorpora sincronización remota ni debe presentarse como copia en la nube de los datos personales.

## 2. 🔍 Hallazgos y causa raíz por áreas

| Área | Estado | Hallazgo y efecto |
|---|---|---|
| 1. Offline y reconexión | 🟡 Parcial | Las operaciones locales usan almacenamiento cifrado. No hay sincronización remota de datos clínicos conectada/verificada; no es posible afirmar que los cambios offline se suban al reconectar. Firebase se excluyó. |
| 2. Persistencia y respaldos | 🟡 Parcial | Hay almacenamiento cifrado local, snapshots con verificación y copias exportables. GitHub respalda código, no datos de salud. La restauración del snapshot aplica documentos de uno en uno: un cierre a mitad puede dejar una restauración parcial; falta prueba de interrupción/rollback. |
| 3. Parámetros y activación | 🟢 Para el cambio de pantalla | El widget `ComentarioIa` consultaba el asistente desde `didChangeDependencies`; construir la vista disparaba caché/estado del motor y posible inferencia aunque la persona solo navegase. Se eliminó esa activación implícita. |
| 4. Reglas de Gemma | 🟢 Parcial | Los comentarios de IA ahora requieren toque. El IMC y la generación del plan permanecen deterministas; Gemma no es autoridad para cifras o raciones. Los documentos pendientes se analizan al adjuntar/solicitar reanudación. |
| 5. Gemma, calor y segundo plano | 🟡 Parcial | La cola evita inferencias concurrentes y el guardado clínico conserva checkpoints. Si Android termina el proceso, el análisis no está garantizado que siga ejecutándose: se recupera al volver a abrir/reanudar el módulo. El transporte de modelo E4B probado con fixture no equivale a inferencia real. |
| 6. ChatGPT/Claude/publicación | 🟢 Trazable | PR #22 se trabajó en rama propia, se integró por squash tras CI verde y la APK se compiló desde el SHA de `main`. |
| 7. UI y táctil | 🟡 Parcial | CI aprobó pruebas Flutter, capturas y recorridos simulados para móvil/tableta. No cubren precisión táctil ni fluidez en dispositivo físico. |
| 8. Listeners e interferencias | 🟡 Parcial | Existe liberación de recursos por ciclo de vida/presión de memoria y serialización del motor. No se midió convivencia con Spotify/WhatsApp ni estrés sostenido en dispositivo. |
| 9. Errores y bloqueos | 🟢 Para el cambio; 🟡 global | Análisis estático, pruebas Flutter, capturas, web, build, firma y publicación pasaron en run 377. Esto no sustituye pruebas de cierre de proceso, migración de datos, inferencia E4B real ni pruebas físicas. |

### Riesgo relevante que permanece

- **P1, continuidad de documentos:** el sistema guarda progreso, pero el Android actual no mantiene una inferencia E4B garantizada tras muerte/suspensión del proceso. No se ha añadido un servicio de inferencia de larga duración: la implementación requiere validar el caso permitido por Android/Play, consumo, reinicio y dispositivo antes de adoptarla.
- **P1, persistencia remota:** la app no puede asegurar copia/sync en nube hasta completar el trabajo de Firebase.
- **P1, restore interrumpido:** la restauración por múltiples escrituras no ofrece atomicidad entre todas las claves.
- **P1, rendimiento térmico real:** la protección está implementada en código, pero no hay evidencia de temperaturas/uso de recursos en móvil físico.

## 3. 🛠️ Solución aplicada y código

### Cambio publicado

- `lib/presentation/widgets/comentario_ia.dart`, widget `ComentarioIa`: se retiró la llamada desde `didChangeDependencies`; el primer Future solo se crea tras la acción del usuario. Cambio de `clave` o `instruccion` restablece el widget a estado no solicitado. Error devuelve texto discreto y un botón funcional de reintento.
- `test/presentation/comentario_ia_test.dart`: dos pruebas widget: abrir la vista no llama a `info()` ni a inferencia, y el fallo transitorio puede reintentarse con éxito.
- No se tocaron almacenes, esquemas, documentos clínicos, backup, runtime/modelo, ni Firebase.

### Diseño nutricional que se conserva

`ServicioDietas.generar()` lee el perfil y la valoración clínica persistida, valida parámetros y genera el plan mediante `GeneradorDietas` en isolate cuando aplica. `ServicioInterpretacionImc` mantiene el cálculo numérico determinista. Así se evita delegar aritmética o restricciones de seguridad alimentaria al texto libre del modelo.

**Límite funcional:** “Generar dieta” no ejecuta actualmente una inferencia Gemma que recoja literalmente el contenido de todas las pestañas. Usa los datos estructurados de perfil y el resultado clínico que el motor sabe consumir. No he cambiado este flujo para evitar introducir una generación no validada de cantidades/macros sin pruebas y validadores equivalentes.

## 4. 🔗 Trazabilidad ChatGPT/Claude y versión

- Rama de implementación: `chatgpt/ia-explicita-20261208`.
- Pull request: [#22 — prevenir inferencias al navegar](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/pull/22), integrado.
- Commit de producción: `51ac57780dfae54252d0435dd1d0249cd62687ad`.
- Run de producción: `48045855469`, run number 377.
- Release: [APK NUTRIAPP vigente](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app-release.apk).
- Manifiesto `version.json`: v0.1.359, build 359, commit anterior, run 48045855469, Gemma E4B/runtime 1.23.1.
- APK: 128.674.698 bytes; SHA-256 `3503efab470f1d2b667328dd238007bedca2672975f68e6473be5809149c81ad`.
- Certificado SHA-256: `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
- Comprobación cruzada: el artefacto de Actions `16160954618` contiene una APK de 128.674.698 bytes con el mismo SHA-256 que el asset de la release; el digest reportado por la API de GitHub coincide. El SHA-256 del JSON creado en CI coincide con el digest del asset `version.json` de la release.
- Fuente de código compartida: el repositorio GitHub. Claude debe hacer fetch de `main` y comprobar el SHA antes de editar. La release `actual` es la versión publicable; ramas no fusionadas no deben tratarse como producción.
- No se publicaron datos personales, modelos privados ni credenciales.

## 5. ✅ Verificación y pendientes

### Evidencia automatizada de v0.1.359

- [x] Flutter analyze.
- [x] Suite `flutter test`, incluidas 2 pruebas nuevas del widget de Gemma.
- [x] Capturas automatizadas de interfaz.
- [x] Compilación web.
- [x] APK de producción compilada y firma verificada.
- [x] Manifiesto `version.json` generado y publicado.
- [x] Release `actual` sustituida y metadata/digests contrastados.
- [x] Correspondencia commit de producción `51ac577...` ↔ Actions run 377 ↔ manifiesto v0.1.359.
- [ ] Descarga, hash, carga e inferencia de E4B real en Android. El hash del archivo verificado en Linux en el run `47930783073` no demuestra inferencia móvil.
- [ ] Análisis documental en segundo plano después de suspensión/muerte del proceso y reanudación automática sin abrir módulo.
- [ ] Temperatura, RAM, CPU/GPU/NPU, batería y sesiones de 5/30/120 min en móvil.
- [ ] Convivencia real con Spotify y WhatsApp.
- [ ] Upgrade 0.1.358→0.1.359 en dispositivo preservando perfil/documentos/ajustes.
- [ ] PDF/Word/imagen anonimizados hasta 100+ páginas, OCR, cobertura, tiempos y memoria.
- [ ] Restore interrumpido, rollback y reanudación segura; no probar con datos reales.
- [ ] Sincronización/backup cloud y aislamiento por usuario: **Firebase pendiente por instrucción**.
- [ ] Gestos/orientaciones en teléfono y tablet físicos.
- [ ] Confirmar campos resumen/gráficas que siguen sin rellenar y su comportamiento bajo solicitud explícita.

**Criterio de aceptación pendiente:** no afirmar 95 % de probabilidad global ni estabilidad térmica definitiva hasta ejecutar y registrar las comprobaciones físicas, restauración interrumpida y nube de la lista. La publicación 0.1.359 corrige un fallo concreto de activación de Gemma, no certifica el resto de esta auditoría.

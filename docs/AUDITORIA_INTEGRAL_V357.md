# Auditoría integral de NUTRIAPP — estado previo a 0.1.357

Fecha de revisión: 7 de diciembre de 2026  
Versión pública confirmada: 0.1.356  
Próxima versión prevista: 0.1.357  
Código integrado bajo revisión: `main` en `af13a14aca6741a81abef833b295abcf623081bf`  
Corrección adicional en revisión: PR #4, rama `chatgpt/audit-completion-v357`, SHA `da856ca9da55068bd2b4ff892681fe88fe81965b`.

## Decisión

**NO PUBLICAR TODAVÍA.** El adjunto contiene requisitos que no están todos corregidos ni verificados. No se debe presentar la 357 como cumplimiento completo. El CI de `main` pasó análisis, pruebas Flutter y compilación web; la matriz de actualización automática pasó en emuladores Android 14 y 15. La prueba de descarga real de Gemma y el CI del PR #4 seguían en curso al actualizar este informe. No se ha compilado ni publicado una APK 357.

## Estado por bloques del adjunto

| Apartado(s) del adjunto | Estado | Evidencia y trabajo pendiente |
|---|---|---|
| 1–3. Misión, protección, versión y respaldo | 🟢 Verificado | La release pública corresponde a v356; existe `respaldo-v356`. La revisión trabaja en ramas y preserva el SHA de v356. |
| 4. Investigación forense del rendimiento | ⚪ No verificado | No hay perfiles, Logcat, ANR, heap dumps ni mediciones de referencia de un teléfono. No se ha demostrado una causa raíz de cierres, calor o retrasos; no atribuirlos a una causa concreta. |
| 5–6. Arquitectura e interacción | 🟡 Parcial | Hay pruebas widget, navegación e interacciones automatizadas. No se ha probado cada control, cientos de gestos, todos los tamaños y orientaciones en teléfonos/tablets reales. |
| 7. Memoria RAM | 🟡 Parcial | El motor libera Gemma ante presión de memoria/segundo plano y la caché Flutter tiene límite fijo de 320 MiB. Ese valor no es adaptativo; falta medir RAM real y definir perfiles por dispositivo. |
| 8. Temperatura, CPU, GPU y energía | ⚪ No verificado | No hay mediciones térmicas/energéticas ni prueba de regulación térmica en un dispositivo. No declarar resuelto. |
| 9. Spotify, WhatsApp y coexistencia | ⚪ No verificado | La búsqueda estática no encontró solicitudes explícitas de audio focus en el código inspeccionado. No se ha medido continuidad de Spotify ni coexistencia real con WhatsApp bajo carga. |
| 10–12. Gemma, ciclo de vida y descarga | 🟡 Parcial | El runtime deja de inicializarse al arrancar y se usa bajo demanda; hay verificación por hash, descarga reanudable y fallback E2B. CI cubre regresión de arranque. La descarga real de E4B en emulador seguía en curso; no se han medido inferencias, calor ni calidad en el teléfono del usuario. |
| 13. PDF y documentos | 🔴 Pendiente relevante | `ConversorDocumentosSistema` rasteriza los folios PDF y los procesa con OCR; no se ha verificado extracción directa del texto digital. Faltan pruebas y tiempos con PDFs de 5, 25, 50, 100 y más de 100 páginas, escaneados, Word e imágenes. |
| 14. Cálculos nutricionales | 🟡 Parcial | Los cálculos deterministas y el generador tienen pruebas unitarias. Falta la validación integral de todas las restricciones clínicas/alimentarias con casos representativos y revisión de incertidumbres. |
| 15. Memoria del agente y separación de usuarios | 🟡 Parcial | Hay almacenamiento local cifrado de perfiles/documentos/resultados; el proyecto actual se describe como un perfil local por dispositivo. Aislamiento real entre cuentas no está implementado/verificado. |
| 16. Apple | 🟡 Parcial | Se quitó el rótulo sin función «Apple Salud»; Health Connect de Android y sus datos históricos se mantienen. No se ha auditado una futura aplicación iOS ni una migración de Apple ID. |
| 17. Guardado automático | 🟢 En pruebas automatizadas | Hay guardado local y pruebas de perfil, cambios al salir/segundo plano y recuperación de errores de lectura. La sincronización remota diferida por cuenta no forma parte del estado actual. |
| 18. Módulos de la app | 🟡 Parcial | Hay pruebas de dominio, perfil, dieta, compras, evolución, informes, ajustes y copias. No hay un recorrido E2E completo para cada carpeta en hardware real. El escáner de alimentos fue eliminado anteriormente por decisión del usuario y no debe reintroducirse. |
| 19–20. Copias y restauración | 🟡 Parcial | Existen instantáneas locales cifradas, huella y pruebas automáticas de restauración con datos sintéticos. GitHub respalda código, no datos clínicos. Google/Firebase por cuenta sigue pendiente del trabajo programado para el miércoles; no está configurado aquí. Cloudflare no forma parte de NUTRIAPP. Falta restauración en dispositivo aislado/reinstalación real. |
| 21. Código y seguridad | 🟡 Parcial | `flutter analyze` y pruebas Flutter pasaron en CI para `main`; no se ha realizado un análisis de seguridad/vulnerabilidades integral ni una revisión manual de cada ruta nativa. |
| 22–23. Estrés y Gemma | ⚪ No verificado en teléfono | No se han ejecutado sesiones físicas de 5–120 minutos ni pruebas con documentos clínicos representativos/calidad, consumo, termalidad y cancelación. Los E2E de emulador no sustituyen esas mediciones. |
| 24–25. Objetivos y compatibilidad | 🟡 Parcial | Hay pruebas de distribución visual en varios tamaños y E2E en Android API 34/35. No hay latencia, jank, RAM, consumo energético ni compatibilidad real en perfiles de hardware variados. |
| 26–27. Regresión y conservación | 🟡 Parcial | Suite de pruebas integrada en CI y respaldo v356 conservado. La nueva corrección de requisitos de batería está en PR #4, pendiente de CI. |
| 28–29. Validación y publicación | 🔴 Bloqueado | La validación final del adjunto contiene criterios no verificados. Aún no hay APK final, hash ni prueba de actualización 356→357 desde el artefacto de producción. |
| 30. Relevo Claude/ChatGPT | 🟡 Parcial | `CLAUDE.md`, ramas y PR registran la coordinación; actualizar `docs/ESTADO_RELEVO_ACTUAL.md` y cerrar el estado final tras las pruebas. |
| 31–32. Informe y directrices | 🟡 En curso | Este documento marca los límites y evita inventar resultados. Completarlo con estados finales, SHA, ejecuciones, artefactos y pruebas tras cerrar CI/E2E. |

## Verificaciones remotas registradas

- Commit integrado `af13a14`: workflow CI de GitHub Actions terminó correctamente (análisis, suite Flutter y compilación web). Esta ejecución no publicó APK.
- Commit integrado `af13a14`: E2E de autoactualización en Android API 34 y API 35 terminó correctamente. La matriz probó la actualización al salir de la app y con la app cerrada.
- La tarea E2E de descarga real de Gemma 4 E4B aún estaba en ejecución al redactar este estado.
- El PR #4 contiene pruebas para asegurar que la pantalla de preparación solo pide el permiso de instalación; no exige exención de batería ni inicio automático del fabricante. Su CI aún debe pasar.
- La compilación de producción debe leer el manifiesto vigente v356 y producir `0.1.357`; confirmar versión, firma, SHA y descarga antes de anunciarla.

## Secuencia pendiente antes de decidir publicación

1. Cerrar la descarga real de Gemma y el CI del PR #4.
2. Resolver y documentar las brechas de PDF digital/largo y cualquier fallo encontrado por las pruebas.
3. Completar la prueba automatizada de actualización con el cambio final integrado.
4. Si el usuario instala la candidata 357, ejecutar en su teléfono el recorrido 356→357, comprobar conservación de datos y el permiso Android. Después registrar temperatura y comportamiento durante uso prolongado con Spotify/WhatsApp.
5. Completar Google/Firebase por usuario según la tarea ya programada; no confundirlo con las copias de código GitHub.
6. Solo entonces recalcular los criterios críticos, compilar desde el SHA final de `main`, publicar y verificar el manifiesto y hash servidos.

Mientras haya fallos críticos o requisitos críticos sin resolver, esta versión no se declara conforme al adjunto ni se publica como final.

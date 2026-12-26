# Validación física IA — IA-36, IA-39 y bloque IA-52/QA-18/UX-22

Estado: **PENDIENTE** (no cerrado). Lo automatizable está implementado y
probado con fixtures sintéticos (Fase 6B); la parte física exige los
dispositivos reales y corpus anonimizado, sin datos sanitarios reales en
el repositorio.

## Automatizable ya hecho (Fase 6B)

- IA-36: GIF con todos sus fotogramas (tope 10); HEIC/HEIF sin códec da
  error explícito con alternativa JPG/PNG, nunca lectura fingida.
- IA-39: imagen a 2400 px, teselas de 1600 px con solape de 200 px
  (geometría probada), PDF rasterizado a 200 dpi.
- Límites, diagnósticos de telemetría p50/p95 y guardas por ID en
  `test/ai/fase6b_ia_test.dart`.

## Checklist físico pendiente (Xiaomi 18 Pro y Pad 6S Pro)

1. Descarga E4B en Wi-Fi y datos, pausa/reanudación, corte de red,
   reinicio, actualización y falta de espacio; ETA tras reiniciar.
2. Carga GPU/CPU, primera inferencia, visión, liberación diferida,
   segundo plano y presión de memoria; retroceso E4B→E2B con poca RAM.
3. PDF real de 21 folios, digital/escaneado/mixto/protegido/corrupto y
   >100 páginas; HEIC/HEIF por fabricante, fotos rotadas, tablas densas
   y letra pequeña (medir legibilidad a 2400 px/teselas y 200 dpi).
4. Exactitud clínica con corpus anonimizado y revisión humana.
5. Sesiones 5/30/120 min: temperatura, batería, RAM/PSS, fluidez,
   cierres y convivencia con otras apps; contrastar telemetría local.
6. OAuth real, restauración cruzada, cambio de cuenta, revocación y
   borrado; migración clínica v1→v2 y de marcas legadas.
7. Manifiesto fusionado y permisos reales; Auto Backup/transferencia.
8. TalkBack, teclado, gestos, escala grande, nocturno y alto contraste.
9. Actualización automática con datos sembrados y negativos de
   hash/firma/downgrade/permiso.
10. Firebase Console sin Firestore/Storage/Functions desplegados.

Cierre: solo cuando cada punto tenga evidencia en dispositivo (fecha,
versión, resultado) se marcarán IA-36, IA-39 y el bloque
IA-52/QA-18/UX-22 como cerrados.

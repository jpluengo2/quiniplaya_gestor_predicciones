# Hoja de Relevo — Actualización de `visor_web/` a v2.0.0 (Protocolo de 3 Fases y Apuesta Oficial)

> Documento de continuidad interna para la siguiente sesión de trabajo en `visor_web/`. No requiere carga manual: el proyecto completo ya contiene el código de referencia del Gestor Windows v2.0.0 (`lib/`) y el icono oficial (`visor_web/web/favicon.ico`).

## 1. Decisiones ya cerradas desde el Gestor Windows v2.0.0
1. **Protocolo de 3 fases en cascada (sin `.txt` en `visor_web/`):**
   - **Fase 1:** `alta.json` (obligatorio) + `prediccion.md`
   - **Fase 2:** `oficial.json` (sin `.md` y sin `.txt` en el visor web)
   - **Fase 3:** `resultados.json` (exigiendo `"Oficial"` en `balance.porEstrategia`) + `auditoria.md`
2. **Identidad visual de la 5ª estrategia `Oficial` (coherente con el Gestor Desktop):**
   - **Columna `OFICIAL` en Boleto Maestro y Sección 1 de Post-Jornada (UI y PDFs):** resaltada en **azul clarito** para diferenciarla del **verde** del resto de estrategias teóricas y del **azul oscuro** (`#1E3A8A`) de la columna `REAL`:
     - Relleno acierto / jugada abierta: `#0EA5E9` (texto blanco)
     - Relleno secundario (doble/triple acertado) y cabeceras/totales: `#BAE6FD` (claro) / `#0C4A6E` (oscuro)
     - Fondo suave de columna: `#E0F2FE` (claro) / `#0C2D48` (oscuro)
     - Borde: `#0284C7` (claro) / `#38BDF8` (oscuro)
     - Texto destacado: `#0369A1` (claro) / `#E0F2FE` (oscuro)
   - **Badge en cabecera del Boleto Maestro:** `Oficial · <sistema> · <totalApuestas> ap. · <inversion> €` en azul clarito.
   - **Cabecera económica del Panel Post-Jornada (y PDF de Auditoría):** métricas específicas de la apuesta sellada **`Oficial`** (`Inversión Oficial`, `Premios Oficial`, `Beneficio Oficial`, `ROI Oficial`).
3. **Nuevo icono de marca (`dadosqpr.ico`):**
   - Ya depositado en `visor_web/web/favicon.ico` (mismo recurso aplicado en `windows/runner/resources/app_icon.ico`).
   - Pendiente generar `favicon.png` y los iconos PWA (`Icon-192.png`, `Icon-512.png`, `Icon-maskable-192.png`, `Icon-maskable-512.png`) en `visor_web/web/` y enlazar `favicon.ico` en `visor_web/web/index.html`.
4. **Restricciones propias de `visor_web/` (mantener intactas):**
   - Solo lectura en 3 paneles (`Boleto Maestro`, `Predicción`, `Post-Jornada`), sin lógica de `.txt` ni auditoría cruzada local.
   - `api_repositorio.php` ya lista archivos `.json` y `.md` de `repositorio/` por `mtime DESC`; solo adaptar `WebRepositoryService` para detectar `oficial.json` entre Fase 1 y Fase 3.

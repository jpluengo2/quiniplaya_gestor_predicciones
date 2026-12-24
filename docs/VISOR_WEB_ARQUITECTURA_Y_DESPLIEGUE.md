# Documentación Técnica y Guía de Despliegue — «Visualizador Web de la Quiniela en Curso»

> **Subproducto de:** *La Quiniplaya: Gestor de Predicciones*  
> **Versión:** `1.0.0+1` · **Tecnología:** Flutter Web (`3.41.4` / Dart `3.11.1`)  
> **Ubicación del código fuente:** `visor_web/`  
> **URL de producción (socios de la peña):** `https://jpluengo.com/visor_quiniela/index.html`  
> **Carpeta única del repositorio en hosting:** `/visor_quiniela/repositorio/`

---

## 1. Visión General y Diferencias respecto al Gestor Desktop

El **Visualizador Web de la Quiniela en Curso** es el visor público de solo lectura dirigido a los socios de la peña **La Quiniplaya**. Hereda la identidad visual, el boleto oficial SELAE (`QuinielaBoletoGrid`), la ergonomía de `PanelCard` (zoom lógico `50%–250%` + Minimizar / Restaurar / Maximizar) y la exportación directa a PDF del Gestor Windows Desktop, pero simplificado estrictamente a consulta web de la jornada semanal en curso:

| Característica | Gestor Desktop (`raíz`) | Visualizador Web (`visor_web/`) |
| :--- | :--- | :--- |
| **Propósito** | Gestión integral, alta, edición, archivo histórico y auditoría local | Visor público de solo lectura de la jornada semanal en curso |
| **Repositorio** | 5 subcarpetas locales (`01_jornadas/` … `05_auditoria/`) | **1 única carpeta** en el servidor (`/visor_quiniela/repositorio/`) |
| **Paneles en escritorio** | 4 paneles (incluye Panel 1 histórico de Jornadas) | **3 paneles:** `Boleto Maestro` (38%), `Predicción` (31%), `Post-Jornada` (31%) |
| **Archivos `.txt` de reducciones** | Carga, validación y auditoría cruzada local | **Suprimidos al 100%** (ni se suben ni existe código asociado) |
| **Barra superior** | Operaciones, Carpetas, Descargas, Restaurar, Buscador, Ajustes | **Descargas (PDF)**, **Actualizar**, **Restaurar los 3 paneles**, **Ajustes** |
| **Ajustes** | Modo oscuro, Temporada activa, Ruta de repositorio, Info | Únicamente **Modo oscuro** (persistente en navegador) e **Información** |
| **Descarga de PDFs** | Diálogo guardar en disco de Windows | **Descarga directa en navegador** (con tipografía Unicode Roboto integrada) |

---

## 2. Arquitectura y Micro-API PHP

```mermaid
flowchart TD
    SOCIO["Navegador del Socio\n(PC >=900px: 3 paneles | Móvil <900px: 3 pestañas)"]
    SPA["Flutter Web SPA\nhttps://jpluengo.com/visor_quiniela/index.html"]
    PHP["/visor_quiniela/api_repositorio.php\n(Solo lectura · Anti-caché · Lista .json y .md con mtime)"]
    REPO["/visor_quiniela/repositorio/\n(Carpeta única gestionada por FileZilla)"]
    PDF["PdfExportService (Roboto Unicode) + WebDownloadService\n(Descarga directa .pdf en navegador)"]

    SOCIO --> SPA
    SPA -- "1. GET api_repositorio.php?t=..." --> PHP
    PHP -- "scandir + filemtime" --> REPO
    SPA -- "2. GET repositorio/<archivo>?t=..." --> REPO
    SPA --> PDF
    PDF -- "Blob + <a download>" --> SOCIO
```

### Seguridad y Anti-Caché en Hosting
- **`api_repositorio.php`:** Script PHP de solo lectura que inspecciona exclusivamente `__DIR__ . '/repositorio'`, filtra únicamente archivos regulares con extensión `.json` o `.md` (ignorando `.txt`, archivos ocultos y subdirectorios) y devuelve el listado ordenado de **más reciente a más antiguo (`mtime DESC`)** con cabeceras `Cache-Control: no-store`.
- **`/visor_quiniela/.htaccess`:** Fija `DirectoryIndex index.html`, deshabilita listados de directorio (`Options -Indexes`) y fuerza `no-cache` sobre `index.html`, `flutter_bootstrap.js`, `manifest.json` y `api_repositorio.php` para que los socios siempre reciban las actualizaciones sin problemas de caché.
- **`/visor_quiniela/repositorio/.htaccess`:** Deshabilita la caché HTTP de `.json` y `.md` y bloquea `Options -Indexes`.

---

## 3. Protocolo Estricto de Carga Automática en 3 Fases

Cada vez que un socio abre `https://jpluengo.com/visor_quiniela/index.html` o pulsa el botón **Actualizar**, `WebRepositoryService` ejecuta estrictamente la siguiente cascada:

1. **Fase 1 — Alta de Jornada (JSON) [Obligatoria y Directora]:**
   - Revisa todos los `.json` del repositorio ordenados por `mtime DESC`.
   - Valida el esquema de Alta (`15` partidos correlativos + 4 estrategias JOBS).
   - **Si no existe ningún JSON de Alta válido:** **no carga ningún otro archivo** y muestra la pantalla limpia *«Próxima jornada en preparación»*.
   - **Si por error existen varios JSON de Alta:** selecciona automáticamente el **más reciente (`mtime` mayor)** y usa su jornada (`numeroJornada` y `temporada`) para emparejar el resto de fases.
   - Si el JSON proviene de una jornada ya cerrada en el Gestor Desktop, el visor sanea los resultados embebidos para que la Fase 3 solo se active cuando existan sus archivos correspondientes en `repositorio/`.
2. **Fase 2 — Predicción (`.md`):**
   - Busca el archivo `.md` de predicción coincidente con la jornada activa (`*_prediccion.md`).
   - Si no existe o está vacío, el visor se detiene en Fase 1 (`Alta publicada`), mostrando el Boleto Maestro activo y mensajes de espera claros en Predicción y Post-Jornada.
3. **Fase 3 — Resultados (`.json`) y Auditoría (`.md`):**
   - Solo se evalúa si la Fase 2 se ha cargado correctamente.
   - Requiere **ambos archivos** emparejados con la jornada activa:
     - `*_resultados.json` válido (15 resultados + escrutinio + balance de la misma jornada).
     - `*_auditoria.md` (del Gestor) o `*_resultados.md` (directo de JOBS).
   - Si falta cualquiera de los dos, permanece en Fase 2 (`Predicción publicada`). Cuando ambos están presentes, activa Fase 3 (`Cerrada · Auditada`), pinta aciertos/fallos verde-rojo y escrutinio en el Boleto Maestro, muestra el panel Post-Jornada completo y habilita los 3 PDFs descargables.

> **Compatibilidad de nombres:** El visor reconoce automáticamente tanto los archivos copiados desde las carpetas del Gestor Desktop (`JXX_2026-27_jornada.json`, `JXX_2026-27_prediccion.md`, `JXX_2026-27_resultados.json`, `JXX_2026-27_auditoria.md`) como los generados directamente por JOBS (`JXX_2026-27_alta.json`, `JXX_2026-27_resultados.md`).

---

## 4. Guía Operativa de Despliegue y Rutina Semanal con FileZilla

### 4.1 Subida inicial de la aplicación (una sola vez o cuando haya nueva versión)
1. Compila la versión de producción:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "visor_web\scripts\build_web_release.ps1"
   ```
2. Abre **FileZilla** y conéctate a tu servidor hosting (`jpluengo.com`).
3. Crea (si no existe) la carpeta remota `/visor_quiniela/` en el directorio público (`public_html/visor_quiniela/` o equivalente).
4. Sube **todo el contenido** de la carpeta local `visor_web\build\web\` dentro de `/visor_quiniela/`, verificando que también se suban los archivos ocultos `.htaccess` (en FileZilla: *Servidor → Forzar mostrar archivos ocultos*):
   - `/visor_quiniela/index.html`
   - `/visor_quiniela/.htaccess`
   - `/visor_quiniela/api_repositorio.php`
   - `/visor_quiniela/flutter_bootstrap.js`, `main.dart.js`, `assets/`, `canvaskit/`, `icons/`, etc.
   - `/visor_quiniela/repositorio/.htaccess`
5. Comprueba en tu navegador: `https://jpluengo.com/visor_quiniela/index.html` (debe aparecer *«Próxima jornada en preparación»*).

### 4.2 Rutina semanal en cada jornada (solo carpeta `/visor_quiniela/repositorio/`)
1. **Inicio de semana (limpieza):** entra en `/visor_quiniela/repositorio/` por FileZilla y elimina los archivos `.json` y `.md` de la jornada anterior (conserva `.htaccess`).
2. **Fase 1 (Alta):** sube `JXX_AAAA-AA_jornada.json` (o `*_alta.json`). Los socios ya verán el Boleto Maestro y podrán descargar su PDF.
3. **Fase 2 (Predicción):** sube `JXX_AAAA-AA_prediccion.md` (sin ningún `.txt`). Los socios verán el informe de Predicción y podrán descargar su PDF.
4. **Fase 3 (Cierre):** al finalizar la jornada, sube a la vez `JXX_AAAA-AA_resultados.json` y `JXX_AAAA-AA_auditoria.md` (o `*_resultados.md`). El visor activará automáticamente aciertos/fallos, escrutinio oficial, balance económico/ROI, panel Post-Jornada y el PDF de Auditoría.

---

## 5. Desarrollo, Pruebas Automatizadas y Vista Previa Local (PHP)

### Comandos de verificación y compilación
```powershell
Set-Location G:\Flutter_Proyectos\quiniplaya_gestor_predicciones\visor_web
flutter pub get
flutter analyze
flutter test

# Compilar versión release para https://jpluengo.com/visor_quiniela/index.html
powershell -ExecutionPolicy Bypass -File "scripts\build_web_release.ps1"
```

### Vista previa local replicando exactamente `/visor_quiniela/index.html`
```powershell
powershell -ExecutionPolicy Bypass -File "visor_web\scripts\preview_local_php.ps1"
```
Abre en Chrome o Edge `http://127.0.0.1:8088/visor_quiniela/index.html` y copia/borra archivos de prueba dentro de `visor_web\build\web\repositorio\` pulsando **Actualizar** en la barra superior para simular el flujo semanal real de FileZilla.

# La Quiniplaya — Gestor de Predicciones

Aplicación de escritorio **Windows Desktop (x64)** desarrollada en **Flutter** como visualizador oficial, gestor de fases y repositorio local estructurado de apoyo al Director de Apuestas para el cuaderno **«JOBS: Análisis y Predicción de Quinielas SELAE»**.

- **Binario Windows:** `La_Quiniplaya_Gestor_de_Predicciones.exe`
- **Versión:** `1.1.1+3`
- **SDK:** Flutter `3.41.4` / Dart `3.11.1`
- **Repositorio GitHub:** `https://github.com/jpluengo2/quiniplaya_gestor_predicciones`
- **Documentación técnica completa:** [docs/ARQUITECTURA_Y_PROYECTO.md](docs/ARQUITECTURA_Y_PROYECTO.md), [docs/GUIA_OPERATIVA_Y_PROTOCOLO.md](docs/GUIA_OPERATIVA_Y_PROTOCOLO.md) y [docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md](docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md)

---

## Subproducto — Visualizador Web de la Quiniela en Curso (`visor_web/`)

Aplicación **Flutter Web** independiente ubicada en `visor_web/` para publicar la jornada en curso dirigida a los socios de la peña en `https://jpluengo.com/visor_quiniela/index.html`:

- **Visor de solo lectura en 3 paneles** (`Boleto Maestro`, `Predicción` sin reducciones `.txt` y `Post-Jornada` sin auditoría cruzada `.txt`), menú único **Descargas (PDF)** con fuente Unicode Roboto, botón **Actualizar repositorio** y **Ajustes** (Modo oscuro + Información).
- **Repositorio único en hosting** (`/visor_quiniela/repositorio/`) escaneado automáticamente mediante `api_repositorio.php` siguiendo el protocolo estricto de 3 fases (Alta JSON obligatoria → Predicción → Resultados + Auditoría).
- **Compilación y prueba local:** `visor_web\scripts\build_web_release.ps1` y `visor_web\scripts\preview_local_php.ps1`.
- **Documentación completa:** [docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md](docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md).

---

## 1. Características Principales

- **Barra superior unificada:** título con jornada activa y estado operativo (único punto donde se muestra el estado), menús **Operaciones**, **Carpetas** (5 subcarpetas) y **Descargas** (generación de PDF), restaurar paneles, buscador global y ajustes.
- **4 paneles redimensionables (`MultiSplitView` en escritorio `>= 900 px`):**
  1. **Jornadas (gama amarilla):** orden descendente por número de jornada, tarjetas adaptativas con temporada (cuadro amarillo) y ROI que colapsan a Jornada + Fecha en paneles estrechos.
  2. **Boleto Maestro (fondo azul suave):** diseño visual tipo boleto SELAE (`[1][X][2]` y `[0][1][2][M]` en P15) con columna `REAL` delante, las 4 estrategias JOBS, `% LAE` y `% REAL` detrás, y escrutinio oficial SELAE al mismo ancho exacto.
  3. **Predicción (fondo blanco):** visor Markdown GFM nativo y gestión de archivos auxiliares `.txt` (excluidos de la exportación PDF).
  4. **Post-Jornada:** resumen económico/ROI, auditoría local cruzada, sección 1 con el nuevo diseño visual del boleto maestro + columna separada de goles/marcador, y resto del informe de auditoría.
- **Ergonomía (`PanelCard`):** zoom lógico independiente (`50%–250%`), **Minimizar / Restaurar / Maximizar** por columna y modo oscuro global persistente.

---

## 2. Repositorio Local (`repositorio_quiniplaya/` — 5 Carpetas)

```text
repositorio_quiniplaya/
├── 01_jornadas/      # JXX_<temporada>_jornada.json
├── 02_predicciones/  # JXX_<temporada>_prediccion.md
├── 03_resultados/    # JXX_<temporada>_resultados.json
├── 04_reducciones/   # JXX_<temporada>_reduccion_<estrategia>.txt
└── 05_auditoria/     # JXX_<temporada>_auditoria.md
```

---

## 3. Desarrollo, Pruebas y Compilación Windows

```powershell
flutter pub get
flutter analyze
flutter test
flutter build windows --release
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" "windows\installer\la_quiniplaya.iss"
```

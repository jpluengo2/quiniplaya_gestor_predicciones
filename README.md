# La Quiniplaya — Gestor de Predicciones

Aplicación de escritorio **Windows Desktop (x64)** desarrollada en **Flutter** como visualizador oficial, gestor del **protocolo obligatorio de 3 fases** (incluyendo la **5ª estrategia oficial sellada por la peña**) y repositorio local estructurado en **6 carpetas cronológicas** de apoyo al Director de Apuestas para el cuaderno **«JOBS: Análisis y Predicción de Quinielas SELAE»**.

- **Binario Windows:** `La_Quiniplaya_Gestor_de_Predicciones.exe`
- **Versión:** `2.0.0+4`
- **SDK:** Flutter `3.41.4` / Dart `3.11.1`
- **Repositorio GitHub:** `https://github.com/jpluengo2/quiniplaya_gestor_predicciones`
- **Documentación técnica completa:** [docs/ARQUITECTURA_Y_PROYECTO.md](docs/ARQUITECTURA_Y_PROYECTO.md), [docs/GUIA_OPERATIVA_Y_PROTOCOLO.md](docs/GUIA_OPERATIVA_Y_PROTOCOLO.md) y [docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md](docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md)

---

## Subproducto — Visualizador Web de la Quiniela en Curso (`visor_web/`)

Aplicación **Flutter Web** independiente ubicada en `visor_web/` para publicar la jornada en curso dirigida a los socios de la peña en `https://jpluengo.com/visor_quiniela/index.html`:

- **Visor de solo lectura en 3 paneles** (`Boleto Maestro`, `Predicción` y `Post-Jornada`), menú único **Descargas (PDF)**, botón **Actualizar repositorio** y **Ajustes**.
- **Repositorio único en hosting** (`/visor_quiniela/repositorio/`) escaneado automáticamente mediante `api_repositorio.php`.
- **Documentación completa:** [docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md](docs/VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md). *(Adaptación de `visor_web/` a la 5ª estrategia Oficial planificada para la siguiente fase.)*

---

## 1. Características Principales (v2.0.0)

- **Protocolo lineal obligatorio de 3 fases:** `Fase 1: Predicción` → `Fase 2: Sellada (Oficial)` → `Fase 3: Cerrada / Auditada` (prohibido saltar de Fase 1 a Fase 3 sin sellar previamente la apuesta real de la peña).
- **Barra superior unificada:** título con jornada activa y estado operativo (único punto donde se muestra el estado), menús **Operaciones** (3 fases + Chuleta de 3 Prompts + Borrado), **Carpetas** (6 subcarpetas cronológicas) y **Descargas** (PDF), restaurar paneles, buscador global y ajustes.
- **Asistentes simplificados por cabecera de iconos:** cada archivo de la fase (`JSON`, `MD`, `TXT`) se presenta como icono clicable en la cabecera para su supervisión inmediata antes de confirmar la carga global, con validación signo a signo en Fase 2 entre `oficial.json` y `reduccion_Oficial.txt`.
- **4 paneles redimensionables (`MultiSplitView` en escritorio `>= 900 px`):**
  1. **Jornadas (gama amarilla):** orden descendente por número de jornada, tarjetas adaptativas limpias con temporada y **ROI de la apuesta Oficial** tras Fase 3.
  2. **Boleto Maestro (fondo azul suave):** diseño visual tipo boleto SELAE (`[1][X][2]` y `[0][1][2][M]` en P15) con columna `REAL`, las 4 estrategias teóricas en Fase 1 y la **5ª columna destacada `OFICIAL`** al sellar Fase 2 (con badge de sistema, apuestas e inversión), `% LAE` y `% REAL` detrás, y escrutinio oficial SELAE al mismo ancho exacto.
  3. **Predicción (fondo blanco):** visor Markdown GFM nativo y bandeja inferior de archivos `.txt` (`03_reducciones/` + `04_oficial/`, excluidos de la exportación PDF).
  4. **Post-Jornada:** cabecera económica específica de la apuesta sellada **`Oficial`** (Inversión, Premios, Beneficio, ROI Oficial), **Auditoría Cruzada Local** independiente de los **4 `.txt` reducidos** (`Standar-5S`, `Standar-6S`, `Alternativa` y `Oficial`), sección 1 visual de 5 estrategias con columna de goles y resto del informe de auditoría.
- **Ergonomía (`PanelCard`):** zoom lógico independiente (`50%–250%`), **Minimizar / Restaurar / Maximizar** por columna y modo oscuro global persistente.

---

## 2. Repositorio Local (`repositorio_quiniplaya/` — 6 Carpetas Cronológicas)

```text
repositorio_quiniplaya/
├── 01_jornadas/      # JXX_<temporada>_jornada.json
├── 02_predicciones/  # JXX_<temporada>_prediccion.md
├── 03_reducciones/   # JXX_<temporada>_reduccion_<Standar-5S|Standar-6S|Alternativa>.txt
├── 04_oficial/       # JXX_<temporada>_oficial.json y JXX_<temporada>_reduccion_Oficial.txt (sin .md)
├── 05_resultados/    # JXX_<temporada>_resultados.json
└── 06_auditoria/     # JXX_<temporada>_auditoria.md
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

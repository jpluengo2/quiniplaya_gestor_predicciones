# La Quiniplaya — Gestor de Predicciones

Aplicación de escritorio **Windows Desktop (x64)** desarrollada en **Flutter** como visualizador oficial, gestor de estados y repositorio local estructurado de apoyo al Director de Apuestas para el cuaderno **«JOBS: Análisis y Predicción de Quinielas SELAE»**.

- **Binario Windows:** `La_Quiniplaya_Gestor_de_Predicciones.exe`
- **Versión:** `1.0.0+1`
- **SDK:** Flutter `3.41.4` / Dart `3.11.1`

---

## 1. Características Principales

- **Interfaz de 4 paneles redimensionables (`MultiSplitView` en escritorio `>= 900 px`):**
  1. **Jornadas:** listado ordenado con estado semántico, fechas, ROI global y borrado limpio.
  2. **Boleto Maestro (2 fases):** tabla comparativa de los 15 encuentros con `% LAE` vs. `% Prob. Real` (resaltando valor esperado cuando `probabilidadReal > porcentajeLae`), las 4 estrategias JOBS (`General`, `Standar-5S`, `Standar-6S`, `Alternativa`) y, tras el cierre, resultados reales, coloreado verde/rojo de aciertos/fallos, totales `X/14` + P15 y escrutinio oficial SELAE.
  3. **Predicción:** visor Markdown GFM nativo del informe técnico e inferencia + bandeja de archivos auxiliares `.txt` de reducción con visor tabular de columnas.
  4. **Post-Jornada:** visor Markdown de auditoría, balance económico / ROI y **auditoría local cruzada** independiente de los archivos `.txt` frente a los 14 resultados reales.
- **Ergonomía heredada y ampliada (`PanelCard`):**
  - **Zoom lógico independiente (`50%–250%`)** mediante `MediaQuery` + `TextScaler` (reflow real sin pixelado).
  - **Controles de columna por panel:** **Minimizar** (libera espacio completo con chip de restauración rápida), **Restaurar** al reparto predefinido (`16% | 32% | 26% | 26%`) y **Maximizar** a ancho completo.
  - **Modo oscuro global persistente** (`SharedPreferences`), buscador global, «Chuleta de Prompts» (Prompt 1 y Prompt 2 con parámetros editables listos para copiar) y menú `Carpetas` con acceso directo al Explorador de Windows.

---

## 2. Flujo Operativo en 3 Acciones y 3 Estados

1. **Acción 1 — Alta de jornada (`jornada_validada`):**
   - Selección de archivo `.json` (o pegado desde portapapeles) → previsualización **editable** de cabecera y 15 encuentros → confirmación → renombre y copia en `01_jornadas/JXX_<temporada>_jornada.json`.
2. **Acción 2 — Predicción y reducciones (`prediccion_validada`):**
   - Selección múltiple de informe técnico `.md` y `0..N` archivos auxiliares `.txt` (o portapapeles) → **validación y conformidad uno a uno** de cada archivo (en `.txt` se informa el número de líneas —admitiendo incluso `0` o vacío— y se validan estrictamente los 14 signos `[1, X, 2]` por línea no vacía) → renombre y copia en `02_predicciones/` y `04_reducciones/`.
3. **Acción 3 — Resultados y auditoría post-jornada (`jornada_cerrada`):**
   - Selección del `.json` de resultados/escrutinio y del `.md` de auditoría (o portapapeles) → previsualización y confirmación → fusión en `01_jornadas/JXX_<temporada>_jornada.json` y copia en `03_resultados/JXX_<temporada>_resultados.md`.
4. **Sellado y corrección:**
   - Una vez sellada una fase no se permiten segundas subidas sobre ella. Ante errores graves sellados, **Borrar jornada** solicita confirmación explícita listando los archivos exactos y limpia las 4 carpetas sin dejar huérfanos.

---

## 3. Estructura del Repositorio Local (`repositorio_quiniplaya/`)

Por defecto se ubica junto al ejecutable (precreada tanto en el paquete portable `.zip` como en el instalador de Inno Setup 6) y puede personalizarse en **Ajustes**:

```text
repositorio_quiniplaya/
├── 01_jornadas/      # JXX_<temporada>_jornada.json
├── 02_predicciones/  # JXX_<temporada>_prediccion.md
├── 03_resultados/    # JXX_<temporada>_resultados.md
└── 04_reducciones/   # JXX_<temporada>_reduccion_<estrategia>.txt
```

---

## 4. Desarrollo, Pruebas y Compilación Windows

```powershell
# Instalar dependencias
flutter pub get

# Análisis estático (meta obligatoria: 0 issues)
flutter analyze

# Suite completa de pruebas unitarias, de persistencia y de interfaz
flutter test

# Ejecutar en desarrollo sobre Windows Desktop
flutter run -d windows

# Compilar versión de producción Windows x64
flutter build windows --release

# Generar instalador único con Inno Setup 6
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" "windows\installer\la_quiniplaya.iss"
```

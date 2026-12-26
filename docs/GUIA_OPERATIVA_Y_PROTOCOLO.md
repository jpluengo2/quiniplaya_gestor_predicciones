# Guía Operativa y Protocolo de Trabajo — «La Quiniplaya» (v2.0.0 · 3 Fases)

## 1. Ciclo Operativo Obligatorio en 3 Fases

Todas las cargas, la Chuleta de 3 Prompts y el borrado de jornadas se ejecutan desde el menú superior **Operaciones**. El sistema impide saltar directamente de Fase 1 a Fase 3 sin haber sellado previamente la **Fase 2 (Oficial)**:

1. **1. Fase 1: Predicción (`JSON` + `.md` + 3 `.txt` teóricos):**
   - Selecciona a la vez (o progresivamente) el `.json` del boleto, el informe `.md` y los 3 `.txt` teóricos (`Standar-5S`, `Standar-6S`, `Alternativa`), o pega la respuesta completa del **Prompt 1** desde el portapapeles.
   - En la cabecera del asistente aparecen los **5 iconos clicables** (`JSON Boleto`, `MD Predicción`, `TXT Standar-5S`, `TXT Standar-6S`, `TXT Alternativa`). Pulsa cada icono para supervisar su contenido (el boleto JSON es editable partido a partido; cada `.txt` informa su número exacto de apuestas y coste sin emitir avisos por volumen).
   - Al confirmar, se guardan los archivos en `01_jornadas/`, `02_predicciones/` y `03_reducciones/`, quedando la jornada en estado `Fase 1: Predicción`.

2. **2. Fase 2: Sellado Apuesta Oficial (`.json` + `.txt`, sin `.md`):**
   - Selecciona `oficial.json` y `reduccion_Oficial.txt` o pega la respuesta completa del **Prompt 2** desde el portapapeles (el asistente rechaza archivos `.md` en `04_oficial/`).
   - Pulsa los **2 iconos de cabecera** (`JSON Apuesta Oficial` y `TXT Reducción Oficial`) para revisar el sistema, total de apuestas, coste (`totalApuestas × 0,75 €`), los 14 signos editables + Pleno al 15 y la validación automática de **coherencia signo a signo** entre el JSON y cada columna del `.txt`.
   - Al confirmar, guarda en `04_oficial/` y actualiza el estado a `Fase 2: Sellada (Oficial)`. La apuesta **`Oficial`** se incorpora automáticamente como **5ª columna destacada** en el Panel 2 (Boleto Maestro) y añade su `.txt` en la bandeja inferior del Panel 3.

3. **3. Fase 3: Resultados y Auditoría (`.json` + `.md` — 5 Estrategias):**
   - Disponible únicamente cuando la jornada está en `Fase 2: Sellada (Oficial)`.
   - Selecciona el `.json` de resultados/escrutinio/balance (incluyendo `"Oficial"`) y el informe `.md` de auditoría, o pega la respuesta del **Prompt 3**.
   - Revisa ambos iconos de cabecera y confirma para guardar en `05_resultados/` y `06_auditoria/` y pasar a `Fase 3: Cerrada / Auditada`.
   - El **Panel 1** muestra el **ROI de `Oficial`**; el **Panel 2** evalúa aciertos/fallos de las **5 estrategias** + escrutinio; el **Panel 4** muestra las métricas reales de **`Oficial`** en cabecera, la **Auditoría Cruzada Local** de los **4 `.txt` reducidos** (`Standar-5S`, `Standar-6S`, `Alternativa` y `Oficial`) y el informe completo.

4. **Corrección mediante borrado atómico:**
   - Una vez sellada una fase no se permite sobreescribirla. Si hubiera un error grave, utiliza **Operaciones → Borrar jornada seleccionada**, que lista y elimina limpiamente todos los archivos de la jornada en las **6 carpetas locales**.

---

## 2. Exportación a PDF (Menú «Descargas»)

- **Descargar PDF del Boleto Maestro:** Exporta el boleto visual completo con 4 estrategias (Fase 1) o 5 estrategias incluyendo la columna destacada `OFICIAL` y su resumen económico (desde Fase 2), `% LAE` vs. `% Real` y el escrutinio oficial al mismo ancho.
- **Descargar PDF del Informe de Predicción:** Exporta únicamente el informe técnico y sus tablas/razonamientos (excluyendo los archivos `.txt` de reducidas).
- **Descargar PDF del Informe de Auditoría:** Exporta el resumen económico real de **`Oficial`**, la tabla visual de validación de las 5 estrategias con columna de marcador, la tabla de auditoría local cruzada de los **4 `.txt`** con su ROI y las conclusiones de calibración.

---

## 3. Compilación y Empaquetado en Windows

```powershell
# Verificación estática y pruebas
flutter analyze
flutter test

# Compilación de producción Windows x64
flutter build windows --release

# Compilación del instalador Inno Setup 6
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" "windows\installer\la_quiniplaya.iss"
```

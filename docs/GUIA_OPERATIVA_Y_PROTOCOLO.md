# Guía Operativa y Protocolo de Trabajo — «La Quiniplaya»

## 1. Ciclo Operativo de una Jornada

Todas las cargas y el borrado de jornadas se ejecutan desde el menú superior **Operaciones**:

1. **1. Alta de jornada (JSON):**
   - Selecciona el archivo `.json` generado por JOBS (o pégalo desde el portapapeles).
   - Revisa y, si es necesario, edita cualquier encuentro, horario, porcentaje o pronóstico en la previsualización.
   - Al confirmar, el sistema renombra y guarda `01_jornadas/JXX_<temporada>_jornada.json`, añade la jornada al Panel 1 (en orden descendente por número de jornada) y dibuja el Boleto Maestro en el Panel 2.

2. **2. Importar predicción y reducciones (`.md` + `.txt`):**
   - Selecciona a la vez el informe técnico `.md` y los archivos auxiliares `.txt` de reducción (0, 1, 2 o 3+), o pégalos desde el portapapeles.
   - El diálogo valida simultáneamente el informe Markdown (pestaña 1) y los archivos `.txt` (pestaña 2), mostrando las cabeceras clicables de cada fichero `.txt` (número de líneas —admite incluso `0` con aviso explícito— y validación de 14 signos `[1, X, 2]`): al pulsar cualquier cabecera se visualiza el archivo completo antes de pulsar la confirmación global.
   - Al confirmar, renombra y guarda en `02_predicciones/JXX_<temporada>_prediccion.md` y `04_reducciones/JXX_<temporada>_reduccion_<estrategia>.txt`.

3. **3. Importar resultados y post-jornada (`.json` + `.md`):**
   - Selecciona a la vez el JSON de resultados/escrutinio y el informe Markdown de auditoría (o pégalos desde el portapapeles).
   - Revisa ambas pestañas y confirma para guardar `03_resultados/JXX_<temporada>_resultados.json`, `05_auditoria/JXX_<temporada>_auditoria.md` y actualizar el archivo de jornada en `01_jornadas/`.
   - El Panel 2 se actualiza automáticamente con resultados, aciertos/fallos verde-rojo, totales `X/14` + P15 y escrutinio SELAE; el Panel 4 presenta el resumen económico, la auditoría cruzada local, la validación visual con columna de marcador y el resto del informe de auditoría.

4. **Corrección mediante borrado:**
   - Una vez sellada una fase no se permite sobreescribirla. Si hubiera un error grave, utiliza **Operaciones → Borrar jornada seleccionada**, que muestra la lista exacta de archivos en las 5 carpetas y elimina todo limpiamente antes de repetir el alta.

---

## 2. Exportación a PDF (Menú «Descargas»)

- **Descargar PDF del Boleto Maestro:** Exporta el boleto visual completo con resultados (o casillas en blanco si aún está abierto), las 4 estrategias, `% LAE` vs. `% Real` y el escrutinio oficial al mismo ancho.
- **Descargar PDF del Informe de Predicción:** Exporta únicamente el informe técnico y sus tablas/razonamientos (excluyendo los archivos `.txt` de reducidas y sus columnas).
- **Descargar PDF del Informe de Auditoría:** Exporta el balance económico, la tabla visual de validación con columna de marcador, la auditoría local cruzada y las conclusiones de calibración.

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

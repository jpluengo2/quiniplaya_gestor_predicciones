# Reglas Permanentes de Arquitectura — «La Quiniplaya: Gestor de Predicciones» (v2.0.0)

1. **Separación de plataformas:**
   - **Raíz del repositorio (`lib/`, `windows/`):** Gestor principal exclusivamente para **Windows Desktop (x64)**. No añadir dependencias de Firebase, Web ni plugins móviles innecesarios en el `pubspec.yaml` raíz.
   - **Subproyecto `visor_web/`:** Subproducto independiente **Flutter Web** (*Visualizador Web de la Quiniela en Curso*) compilado para `https://jpluengo.com/visor_quiniela/index.html` con repositorio único (`/visor_quiniela/repositorio/`), `api_repositorio.php`, 3 paneles y sin lógica de archivos `.txt` de reducciones.
2. **Identidad del binario:** El ejecutable compilado debe llamarse exactamente `La_Quiniplaya_Gestor_de_Predicciones.exe` en `windows/CMakeLists.txt`, `windows/runner/main.cpp` y `windows/runner/Runner.rc`.
3. **Calidad de código:**
   - Mantener `flutter analyze` en **0 issues**.
   - Liberar todos los controladores (`MultiSplitViewController`, `TextEditingController`, `ScrollController`, `FocusNode`, `TabController`) en `dispose()`.
   - Proteger todo uso de `BuildContext` tras `await` con `if (!mounted) return;` o `if (!context.mounted) return;`.
4. **Herencia de diseño y ergonomía:**
   - Reutilizar el patrón `PanelCard` con zoom lógico (`50%` a `250%` vía `MediaQuery` + `TextScaler`) y controles de columna (**Minimizar**, **Restaurar**, **Maximizar**).
   - Mantener `ThemeMode` global en `QuiniplayaProvider` persistido en `SharedPreferences`, `MyCustomScrollBehavior` (ratón + táctil) e `initializeDateFormatting('es_ES')` en `main()`.
   - Mostrar el estado de la jornada únicamente en la barra superior de título; suprimir menciones de estados internos en los 4 paneles y diálogos.
   - Panel 1 mantiene su estética limpia mostrando el **ROI de `Oficial`** tras Fase 3; la cabecera económica de Panel 4 y del PDF de Auditoría muestran igualmente los datos específicos de **`Oficial`**.
5. **Máquina de 3 fases obligatorias, estrategia `Oficial` y repositorio cronológico en 6 carpetas:**
   - Máquina lineal estricta: `Fase 1: Predicción` → `Fase 2: Sellada (Oficial)` → `Fase 3: Cerrada / Auditada`. Prohibido transicionar de Fase 1 a Fase 3 sin haber validado y sellado previamente la Fase 2.
   - Bloquear segundas subidas tras sellar una fase; la corrección de errores graves sellados se realiza mediante `Operaciones → Borrar jornada seleccionada` (limpieza atómica en las 6 carpetas).
   - Estructura cronológica `repositorio_quiniplaya/`:
     - `01_jornadas/` (`JXX_<temporada>_jornada.json`)
     - `02_predicciones/` (`JXX_<temporada>_prediccion.md`)
     - `03_reducciones/` (`JXX_<temporada>_reduccion_<estrategia>.txt` teóricos de Fase 1)
     - `04_oficial/` (`JXX_<temporada>_oficial.json` y `JXX_<temporada>_reduccion_Oficial.txt`; nunca `.md`)
     - `05_resultados/` (`JXX_<temporada>_resultados.json`)
     - `06_auditoria/` (`JXX_<temporada>_auditoria.md`)
   - En Fase 1, los 3 archivos `.txt` teóricos validan 14 signos `[1, X, 2]` en mayúsculas por línea (> 0 líneas), informando del total de apuestas y coste sin lanzar advertencias por diferir de 96/144. En Fase 2, `reduccion_Oficial.txt` exige además `lineas.length == totalApuestas`, `inversionEuros == totalApuestas * 0.75` (±0,01 €) y coherencia signo a signo contra `oficial.json`.
   - En Fase 3, `AuditoriaTxtService` cruza localmente los **4 archivos `.txt`** (`Standar-5S`, `Standar-6S`, `Alternativa` y **`Oficial`**) frente a los 14 resultados reales.
   - En el PDF descargable de Predicción no se incluyen los archivos `.txt`.
6. **Documentación técnica:** Mantener la documentación técnica del proyecto centralizada en `/docs/`.

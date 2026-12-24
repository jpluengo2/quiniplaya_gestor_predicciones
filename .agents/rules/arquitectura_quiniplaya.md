# Reglas Permanentes de Arquitectura — «La Quiniplaya: Gestor de Predicciones»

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
5. **Control interno de 3 fases y repositorio en 5 carpetas:**
   - Control interno estricto: alta de jornada → carga de predicción y reducciones → carga de resultados y auditoría.
   - Bloquear segundas subidas tras sellar una fase; la corrección de errores graves sellados se realiza mediante `Operaciones → Borrar jornada seleccionada` (limpieza atómica en las 5 carpetas).
   - Estructura común `repositorio_quiniplaya/` con:
     - `01_jornadas/` (`JXX_<temporada>_jornada.json`)
     - `02_predicciones/` (`JXX_<temporada>_prediccion.md`)
     - `03_resultados/` (`JXX_<temporada>_resultados.json`)
     - `04_reducciones/` (`JXX_<temporada>_reduccion_<estrategia>.txt`)
     - `05_auditoria/` (`JXX_<temporada>_auditoria.md`)
   - Los archivos `.txt` de reducción validan estrictamente los 14 signos `[1, X, 2]` por línea no vacía, admitiendo cualquier número de líneas (incluso `0`, avisando si está vacío). En el PDF descargable de Predicción no se incluyen los archivos `.txt`.
6. **Documentación técnica:** Mantener la documentación técnica del proyecto centralizada en `/docs/`.

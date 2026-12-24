# Reglas Permanentes de Arquitectura — «La Quiniplaya: Gestor de Predicciones»

1. **Plataforma única:** Desarrollar exclusivamente para **Windows Desktop (x64)**. No añadir dependencias de Firebase, Web ni plugins móviles innecesarios.
2. **Identidad del binario:** El ejecutable compilado debe llamarse exactamente `La_Quiniplaya_Gestor_de_Predicciones.exe` en `windows/CMakeLists.txt`, `windows/runner/main.cpp` y `windows/runner/Runner.rc`.
3. **Calidad de código:**
   - Mantener `flutter analyze` en **0 issues**.
   - Liberar todos los controladores (`MultiSplitViewController`, `TextEditingController`, `ScrollController`, `FocusNode`, `TabController`) en `dispose()`.
   - Proteger todo uso de `BuildContext` tras `await` con `if (!mounted) return;` o `if (!context.mounted) return;`.
4. **Herencia de diseño y ergonomía:**
   - Reutilizar el patrón `PanelCard` con zoom lógico (`50%` a `250%` vía `MediaQuery` + `TextScaler`) y controles de columna (**Minimizar**, **Restaurar**, **Maximizar**).
   - Mantener `ThemeMode` global en `QuiniplayaProvider` persistido en `SharedPreferences`, `MyCustomScrollBehavior` (ratón + táctil) e `initializeDateFormatting('es_ES')` en `main()`.
5. **Máquina de 3 estados y repositorio en 4 carpetas:**
   - Estados estrictos: `jornada_validada` → `prediccion_validada` → `jornada_cerrada`.
   - Bloquear segundas subidas tras sellar una fase; la corrección de errores graves sellados se realiza mediante borrado completo de la jornada (limpieza atómica en las 4 carpetas).
   - Estructura común `repositorio_quiniplaya/` con `01_jornadas/`, `02_predicciones/`, `03_resultados/` y `04_reducciones/` y nomenclatura `JXX_<temporada>_...`.
   - Los archivos `.txt` de reducción validan estrictamente los 14 signos `[1, X, 2]` por línea no vacía, admitiendo cualquier número de líneas (incluso `0`, avisando si está vacío).

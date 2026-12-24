# Documentación Técnica y Arquitectura — «La Quiniplaya: Gestor de Predicciones»

> **Versión:** `1.1.1+3` · **SDK:** Flutter `3.41.4` / Dart `3.11.1`  
> **Plataforma objetivo:** Windows Desktop (x64)  
> **Ejecutable:** `La_Quiniplaya_Gestor_de_Predicciones.exe`  
> **Repositorio GitHub:** `https://github.com/jpluengo2/quiniplaya_gestor_predicciones`  
> **Cuaderno de análisis vinculado:** *JOBS: Análisis y Predicción de Quinielas SELAE*

---

## 1. Visión General

**La Quiniplaya: Gestor de Predicciones** es la aplicación de escritorio Windows que actúa como visualizador oficial, gestor de fases y repositorio estructurado local de apoyo técnico al Director de Apuestas.

### Responsabilidades por Entorno
- **Cuaderno JOBS (Gemini):** Inteligencia estadística, contraste de clasificaciones (*LaLiga EA Sports*, *LaLiga Hypermotion*, *Liga F*) y memoria histórica de calibración.
- **La Quiniplaya (Windows Desktop):** Importación validada (archivos locales y portapapeles), visualización en 4 paneles redimensionables, tablero visual estilo boleto oficial SELAE (`[1][X][2]` y `[0][1][2][M]`), auditoría cruzada independiente de reducciones `.txt`, exportación directa a **PDF** y archivo estructurado en **5 carpetas locales**.

---

## 2. Arquitectura por Capas

```mermaid
flowchart TD
    MAIN["lib/main.dart\n• WidgetsFlutterBinding\n• initializeDateFormatting('es_ES')\n• QuiniplayaApp (Material 3 Claro/Oscuro)"]
    PROV["lib/providers/quiniplaya_provider.dart\n• Estado global (ChangeNotifier)\n• Control interno de fases\n• Preferencias SharedPreferences"]
    MOD["lib/models/jornada_model.dart\n• JornadaModel, PartidoQuiniela\n• ResultadoPartido, Escrutinio, Balance"]
    PARSE["lib/services/import_parser_service.dart\n• JSON Fase 1 y Fase 2\n• Validador .txt (14 signos, 0..N líneas)\n• Auditoría cruzada local"]
    STORE["lib/services/local_storage_service.dart\n• repositorio_quiniplaya/{01..05}\n• Renombre JXX_<temp>_...\n• Borrado atómico 5 carpetas"]
    PDF["lib/services/pdf_export_service.dart\n• PDF Boleto Maestro\n• PDF Informe Predicción (sin .txt)\n• PDF Informe Auditoría"]
    UI["lib/ui/\n• HomePage (AppBar: Operaciones, Carpetas, Descargas)\n• 4 PanelCard (Zoom 50-250% + Min/Rest/Max)\n• QuinielaBoletoGrid (estilo oficial SELAE)"]

    MAIN --> PROV --> UI
    PROV --> MOD & PARSE & STORE
    UI --> PDF
```

---

## 3. Estructura del Código Fuente y Repositorio Local

### 3.1 Proyecto Flutter
```text
quiniplaya_gestor_predicciones/
├── .agents/rules/arquitectura_quiniplaya.md
├── docs/
│   ├── ARQUITECTURA_Y_PROYECTO.md
│   └── GUIA_OPERATIVA_Y_PROTOCOLO.md
├── lib/
│   ├── main.dart
│   ├── config/
│   │   ├── app_scroll_behavior.dart
│   │   └── app_theme.dart
│   ├── models/
│   │   └── jornada_model.dart
│   ├── providers/
│   │   └── quiniplaya_provider.dart
│   ├── services/
│   │   ├── import_parser_service.dart
│   │   ├── local_storage_service.dart
│   │   └── pdf_export_service.dart
│   └── ui/
│       ├── delegates/jornada_search_delegate.dart
│       ├── dialogs/ (alta, predicción, resultados, chuleta, ajustes, borrado)
│       ├── pages/home_page.dart
│       ├── panels/ (jornadas_list, boleto, prediccion, post_jornada)
│       └── widgets/ (panel_card, quiniela_boleto_grid, markdown_report_viewer, custom_pre_builder)
├── test/
│   ├── fixtures/j31_2026_27/   # Solo pruebas automatizadas (excluido del binario release)
│   ├── import_parser_service_test.dart
│   ├── local_storage_service_test.dart
│   ├── pdf_export_service_test.dart
│   ├── ui_flows_regression_test.dart
│   └── widget_test.dart
└── windows/
    ├── CMakeLists.txt          # BINARY_NAME = La_Quiniplaya_Gestor_de_Predicciones
    └── installer/la_quiniplaya.iss
```

### 3.2 Repositorio Local en 5 Carpetas (`repositorio_quiniplaya/`)
Precreado junto al ejecutable tanto en el paquete portable `.zip` como en el instalador de Inno Setup 6 (personalizable en **Ajustes**):

| Carpeta | Archivo Normalizado | Fase que lo genera |
| :--- | :--- | :--- |
| `01_jornadas/` | `JXX_<temporada>_jornada.json` | Alta de jornada (y actualizado en cierre) |
| `02_predicciones/` | `JXX_<temporada>_prediccion.md` | Importación de predicción |
| `03_resultados/` | `JXX_<temporada>_resultados.json` | Importación de resultados y auditoría |
| `04_reducciones/` | `JXX_<temporada>_reduccion_<estrategia>.txt` | Importación de predicción (0..N archivos) |
| `05_auditoria/` | `JXX_<temporada>_auditoria.md` | Importación de resultados y auditoría |

---

## 4. Decisiones de Diseño Visual y Ergonomía (v1.1.1)

- **Barra superior única con estado:** El estado operativo de la jornada seleccionada figura exclusivamente en el título de la barra superior (`La Quiniplaya · Jornada XX (2026-27) — ...`), evitando ruido visual en los 4 paneles.
- **Menús operativos centralizados:** `Operaciones` (todas las cargas y el borrado de jornadas, sin botones duplicados dentro de los paneles), `Carpetas` (acceso directo en Explorador a la raíz y las 5 subcarpetas) y `Descargas` (exportación a PDF de Boleto Maestro, Informe de Predicción sin `.txt` e Informe de Auditoría).
- **Panel 1 (Jornadas — Gama amarilla):** Orden descendente por número de jornada, tarjeta adaptativa con temporada en badge amarillo (arriba derecha) y ROI (abajo derecha) que colapsa limpiamente a Jornada + Fecha en anchos estrechos.
- **Panel 2 (Boleto Maestro — Fondo azul suave):** Diseño visual compacto tipo boleto SELAE con casillas `[1][X][2]` y `[0][1][2][M]` ×2 para el Pleno al 15, columna `REAL` delante (en blanco hasta cargar resultados), pronósticos jugados en **rojo boleto** en Fase 1 (y verde/rojo acierto-fallo en Fase 2), `% LAE` y `% REAL` detrás con indicadores de valor esperado, y cuadro de escrutinio ajustado al mismo ancho exacto que el boleto.
- **Panel 3 (Predicción — Fondo blanco):** Lectura optimizada de Markdown GFM con bandeja inferior para consultar/abrir archivos `.txt` (excluidos de la exportación PDF). En la importación simultánea, la pestaña `.txt` presenta cabeceras clicables que muestran el archivo completo para supervisión antes de la confirmación global.
- **Panel 4 (Post-Jornada):** Línea económica/ROI, auditoría local cruzada, sección 1 presentada con el mismo diseño visual del Boleto Maestro incorporando columna independiente de **Goles / Marcador**, seguida del resto del informe Markdown de auditoría.

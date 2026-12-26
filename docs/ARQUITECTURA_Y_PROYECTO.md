# Documentación Técnica y Arquitectura — «La Quiniplaya: Gestor de Predicciones»

> **Versión:** `2.0.0+4` · **SDK:** Flutter `3.41.4` / Dart `3.11.1`  
> **Plataforma objetivo:** Windows Desktop (x64)  
> **Ejecutable:** `La_Quiniplaya_Gestor_de_Predicciones.exe`  
> **Repositorio GitHub:** `https://github.com/jpluengo2/quiniplaya_gestor_predicciones`  
> **Cuaderno de análisis vinculado:** *JOBS: Análisis y Predicción de Quinielas SELAE*

---

## 1. Visión General

**La Quiniplaya: Gestor de Predicciones** es la aplicación de escritorio Windows que actúa como visualizador oficial, gestor de la máquina lineal de **3 fases obligatorias** y repositorio estructurado local de apoyo técnico al Director de Apuestas.

### Responsabilidades por Entorno
- **Cuaderno JOBS (Gemini):** Inteligencia estadística, generación de las 4 estrategias teóricas (Fase 1), reducción matemática 100 % al 13 de la apuesta definitiva `Oficial` (Fase 2) y auditoría post-jornada de 5 estrategias (Fase 3).
- **La Quiniplaya (Windows Desktop):** Importación validada (archivos locales y portapapeles) con asistentes por cabecera de iconos, visualización en 4 paneles redimensionables, tablero visual estilo boleto oficial SELAE (`[1][X][2]` y `[0][1][2][M]`) con 5ª estrategia `Oficial`, auditoría cruzada independiente de los **4 `.txt` reducidos**, exportación directa a **PDF** y archivo cronológico en **6 carpetas locales**.

---

## 2. Arquitectura por Capas

```mermaid
flowchart TD
    MAIN["lib/main.dart\n• WidgetsFlutterBinding\n• initializeDateFormatting('es_ES')\n• QuiniplayaApp (Material 3 Claro/Oscuro)"]
    PROV["lib/providers/quiniplaya_provider.dart\n• Estado global (ChangeNotifier)\n• Máquina lineal estricta de 3 fases\n• Preferencias SharedPreferences"]
    MOD["lib/models/jornada_model.dart\n• JornadaModel, PartidoQuiniela\n• ApuestaOficial (Fase 2)\n• ResultadoPartido, Escrutinio, Balance"]
    PARSE["lib/services/import_parser_service.dart\n• Validadores Fase 1, Fase 2 (Oficial) y Fase 3\n• Cruce signo a signo oficial.json vs .txt"]
    AUDIT["lib/services/auditoria_txt_service.dart\n• Auditoría local cruzada de 4 .txt\n• Standar-5S, Standar-6S, Alternativa y Oficial"]
    STORE["lib/services/local_storage_service.dart\n• repositorio_quiniplaya/{01..06}\n• Renombre JXX_<temp>_...\n• Borrado atómico 6 carpetas"]
    PDF["lib/services/pdf_export_service.dart\n• PDF Boleto Maestro (4 o 5 est.)\n• PDF Informe Predicción (sin .txt)\n• PDF Auditoría (ROI Oficial + 4 .txt)"]
    UI["lib/ui/\n• HomePage (Operaciones 3 Fases, Carpetas 6, Descargas)\n• 4 PanelCard (Zoom 50-250% + Min/Rest/Max)\n• QuinielaBoletoGrid (estilo SELAE + columna OFICIAL)"]

    MAIN --> PROV --> UI
    PROV --> MOD & PARSE & AUDIT & STORE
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
│   ├── GUIA_OPERATIVA_Y_PROTOCOLO.md
│   └── VISOR_WEB_ARQUITECTURA_Y_DESPLIEGUE.md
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
│   │   ├── auditoria_txt_service.dart
│   │   ├── import_parser_service.dart
│   │   ├── local_storage_service.dart
│   │   └── pdf_export_service.dart
│   └── ui/
│       ├── delegates/jornada_search_delegate.dart
│       ├── dialogs/ (import_fase1, import_oficial, import_resultados, chuleta_prompts, settings, delete_jornada)
│       ├── pages/home_page.dart
│       ├── panels/ (jornadas_list, boleto, prediccion, post_jornada)
│       └── widgets/ (panel_card, quiniela_boleto_grid, markdown_report_viewer, custom_pre_builder)
├── test/
│   ├── fixtures/j31_2026_27/   # Solo pruebas automatizadas (excluido del binario release)
│   ├── auditoria_txt_service_test.dart
│   ├── import_parser_service_test.dart
│   ├── local_storage_service_test.dart
│   ├── pdf_export_service_test.dart
│   ├── ui_flows_regression_test.dart
│   └── widget_test.dart
└── windows/
    ├── CMakeLists.txt          # BINARY_NAME = La_Quiniplaya_Gestor_de_Predicciones
    └── installer/la_quiniplaya.iss
```

### 3.2 Repositorio Local Cronológico en 6 Carpetas (`repositorio_quiniplaya/`)
Precreado limpio (sin jornadas precargadas) junto al ejecutable tanto en el paquete portable `.zip` como en el instalador de Inno Setup 6 (personalizable en **Ajustes**):

| Carpeta | Archivo Normalizado | Fase que lo genera |
| :--- | :--- | :--- |
| `01_jornadas/` | `JXX_<temporada>_jornada.json` | Fase 1 (actualizado en Fase 2 y Fase 3) |
| `02_predicciones/` | `JXX_<temporada>_prediccion.md` | Fase 1 (Pre-Jornada) |
| `03_reducciones/` | `JXX_<temporada>_reduccion_<estrategia>.txt` | Fase 1 (`Standar-5S`, `Standar-6S`, `Alternativa`) |
| `04_oficial/` | `JXX_<temporada>_oficial.json` y `JXX_<temporada>_reduccion_Oficial.txt` | Fase 2 (Sellado Oficial · sin `.md`) |
| `05_resultados/` | `JXX_<temporada>_resultados.json` | Fase 3 (Post-Jornada) |
| `06_auditoria/` | `JXX_<temporada>_auditoria.md` | Fase 3 (Post-Jornada) |

---

## 4. Decisiones de Diseño Visual y Ergonomía (v2.0.0)

- **Barra superior única con estado:** El estado operativo de la jornada seleccionada figura exclusivamente en el título de la barra superior (`Fase 1: Predicción`, `Fase 2: Sellada (Oficial)` o `Fase 3: Cerrada / Auditada`), evitando ruido visual en los 4 paneles.
- **Menús operativos centralizados:** `Operaciones` (las 3 fases, la Chuleta de 3 Prompts y el borrado atómico), `Carpetas` (acceso directo a la raíz y a las 6 subcarpetas cronológicas) y `Descargas` (PDF del Boleto Maestro, Informe de Predicción sin `.txt` e Informe de Auditoría).
- **Panel 1 (Jornadas — Gama amarilla):** Mantiene su diseño limpio y adaptativo; tras cerrar Fase 3 muestra específicamente el **ROI de la apuesta `Oficial`**.
- **Panel 2 (Boleto Maestro — Fondo azul suave):** Diseño visual tipo boleto SELAE con 4 estrategias en Fase 1 y la **5ª columna destacada `OFICIAL`** al sellar Fase 2 (con badge económico `Oficial · sistema · N ap. · XX,XX €` en cabecera), más escrutinio oficial SELAE ajustado al ancho exacto del boleto.
- **Panel 3 (Predicción — Fondo blanco):** Lectura Markdown GFM más bandeja inferior de `.txt` (`03_reducciones/` y, tras Fase 2, chip destacado de `Oficial` desde `04_oficial/`).
- **Panel 4 (Post-Jornada):** Cabecera económica dedicada a la apuesta sellada **`Oficial`** (Inversión, Premios, Beneficio y ROI Oficial), **Auditoría Cruzada Local** para las **4 estrategias reducidas** (`Standar-5S`, `Standar-6S`, `Alternativa`, `Oficial`) con su ROI individual, sección 1 visual de 5 estrategias con columna de goles y resto del informe Markdown de auditoría.

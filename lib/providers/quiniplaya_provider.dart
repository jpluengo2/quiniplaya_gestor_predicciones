import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/jornada_model.dart';
import '../services/auditoria_txt_service.dart';
import '../services/import_parser_service.dart';
import '../services/local_storage_service.dart';

/// Proveedor global de estado de «La Quiniplaya» (v2.0.0 — Protocolo de 3 Fases).
/// Coordina preferencias persistentes, jornadas locales en 6 carpetas cronológicas,
/// máquina lineal estricta (Fase 1 -> Fase 2 Oficial -> Fase 3 Cerrada),
/// lectura de informes Markdown / reducciones `.txt` y auditoría local cruzada de 4 `.txt`.
class QuiniplayaProvider extends ChangeNotifier {
  static const String _darkModePrefKey = 'quiniplaya_dark_mode';
  static const String _temporadaPrefKey = 'quiniplaya_temporada_activa';
  static const String _repoRootPrefKey = 'quiniplaya_repo_root_path';
  static const String defaultTemporada = '2026-27';

  final LocalStorageService _storage;
  final ImportParserService _parser;
  final AuditoriaTxtService _auditoriaService;
  final bool _useCustomInjectedStorage;

  ThemeMode _themeMode = ThemeMode.light;
  String _temporadaActiva = defaultTemporada;
  bool _isLoading = true;
  bool _isDetailLoading = false;
  String? _errorMessage;

  List<JornadaModel> _jornadas = [];
  JornadaModel? _selectedJornada;
  String? _prediccionMarkdown;
  String? _resultadosMarkdown;
  List<ReduccionArchivoInfo> _reduccionesActuales = [];
  List<AuditoriaCruzadaResultado> _auditoriaCruzada = [];

  // Caché ligera de textos de informes para el buscador global
  final Map<String, String> _prediccionCache = {};
  final Map<String, String> _resultadosCache = {};

  QuiniplayaProvider({
    LocalStorageService? storageService,
    ImportParserService? parserService,
    AuditoriaTxtService? auditoriaService,
    bool autoInitialize = true,
  })  : _storage = storageService ?? LocalStorageService(),
        _parser = parserService ?? ImportParserService(),
        _auditoriaService = auditoriaService ?? AuditoriaTxtService(),
        _useCustomInjectedStorage = storageService != null {
    if (autoInitialize) {
      initialize();
    } else {
      _isLoading = false;
    }
  }

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get temporadaActiva => _temporadaActiva;
  String get repoRootPath => _storage.rootPath;
  bool get isLoading => _isLoading;
  bool get isDetailLoading => _isDetailLoading;
  String? get errorMessage => _errorMessage;

  List<JornadaModel> get jornadas => List.unmodifiable(_jornadas);
  JornadaModel? get selectedJornada => _selectedJornada;
  String? get prediccionMarkdown => _prediccionMarkdown;
  String? get resultadosMarkdown => _resultadosMarkdown;
  List<ReduccionArchivoInfo> get reduccionesActuales =>
      List.unmodifiable(_reduccionesActuales);
  List<AuditoriaCruzadaResultado> get auditoriaCruzada =>
      List.unmodifiable(_auditoriaCruzada);

  ImportParserService get parser => _parser;
  LocalStorageService get storage => _storage;
  AuditoriaTxtService get auditoriaService => _auditoriaService;

  /// Solo permite sellar Fase 2 (Oficial) cuando la jornada está en Fase 1.
  bool get puedeImportarOficial =>
      _selectedJornada?.estado == JornadaEstado.fase1Prediccion;

  /// Prohibido saltar de Fase 1 a Fase 3: solo habilitado tras sellar Fase 2 (Oficial).
  bool get puedeImportarResultados =>
      _selectedJornada?.estado == JornadaEstado.fase2OficialSellada;

  bool get tienePrediccionDisponible =>
      _selectedJornada != null &&
      _prediccionMarkdown != null &&
      _prediccionMarkdown!.trim().isNotEmpty;

  bool get tieneAuditoriaDisponible =>
      _selectedJornada != null &&
      _selectedJornada!.estado == JornadaEstado.fase3Cerrada &&
      _resultadosMarkdown != null &&
      _resultadosMarkdown!.trim().isNotEmpty;

  String cachedPrediccionText(JornadaModel j) =>
      _prediccionCache[j.idUnico] ?? '';

  String cachedResultadosText(JornadaModel j) =>
      _resultadosCache[j.idUnico] ?? '';

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool(_darkModePrefKey) ?? false;
      final savedTemporada = prefs.getString(_temporadaPrefKey);
      final savedRoot = prefs.getString(_repoRootPrefKey);

      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
      if (savedTemporada != null && savedTemporada.trim().isNotEmpty) {
        _temporadaActiva = savedTemporada.trim();
      }
      if (!_useCustomInjectedStorage &&
          savedRoot != null &&
          savedRoot.trim().isNotEmpty) {
        _storage.setRootPath(savedRoot.trim());
      }

      await reloadJornadas();
    } catch (e) {
      _errorMessage = 'Error al inicializar el repositorio local: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> reloadJornadas({String? selectIdUnico}) async {
    _jornadas = await _storage.loadAllJornadas();
    await _preloadSearchCache();

    if (_jornadas.isEmpty) {
      _selectedJornada = null;
      _prediccionMarkdown = null;
      _resultadosMarkdown = null;
      _reduccionesActuales = [];
      _auditoriaCruzada = [];
      notifyListeners();
      return;
    }

    final targetId = selectIdUnico ?? _selectedJornada?.idUnico;
    JornadaModel? nextSelected;
    if (targetId != null) {
      for (final j in _jornadas) {
        if (j.idUnico == targetId) {
          nextSelected = j;
          break;
        }
      }
    }
    nextSelected ??= _jornadas.first;
    await selectJornada(nextSelected);
  }

  Future<void> _preloadSearchCache() async {
    _prediccionCache.clear();
    _resultadosCache.clear();
    for (final j in _jornadas) {
      final pred = await _storage.readPrediccionMarkdown(j);
      if (pred != null) _prediccionCache[j.idUnico] = pred;
      if (j.estado == JornadaEstado.fase3Cerrada) {
        final res = await _storage.readResultadosMarkdown(j);
        if (res != null) _resultadosCache[j.idUnico] = res;
      }
    }
  }

  Future<void> selectJornada(JornadaModel jornada) async {
    _selectedJornada = jornada;
    _isDetailLoading = true;
    notifyListeners();

    try {
      _prediccionMarkdown = await _storage.readPrediccionMarkdown(jornada);
      _resultadosMarkdown = await _storage.readResultadosMarkdown(jornada);
      _reduccionesActuales = await _storage.readReduccionesTxt(jornada);

      if (_prediccionMarkdown != null) {
        _prediccionCache[jornada.idUnico] = _prediccionMarkdown!;
      }
      if (_resultadosMarkdown != null) {
        _resultadosCache[jornada.idUnico] = _resultadosMarkdown!;
      }

      _recalculateCrossAudit();
    } finally {
      _isDetailLoading = false;
      notifyListeners();
    }
  }

  void _recalculateCrossAudit() {
    final jornada = _selectedJornada;
    if (jornada == null ||
        !jornada.tieneResultados ||
        _reduccionesActuales.isEmpty) {
      _auditoriaCruzada = [];
      return;
    }

    _auditoriaCruzada = _auditoriaService.auditarJornada(
      jornada: jornada,
      reducciones: _reduccionesActuales,
    );
  }

  bool existsJornada(String temporada, int numeroJornada) {
    final targetId = '${temporada.trim()}_J$numeroJornada';
    return _jornadas.any((j) => j.idUnico == targetId);
  }

  /// Fase 1: Sella Alta JSON (`01_jornadas/`), Informe Predicción `.md` (`02_predicciones/`)
  /// y las 3 reducciones teóricas `.txt` (`03_reducciones/`).
  Future<JornadaModel> confirmarFase1Prediccion({
    required JornadaModel jornada,
    required String prediccionMarkdown,
    required List<ReduccionArchivoInput> reducciones,
  }) async {
    if (existsJornada(jornada.temporada, jornada.numeroJornada)) {
      throw StateError(
        'Ya existe la ${jornada.etiquetaCorta} en el repositorio. '
        'Si necesitas corregirla, utiliza "Borrar jornada seleccionada" en el menú Operaciones.',
      );
    }
    final saved = await _storage.saveFase1Prediccion(
      jornada: jornada,
      prediccionMarkdown: prediccionMarkdown,
      reducciones: reducciones,
    );
    await reloadJornadas(selectIdUnico: saved.idUnico);
    return saved;
  }

  /// Fase 2: Sella la apuesta definitiva `Oficial` (`04_oficial/oficial.json` + `.txt`).
  Future<JornadaModel> confirmarFase2Oficial({
    required JornadaModel jornada,
    required ApuestaOficial apuestaOficial,
    required List<String> lineasOficial,
  }) async {
    if (jornada.estado != JornadaEstado.fase1Prediccion) {
      throw StateError(
        'La ${jornada.etiquetaCorta} ya tiene sellada la apuesta Oficial o está cerrada. '
        'No se permiten nuevas subidas sobre Fase 2.',
      );
    }
    final updated = await _storage.saveFase2Oficial(
      jornada: jornada,
      apuestaOficial: apuestaOficial,
      lineasOficial: lineasOficial,
    );
    await reloadJornadas(selectIdUnico: updated.idUnico);
    return updated;
  }

  /// Fase 3: Sella resultados reales, escrutinio e informe de auditoría post-jornada.
  /// Bloquea estrictamente cualquier intento de transición directa desde Fase 1.
  Future<JornadaModel> confirmarFase3Cierre({
    required JornadaModel jornada,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    required BalanceJornada? balance,
    required String auditoriaMarkdown,
  }) async {
    if (jornada.estado != JornadaEstado.fase2OficialSellada) {
      throw StateError(
        'Para cerrar la ${jornada.etiquetaCorta} (Fase 3) primero debes sellar la apuesta definitiva Oficial (Fase 2).',
      );
    }
    final closed = await _storage.saveFase3Cierre(
      jornada: jornada,
      resultados: resultados,
      escrutinio: escrutinio,
      balance: balance,
      auditoriaMarkdown: auditoriaMarkdown,
    );
    await reloadJornadas(selectIdUnico: closed.idUnico);
    return closed;
  }

  /// Borra una jornada completa junto con todos sus archivos en las 6 carpetas.
  Future<int> borrarJornadaCompleta(JornadaModel jornada) async {
    final deletedCount = await _storage.deleteJornadaComplete(jornada);
    await reloadJornadas();
    return deletedCount;
  }

  Future<void> toggleDarkMode(bool enabled) async {
    _themeMode = enabled ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModePrefKey, enabled);
  }

  Future<void> setTemporadaActiva(String temporada) async {
    final cleaned = temporada.trim();
    if (cleaned.isEmpty) return;
    _temporadaActiva = cleaned;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_temporadaPrefKey, cleaned);
  }

  Future<void> setRepoRootPath(String newPath) async {
    final cleaned = newPath.trim();
    if (cleaned.isEmpty) return;
    _storage.setRootPath(cleaned);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_repoRootPrefKey, cleaned);
    await reloadJornadas();
  }

  Future<void> resetRepoRootPath() async {
    final defaultPath = LocalStorageService.resolveDefaultRootPath();
    _storage.setRootPath(defaultPath);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_repoRootPrefKey);
    await reloadJornadas();
  }

  Future<void> openFolderInExplorer([String? subfolder]) {
    return _storage.openFolderInExplorer(subfolder);
  }

  Future<void> openFileInSystem(String filePath) {
    return _storage.openFileInSystem(filePath);
  }
}

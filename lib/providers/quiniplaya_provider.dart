import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/jornada_model.dart';
import '../services/import_parser_service.dart';
import '../services/local_storage_service.dart';

/// Proveedor global de estado de «La Quiniplaya».
/// Coordina preferencias persistentes, jornadas locales, máquina de 3 estados,
/// lectura de informes Markdown / reducciones `.txt` y auditoría local cruzada.
class QuiniplayaProvider extends ChangeNotifier {
  static const String _darkModePrefKey = 'quiniplaya_dark_mode';
  static const String _temporadaPrefKey = 'quiniplaya_temporada_activa';
  static const String _repoRootPrefKey = 'quiniplaya_repo_root_path';
  static const String defaultTemporada = '2026-27';

  final LocalStorageService _storage;
  final ImportParserService _parser;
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
    bool autoInitialize = true,
  })  : _storage = storageService ?? LocalStorageService(),
        _parser = parserService ?? ImportParserService(),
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

  bool get puedeImportarPrediccion =>
      _selectedJornada?.estado == JornadaEstado.jornadaValidada;

  bool get puedeImportarResultados =>
      _selectedJornada?.estado == JornadaEstado.prediccionValidada;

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
      if (j.estado != JornadaEstado.jornadaValidada) {
        final pred = await _storage.readPrediccionMarkdown(j);
        if (pred != null) _prediccionCache[j.idUnico] = pred;
      }
      if (j.estado == JornadaEstado.jornadaCerrada) {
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

    final results = <AuditoriaCruzadaResultado>[];
    for (final red in _reduccionesActuales) {
      final balanceDeclarado =
          jornada.balance?.porEstrategia[red.estrategia];
      results.add(
        _parser.auditarReduccionLocal(
          estrategia: red.estrategia,
          columnas: red.lineas,
          resultados: jornada.resultados!,
          escrutinio: jornada.escrutinio ?? const [],
          balanceDeclarado: balanceDeclarado,
        ),
      );
    }
    _auditoriaCruzada = results;
  }

  bool existsJornada(String temporada, int numeroJornada) {
    final targetId = '${temporada.trim()}_J$numeroJornada';
    return _jornadas.any((j) => j.idUnico == targetId);
  }

  /// Acción 1: Sella el alta de jornada (`jornada_validada`).
  Future<JornadaModel> confirmarAltaJornada(JornadaModel jornada) async {
    if (existsJornada(jornada.temporada, jornada.numeroJornada)) {
      throw StateError(
        'Ya existe la ${jornada.etiquetaCorta} en el repositorio. '
        'Si necesitas corregirla tras sellar, utiliza "Borrar jornada".',
      );
    }
    final saved = await _storage.saveAltaJornada(jornada);
    await reloadJornadas(selectIdUnico: saved.idUnico);
    return saved;
  }

  /// Acción 2: Sella el informe técnico `.md` y archivos `.txt` (`prediccion_validada`).
  Future<JornadaModel> confirmarPrediccionYReducciones({
    required JornadaModel jornada,
    required String prediccionMarkdown,
    required List<ReduccionArchivoInput> reducciones,
  }) async {
    if (jornada.estado != JornadaEstado.jornadaValidada) {
      throw StateError(
        'La ${jornada.etiquetaCorta} ya tiene la predicción sellada o está cerrada. '
        'No se permiten nuevas subidas sobre esta fase.',
      );
    }
    final updated = await _storage.savePrediccionYReducciones(
      jornada: jornada,
      prediccionMarkdown: prediccionMarkdown,
      reducciones: reducciones,
    );
    await reloadJornadas(selectIdUnico: updated.idUnico);
    return updated;
  }

  /// Acción 3: Sella resultados reales, escrutinio e informe post-jornada (`jornada_cerrada`).
  Future<JornadaModel> confirmarCierreResultados({
    required JornadaModel jornada,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    required BalanceJornada? balance,
    required String resultadosMarkdown,
  }) async {
    if (jornada.estado != JornadaEstado.prediccionValidada) {
      throw StateError(
        'Para cerrar la ${jornada.etiquetaCorta} debe estar en estado "Predicción sellada".',
      );
    }
    final closed = await _storage.saveCierreJornada(
      jornada: jornada,
      resultados: resultados,
      escrutinio: escrutinio,
      balance: balance,
      resultadosMarkdown: resultadosMarkdown,
    );
    await reloadJornadas(selectIdUnico: closed.idUnico);
    return closed;
  }

  /// Borra una jornada completa junto con todos sus archivos en las 4 carpetas.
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

  /// Carga la Jornada 31 (2026-27) completa desde `test/fixtures/j31_2026_27/`
  /// recorriendo los 3 estados reales del repositorio para demostración o pruebas.
  Future<JornadaModel> cargarEjemploJornada31() async {
    const base = 'test/fixtures/j31_2026_27';
    final altaRaw = await rootBundle.loadString('$base/J31_2026-27_alta.json');
    final predMd =
        await rootBundle.loadString('$base/J31_2026-27_prediccion.md');
    final txt5S = await rootBundle
        .loadString('$base/J31_2026-27_reduccion_Standar-5S.txt');
    final txt6S = await rootBundle
        .loadString('$base/J31_2026-27_reduccion_Standar-6S.txt');
    final txtAlt = await rootBundle
        .loadString('$base/J31_2026-27_reduccion_Alternativa.txt');
    final cierreRaw =
        await rootBundle.loadString('$base/J31_2026-27_resultados.json');
    final cierreMd =
        await rootBundle.loadString('$base/J31_2026-27_resultados.md');

    final altaParsed = _parser.parseAltaJornadaJson(altaRaw);
    if (!altaParsed.isValid) {
      throw StateError(altaParsed.errors.join(' '));
    }

    // Si ya existe J31 (2026-27), la reemplazamos limpiamente para la demo.
    if (existsJornada(
      altaParsed.jornada!.temporada,
      altaParsed.jornada!.numeroJornada,
    )) {
      final existing = _jornadas.firstWhere(
        (j) => j.idUnico == altaParsed.jornada!.idUnico,
      );
      await _storage.deleteJornadaComplete(existing);
    }

    final jAlta = await _storage.saveAltaJornada(altaParsed.jornada!);

    final red5S = _parser.validateReduccionTxt(
      fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
      content: txt5S,
    );
    final red6S = _parser.validateReduccionTxt(
      fileName: 'J31_2026-27_reduccion_Standar-6S.txt',
      content: txt6S,
    );
    final redAlt = _parser.validateReduccionTxt(
      fileName: 'J31_2026-27_reduccion_Alternativa.txt',
      content: txtAlt,
    );

    final jPred = await _storage.savePrediccionYReducciones(
      jornada: jAlta,
      prediccionMarkdown: predMd,
      reducciones: [
        ReduccionArchivoInput(
          estrategia: EstrategiasJobs.standar5S,
          lineas: red5S.lineasValidas,
        ),
        ReduccionArchivoInput(
          estrategia: EstrategiasJobs.standar6S,
          lineas: red6S.lineasValidas,
        ),
        ReduccionArchivoInput(
          estrategia: EstrategiasJobs.alternativa,
          lineas: redAlt.lineasValidas,
        ),
      ],
    );

    final cierreParsed = _parser.parseCierreResultadosJson(
      cierreRaw,
      jornadaObjetivo: jPred,
    );
    if (!cierreParsed.isValid) {
      throw StateError(cierreParsed.errors.join(' '));
    }

    final jClosed = await _storage.saveCierreJornada(
      jornada: jPred,
      resultados: cierreParsed.resultados,
      escrutinio: cierreParsed.escrutinio,
      balance: cierreParsed.balance,
      resultadosMarkdown: cierreMd,
    );

    await reloadJornadas(selectIdUnico: jClosed.idUnico);
    return jClosed;
  }
}

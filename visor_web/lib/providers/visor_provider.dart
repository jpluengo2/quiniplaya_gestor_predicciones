import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/jornada_model.dart';
import '../services/web_repository_service.dart';

/// Proveedor global de estado del «Visualizador Web de la Quiniela en Curso».
/// Gestiona únicamente el modo oscuro persistente y la carga automática por fases
/// de la única jornada activa en el repositorio web.
class VisorProvider extends ChangeNotifier {
  static const String _darkModePrefKey = 'quiniplaya_visor_dark_mode';

  final WebRepositoryService _repository;

  ThemeMode _themeMode = ThemeMode.light;
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;

  JornadaModel? _jornada;
  String? _prediccionMarkdown;
  String? _auditoriaMarkdown;
  DateTime? _lastCheckedAt;

  VisorProvider({
    WebRepositoryService? repositoryService,
    bool autoInitialize = true,
  }) : _repository = repositoryService ?? WebRepositoryService() {
    if (autoInitialize) {
      initialize();
    } else {
      _isLoading = false;
    }
  }

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  String? get errorMessage => _errorMessage;

  JornadaModel? get jornada => _jornada;
  String? get prediccionMarkdown => _prediccionMarkdown;
  String? get auditoriaMarkdown => _auditoriaMarkdown;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  bool get tieneJornada => _jornada != null;

  bool get tienePrediccionDisponible =>
      _jornada != null &&
      _prediccionMarkdown != null &&
      _prediccionMarkdown!.trim().isNotEmpty;

  bool get tieneAuditoriaDisponible =>
      _jornada != null &&
      _jornada!.tieneResultados &&
      _auditoriaMarkdown != null &&
      _auditoriaMarkdown!.trim().isNotEmpty;

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool(_darkModePrefKey) ?? false;
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      // Si el navegador restringe localStorage, continúa con modo claro.
    }

    await _loadFromRepository();
    _isLoading = false;
    notifyListeners();
  }

  /// Re-escanea el repositorio del servidor sin recargar la página completa.
  Future<void> refreshRepository() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    _errorMessage = null;
    notifyListeners();

    await _loadFromRepository();
    _isRefreshing = false;
    notifyListeners();
  }

  Future<void> _loadFromRepository() async {
    try {
      final result = await _repository.loadActiveJornada();
      _jornada = result.jornada;
      _prediccionMarkdown = result.prediccionMarkdown;
      _auditoriaMarkdown = result.auditoriaMarkdown;
      _lastCheckedAt = result.checkedAt;
      _errorMessage = null;
    } catch (e) {
      _errorMessage =
          'No se pudo comprobar el repositorio de la jornada en curso: $e';
    }
  }

  Future<void> toggleDarkMode(bool enabled) async {
    _themeMode = enabled ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_darkModePrefKey, enabled);
    } catch (_) {
      // Ignora restricciones de almacenamiento privado del navegador.
    }
  }
}

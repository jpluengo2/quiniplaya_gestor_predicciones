import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Proveedor global de estado de «La Quiniplaya».
/// En Fase 1 gestiona el tema claro/oscuro persistente y los ajustes base;
/// en Fase 2 se ampliará con jornadas, estados y persistencia en 4 carpetas.
class QuiniplayaProvider extends ChangeNotifier {
  static const String _darkModePrefKey = 'quiniplaya_dark_mode';
  static const String _temporadaPrefKey = 'quiniplaya_temporada_activa';
  static const String defaultTemporada = '2026-27';

  ThemeMode _themeMode = ThemeMode.light;
  String _temporadaActiva = defaultTemporada;

  QuiniplayaProvider() {
    _loadPreferences();
  }

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get temporadaActiva => _temporadaActiva;

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool(_darkModePrefKey) ?? false;
    final savedTemporada = prefs.getString(_temporadaPrefKey);

    _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    if (savedTemporada != null && savedTemporada.trim().isNotEmpty) {
      _temporadaActiva = savedTemporada.trim();
    }
    notifyListeners();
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
}

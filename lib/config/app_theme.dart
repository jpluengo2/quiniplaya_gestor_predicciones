import 'package:flutter/material.dart';

/// Paleta de identidad de «La Quiniplaya» en modo claro y oscuro.
class AppTheme {
  static const Color seedColor = Color(0xFF15803D);

  // Colores diferenciados para las 4 cabeceras de panel
  static const Color panelJornadasColor = Color(0xFFCA8A04); // Gama amarilla
  static const Color panelBoletoColor = Color(0xFF1D4ED8); // Azul técnico
  static const Color panelPrediccionColor = Color(0xFF0F766E); // Esmeralda
  static const Color panelPostJornadaColor = Color(0xFF9A3412); // Terracota

  // Fondos específicos por panel
  static const Color panelJornadasBgLight = Color(0xFFFFFBEB);
  static const Color panelJornadasBgDark = Color(0xFF1B1911);
  static const Color panelBoletoBgLight = Color(0xFFEFF6FF); // Azul suave
  static const Color panelBoletoBgDark = Color(0xFF111927);
  static const Color panelPrediccionBgLight = Colors.white; // Fondo blanco puro
  static const Color panelPrediccionBgDark = Color(0xFF181A1B);

  // Colores semánticos del boleto estilo SELAE
  static const Color quinielaCoral = Color(0xFFE27D7D);
  static const Color quinielaCoralLine = Color(0xFFD9534F);
  static const Color quinielaNavy = Color(0xFF1E3A8A);
  static const Color aciertoLight = Color(0xFFDCFCE7);
  static const Color aciertoDark = Color(0xFF14532D);
  static const Color falloLight = Color(0xFFFEE2E2);
  static const Color falloDark = Color(0xFF7F1D1D);
  static const Color valorEsperadoLight = Color(0xFFFEF3C7);
  static const Color valorEsperadoDark = Color(0xFF78350F);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFFF4F7F5),
      scrollbarTheme: _scrollbarTheme(colorScheme),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.dark,
    );

    final baseTheme = ThemeData.dark(useMaterial3: true);

    return baseTheme.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF111412),
      scrollbarTheme: _scrollbarTheme(colorScheme),
    );
  }

  static ScrollbarThemeData _scrollbarTheme(ColorScheme scheme) {
    return ScrollbarThemeData(
      thumbVisibility: WidgetStateProperty.all(true),
      trackVisibility: WidgetStateProperty.all(true),
      thumbColor: WidgetStateProperty.all(
        scheme.onSurface.withValues(alpha: 0.30),
      ),
      trackColor: WidgetStateProperty.all(
        scheme.onSurface.withValues(alpha: 0.06),
      ),
      thickness: WidgetStateProperty.all(8),
      radius: const Radius.circular(8),
      interactive: true,
    );
  }
}

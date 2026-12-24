import 'dart:typed_data';

/// Implementación de respaldo para entornos de prueba VM (no navegador).
Future<void> triggerBrowserPdfDownload({
  required Uint8List bytes,
  required String fileName,
}) async {
  // No-op en pruebas unitarias fuera de navegador.
}

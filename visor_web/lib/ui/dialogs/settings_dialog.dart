import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/visor_provider.dart';

/// Diálogo de Ajustes del Visualizador Web:
/// - Selector de Modo oscuro (persistente en navegador)
/// - Información de la aplicación
/// (Sin repositorio ni temporada, según especificación 11º).
class SettingsDialog extends StatelessWidget {
  const SettingsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VisorProvider>();

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.settings_outlined),
          SizedBox(width: 10),
          Text('Ajustes'),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Modo oscuro',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Tema global persistente para todos los paneles',
              ),
              secondary: Icon(
                provider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
              ),
              value: provider.isDarkMode,
              onChanged: provider.toggleDarkMode,
            ),
            const Divider(),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.info_outline),
              title: Text('La Quiniplaya: Visualizador Web'),
              subtitle: Text(
                'Quiniela en curso para socios · Flutter Web · Versión 1.0.0',
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

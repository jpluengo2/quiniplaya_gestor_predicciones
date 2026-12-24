import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/quiniplaya_provider.dart';

/// Diálogo de Ajustes globales:
/// - Modo oscuro global persistente
/// - Temporada activa (`2026-27` por defecto)
/// - Ruta del repositorio local de las 4 carpetas (editable y restablecible)
/// - Botón auxiliar para cargar la Jornada 31 (2026-27) de ejemplo
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late final TextEditingController _temporadaCtrl;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _temporadaCtrl = TextEditingController(
      text: context.read<QuiniplayaProvider>().temporadaActiva,
    );
  }

  @override
  void dispose() {
    _temporadaCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectRepoFolder() async {
    final selectedDir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Seleccionar carpeta raíz del repositorio La Quiniplaya',
    );
    if (selectedDir == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await context.read<QuiniplayaProvider>().setRepoRootPath(selectedDir);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _cargarEjemploJ31() async {
    setState(() => _isBusy = true);
    try {
      final j = await context.read<QuiniplayaProvider>().cargarEjemploJornada31();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Jornada de ejemplo ${j.etiquetaCorta} cargada en las 4 carpetas del repositorio.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar ejemplo J31: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuiniplayaProvider>();
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.settings_outlined),
          SizedBox(width: 10),
          Text('Ajustes'),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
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
                  'Tema global persistente para todos los paneles y diálogos',
                ),
                secondary: Icon(
                  provider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                ),
                value: provider.isDarkMode,
                onChanged: provider.toggleDarkMode,
              ),
              const Divider(),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _temporadaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Temporada activa (renombrado automático)',
                        hintText: '2026-27',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _isBusy
                        ? null
                        : () async {
                            await provider
                                .setTemporadaActiva(_temporadaCtrl.text);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Temporada activa guardada: ${provider.temporadaActiva}',
                                ),
                              ),
                            );
                          },
                    child: const Text('Aplicar'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 6),
              Text(
                'Repositorio local (4 carpetas)',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: SelectableText(
                  provider.repoRootPath,
                  style: const TextStyle(
                    fontFamily: 'Consolas',
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isBusy ? null : _selectRepoFolder,
                    icon: const Icon(Icons.drive_folder_upload_outlined, size: 17),
                    label: const Text('Cambiar carpeta...'),
                  ),
                  TextButton.icon(
                    onPressed: _isBusy
                        ? null
                        : () => provider.openFolderInExplorer(),
                    icon: const Icon(Icons.folder_open_outlined, size: 17),
                    label: const Text('Abrir en Explorador'),
                  ),
                  TextButton(
                    onPressed: _isBusy
                        ? null
                        : () => provider.resetRepoRootPath(),
                    child: const Text('Restablecer por defecto'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.auto_fix_high_outlined),
                title: const Text('Cargar Jornada 31 (2026-27) de ejemplo'),
                subtitle: const Text(
                  'Copia los fixtures reales completos (JSON, informes y 3 reducciones) en el repositorio activo.',
                ),
                trailing: FilledButton.tonal(
                  onPressed: _isBusy ? null : _cargarEjemploJ31,
                  child: const Text('Cargar J31'),
                ),
              ),
              const Divider(),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.info_outline),
                title: Text('La Quiniplaya: Gestor de Predicciones'),
                subtitle: Text('Windows Desktop (x64) · Versión 1.0.0'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

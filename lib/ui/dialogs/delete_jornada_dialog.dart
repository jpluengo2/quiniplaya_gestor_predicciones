import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';

/// Diálogo de confirmación explícita para borrar una jornada completa
/// y limpiar todos sus archivos asociados en las 4 carpetas del repositorio.
class DeleteJornadaDialog extends StatefulWidget {
  final JornadaModel jornada;

  const DeleteJornadaDialog({super.key, required this.jornada});

  @override
  State<DeleteJornadaDialog> createState() => _DeleteJornadaDialogState();
}

class _DeleteJornadaDialogState extends State<DeleteJornadaDialog> {
  List<File> _filesToDelete = [];
  bool _isLoading = true;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    final files = await context
        .read<QuiniplayaProvider>()
        .storage
        .listJornadaFiles(widget.jornada);
    if (!mounted) return;
    setState(() {
      _filesToDelete = files;
      _isLoading = false;
    });
  }

  Future<void> _confirmDelete() async {
    setState(() => _isDeleting = true);
    try {
      final deleted = await context
          .read<QuiniplayaProvider>()
          .borrarJornadaCompleta(widget.jornada);
      if (!mounted) return;
      Navigator.of(context).pop(deleted);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo borrar la jornada: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rootPath = context.read<QuiniplayaProvider>().repoRootPath;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Borrar ${widget.jornada.etiquetaCorta}'),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Esta acción eliminará permanentemente la jornada seleccionada y todos sus archivos asociados en las 4 carpetas locales:',
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_filesToDelete.isEmpty)
              const Text('No se encontraron archivos en disco para esta jornada.')
            else
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer
                      .withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.error.withValues(alpha: 0.5),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final f in _filesToDelete)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '• ${p.relative(f.path, from: rootPath)}',
                            style: const TextStyle(
                              fontFamily: 'Consolas',
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _isDeleting ? null : _confirmDelete,
          icon: _isDeleting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_outline, size: 18),
          label: const Text('Sí, borrar jornada completa'),
        ),
      ],
    );
  }
}

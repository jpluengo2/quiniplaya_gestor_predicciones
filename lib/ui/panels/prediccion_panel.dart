import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/local_storage_service.dart';
import '../widgets/markdown_report_viewer.dart';

/// Panel 3: Informe técnico de Predicción e Inferencia (Markdown GFM sobre fondo blanco)
/// más bandeja inferior de archivos `.txt` de reducción (`03_reducciones/` + `04_oficial/`).
class PrediccionPanel extends StatelessWidget {
  const PrediccionPanel({super.key});

  void _showReduccionViewer(
    BuildContext context,
    ReduccionArchivoInfo reduccion,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _ReduccionViewerDialog(reduccion: reduccion),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jornada = context.select<QuiniplayaProvider, JornadaModel?>(
      (p) => p.selectedJornada,
    );
    final isDetailLoading = context.select<QuiniplayaProvider, bool>(
      (p) => p.isDetailLoading,
    );
    final markdown = context.select<QuiniplayaProvider, String?>(
      (p) => p.prediccionMarkdown,
    );
    final reducciones =
        context.select<QuiniplayaProvider, List<ReduccionArchivoInfo>>(
      (p) => p.reduccionesActuales,
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (jornada == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Selecciona una jornada para consultar su informe de predicción.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (isDetailLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (markdown == null || markdown.trim().isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.analytics_outlined,
                size: 44,
                color: AppTheme.panelPrediccionColor.withValues(alpha: 0.7),
              ),
              const SizedBox(height: 12),
              Text(
                'Informe de predicción pendiente',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Carga la Fase 1 (JSON, informe Markdown y reducciones .txt) desde el menú superior «Operaciones».',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: MarkdownReportViewer(
            key: ValueKey('pred_md_${jornada.idUnico}'),
            data: markdown,
          ),
        ),
        const Divider(height: 1),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color:
              theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(Icons.description_outlined, size: 16),
                  Text(
                    'Reducciones adjuntas (${reducciones.length})',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => context
                        .read<QuiniplayaProvider>()
                        .openFolderInExplorer(
                          LocalStorageService.dirReducciones,
                        ),
                    icon: const Icon(Icons.folder_open_outlined, size: 15),
                    label: const Text('03_reducciones'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  if (jornada.tieneOficial)
                    TextButton.icon(
                      onPressed: () => context
                          .read<QuiniplayaProvider>()
                          .openFolderInExplorer(
                            LocalStorageService.dirOficial,
                          ),
                      icon: const Icon(Icons.verified_outlined, size: 15),
                      label: const Text('04_oficial'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
              if (reducciones.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Sin archivos .txt de reducción asociados en esta jornada.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final red in reducciones)
                      ActionChip(
                        backgroundColor: red.esOficial
                            ? (isDark
                                ? const Color(0xFF0C4A6E)
                                : const Color(0xFFE0F2FE))
                            : null,
                        side: red.esOficial
                            ? BorderSide(
                                color: isDark
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFF0284C7),
                              )
                            : null,
                        avatar: Icon(
                          red.esOficial
                              ? Icons.verified_outlined
                              : (red.estaVacio
                                  ? Icons.warning_amber_outlined
                                  : Icons.table_rows_outlined),
                          size: 16,
                          color: red.esOficial
                              ? (isDark
                                  ? const Color(0xFF7DD3FC)
                                  : const Color(0xFF0369A1))
                              : null,
                        ),
                        label: Text(
                          '${red.estrategia} (${red.numeroApuestas} ap.)',
                          style: red.esOficial
                              ? TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFFE0F2FE)
                                      : const Color(0xFF0369A1),
                                )
                              : null,
                        ),
                        tooltip: 'Ver columnas de ${red.nombreArchivo}',
                        onPressed: () => _showReduccionViewer(context, red),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReduccionViewerDialog extends StatefulWidget {
  final ReduccionArchivoInfo reduccion;

  const _ReduccionViewerDialog({required this.reduccion});

  @override
  State<_ReduccionViewerDialog> createState() => _ReduccionViewerDialogState();
}

class _ReduccionViewerDialogState extends State<_ReduccionViewerDialog> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final red = widget.reduccion;
    final theme = Theme.of(context);
    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            red.esOficial ? Icons.verified_outlined : Icons.table_rows_outlined,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reducción: ${red.estrategia}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${red.nombreArchivo} · ${red.numeroApuestas} apuestas · ${euroFmt.format(red.costeEstimadoEuros)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        height: 440,
        child: red.estaVacio
            ? const Center(
                child: Text(
                  'Este archivo de reducción está vacío (0 líneas).',
                ),
              )
            : Scrollbar(
                controller: _scrollController,
                thumbVisibility: true,
                child: ListView.separated(
                  controller: _scrollController,
                  itemCount: red.lineas.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final col = red.lineas[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            child: Text(
                              '#${(index + 1).toString().padLeft(3, '0')}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: SelectableText(
                              col.split('').join(' '),
                              style: const TextStyle(
                                fontFamily: 'Consolas',
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () {
            context.read<QuiniplayaProvider>().openFileInSystem(red.rutaArchivo);
          },
          icon: const Icon(Icons.open_in_new, size: 17),
          label: const Text('Abrir en Windows'),
        ),
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(text: red.lineas.join('\n')),
            );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Columnas copiadas al portapapeles.'),
              ),
            );
          },
          icon: const Icon(Icons.copy, size: 17),
          label: const Text('Copiar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

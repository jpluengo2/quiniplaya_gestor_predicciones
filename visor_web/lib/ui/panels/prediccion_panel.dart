import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/visor_provider.dart';
import '../widgets/markdown_report_viewer.dart';

/// Panel 2 (Web): Informe técnico de Predicción e Inferencia (Markdown GFM sobre fondo blanco).
/// Suprime por completo el subpanel de reducciones `.txt` del Gestor Desktop.
class PrediccionPanel extends StatelessWidget {
  const PrediccionPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final jornada = context.select<VisorProvider, JornadaModel?>(
      (p) => p.jornada,
    );
    final markdown = context.select<VisorProvider, String?>(
      (p) => p.prediccionMarkdown,
    );
    final theme = Theme.of(context);

    if (jornada == null) {
      return const SizedBox.shrink();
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
                'El análisis técnico y las estrategias de la Jornada ${jornada.numeroJornada} se publicarán próximamente.',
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

    return MarkdownReportViewer(
      key: ValueKey('pred_md_${jornada.idUnico}'),
      data: markdown,
    );
  }
}

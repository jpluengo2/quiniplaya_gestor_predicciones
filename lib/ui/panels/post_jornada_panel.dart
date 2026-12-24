import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/import_parser_service.dart';
import '../widgets/markdown_report_viewer.dart';

/// Panel 4: Auditoría Post-Jornada (Markdown GFM), resumen económico ROI
/// y auditoría local cruzada opcional de los archivos `.txt` frente al resultado real.
class PostJornadaPanel extends StatelessWidget {
  final VoidCallback onImportarResultados;

  const PostJornadaPanel({
    super.key,
    required this.onImportarResultados,
  });

  @override
  Widget build(BuildContext context) {
    final jornada = context.select<QuiniplayaProvider, JornadaModel?>(
      (p) => p.selectedJornada,
    );
    final isDetailLoading = context.select<QuiniplayaProvider, bool>(
      (p) => p.isDetailLoading,
    );
    final markdown = context.select<QuiniplayaProvider, String?>(
      (p) => p.resultadosMarkdown,
    );
    final auditoriaCruzada =
        context.select<QuiniplayaProvider, List<AuditoriaCruzadaResultado>>(
      (p) => p.auditoriaCruzada,
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (jornada == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Selecciona una jornada para ver su auditoría post-jornada.',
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

    if (jornada.estado != JornadaEstado.jornadaCerrada) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.fact_check_outlined,
                size: 44,
                color: AppTheme.panelPostJornadaColor.withValues(alpha: 0.7),
              ),
              const SizedBox(height: 12),
              Text(
                'Jornada aún abierta',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                jornada.estado == JornadaEstado.jornadaValidada
                    ? 'Primero debes completar la carga del informe de predicción (Acción 2).'
                    : 'Cuando finalicen los partidos y se publique el escrutinio SELAE, importa el JSON de resultados y el informe de auditoría. Mientras tanto puedes minimizar este panel.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              if (jornada.estado == JornadaEstado.prediccionValidada) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onImportarResultados,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('3. Importar resultados y post-jornada'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );

    return Column(
      children: [
        if (jornada.balance != null)
          _buildBalanceHeader(context, jornada.balance!, euroFmt, isDark),
        if (auditoriaCruzada.isNotEmpty)
          _buildCrossAuditExpansion(context, auditoriaCruzada, euroFmt, isDark),
        const Divider(height: 1),
        Expanded(
          child: (markdown == null || markdown.trim().isEmpty)
              ? const Center(
                  child: Text('No se encontró el archivo Markdown de auditoría.'),
                )
              : MarkdownReportViewer(
                  key: ValueKey('post_md_${jornada.idUnico}'),
                  data: markdown,
                ),
        ),
      ],
    );
  }

  Widget _buildBalanceHeader(
    BuildContext context,
    BalanceJornada balance,
    NumberFormat euroFmt,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final g = balance.global;
    final positive = g.beneficioEuros >= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _MetricPill(
            label: 'Inversión',
            value: euroFmt.format(g.inversionEuros),
          ),
          _MetricPill(
            label: 'Premios',
            value: euroFmt.format(g.premiosEuros),
          ),
          _MetricPill(
            label: 'Beneficio',
            value: euroFmt.format(g.beneficioEuros),
            valueColor: positive
                ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
                : (isDark ? Colors.red.shade300 : Colors.red.shade800),
          ),
          _MetricPill(
            label: 'ROI Global',
            value: '${g.roiPorcentaje >= 0 ? '+' : ''}${g.roiPorcentaje.toStringAsFixed(2)}%',
            valueColor: positive
                ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
                : (isDark ? Colors.red.shade300 : Colors.red.shade800),
          ),
        ],
      ),
    );
  }

  Widget _buildCrossAuditExpansion(
    BuildContext context,
    List<AuditoriaCruzadaResultado> resultados,
    NumberFormat euroFmt,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final allMatch = resultados.every((r) => r.coincideConJson);

    return ExpansionTile(
      dense: true,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      leading: Icon(
        allMatch ? Icons.verified_outlined : Icons.warning_amber_rounded,
        size: 18,
        color: allMatch
            ? (isDark ? Colors.green.shade300 : Colors.green.shade700)
            : Colors.amber.shade700,
      ),
      title: Text(
        'Auditoría cruzada local (.txt vs. resultados)',
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        allMatch
            ? 'Verificación independiente coincidente con el balance JSON'
            : 'Revisar diferencias detectadas respecto al balance JSON',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      children: [
        for (final item in resultados)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.estrategia} (${item.totalApuestas} cols.)',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      euroFmt.format(item.premiosCalculados),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '14: ${item.aciertosPorCategoria[14] ?? 0} · '
                  '13: ${item.aciertosPorCategoria[13] ?? 0} · '
                  '12: ${item.aciertosPorCategoria[12] ?? 0} · '
                  '11: ${item.aciertosPorCategoria[11] ?? 0} · '
                  '10: ${item.aciertosPorCategoria[10] ?? 0}'
                  '${item.premiosDeclaradosJson != null ? '  |  JSON: ${euroFmt.format(item.premiosDeclaradosJson!)}' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _MetricPill({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

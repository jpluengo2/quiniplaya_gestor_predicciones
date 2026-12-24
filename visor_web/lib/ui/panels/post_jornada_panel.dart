import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/visor_provider.dart';
import '../widgets/custom_pre_builder.dart';
import '../widgets/quiniela_boleto_grid.dart';

/// Panel 3 (Web): Auditoría Post-Jornada.
/// - Línea superior de datos económicos (Inversión, Premios, Beneficio, ROI Global).
/// - Sección 1 («Validación de Estrategias frente al Resultado Real») con
///   `QuinielaBoletoGrid` + columna independiente de Goles / Marcador.
/// - Resto del informe Markdown de auditoría (sin auditoría cruzada de `.txt`).
class PostJornadaPanel extends StatefulWidget {
  const PostJornadaPanel({super.key});

  @override
  State<PostJornadaPanel> createState() => _PostJornadaPanelState();
}

class _PostJornadaPanelState extends State<PostJornadaPanel> {
  final ScrollController _verticalController = ScrollController();
  final ScrollController _boletoHorizontalController = ScrollController();

  @override
  void dispose() {
    _verticalController.dispose();
    _boletoHorizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jornada = context.select<VisorProvider, JornadaModel?>(
      (p) => p.jornada,
    );
    final markdown = context.select<VisorProvider, String?>(
      (p) => p.auditoriaMarkdown,
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (jornada == null) {
      return const SizedBox.shrink();
    }

    if (!jornada.tieneResultados) {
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
                'Auditoría post-jornada pendiente',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Los resultados oficiales, el balance económico y la auditoría de la Jornada ${jornada.numeroJornada} estarán disponibles al cierre de la jornada.',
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

    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );
    final marcadores =
        QuinielaBoletoGrid.extractMarcadoresFromAuditoriaMd(markdown);
    final remainingMarkdown = (markdown != null && markdown.trim().isNotEmpty)
        ? QuinielaBoletoGrid.stripSection1FromAuditoriaMd(markdown)
        : '';

    final bodyColor = isDark ? Colors.grey.shade200 : Colors.black87;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Column(
      children: [
        if (jornada.balance != null)
          _buildBalanceHeader(context, jornada.balance!, euroFmt, isDark),
        const Divider(height: 1),
        Expanded(
          child: Scrollbar(
            controller: _verticalController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _verticalController,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. Validación de Estrategias frente al Resultado Real',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Scrollbar(
                    controller: _boletoHorizontalController,
                    thumbVisibility: true,
                    notificationPredicate: (n) => n.depth == 0,
                    child: SingleChildScrollView(
                      controller: _boletoHorizontalController,
                      scrollDirection: Axis.horizontal,
                      child: QuinielaBoletoGrid(
                        jornada: jornada,
                        showHorario: false,
                        showPorcentajes: false,
                        marcadoresPorOrden: marcadores,
                      ),
                    ),
                  ),
                  if (remainingMarkdown.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    MarkdownBody(
                      data: remainingMarkdown,
                      selectable: true,
                      extensionSet: md.ExtensionSet.gitHubFlavored,
                      builders: {
                        'pre': CustomPreBuilder(theme.brightness),
                      },
                      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                        p: TextStyle(height: 1.5, fontSize: 14, color: bodyColor),
                        listBullet: TextStyle(fontSize: 14, color: bodyColor),
                        h1: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                        h2: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                        h3: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                        strong: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                        tableHead: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: titleColor,
                        ),
                        tableBody: TextStyle(fontSize: 12.5, color: bodyColor),
                        tableBorder: TableBorder.all(
                          color: theme.colorScheme.outlineVariant,
                          width: 0.8,
                        ),
                        tableCellsPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        tableColumnWidth: const IntrinsicColumnWidth(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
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
            value:
                '${g.roiPorcentaje >= 0 ? '+' : ''}${g.roiPorcentaje.toStringAsFixed(2)}%',
            valueColor: positive
                ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
                : (isDark ? Colors.red.shade300 : Colors.red.shade800),
          ),
        ],
      ),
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

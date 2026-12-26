import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/auditoria_txt_service.dart';
import '../widgets/custom_pre_builder.dart';
import '../widgets/quiniela_boleto_grid.dart';

/// Panel 4: Auditoría Post-Jornada (5 Estrategias).
/// - Franja superior económica específica de la apuesta sellada «Oficial» (Inversión, Premios, Beneficio, ROI Oficial).
/// - Sección desplegable de Auditoría Cruzada Local (.txt vs. resultados) para las 4 estrategias reducidas (3 teóricas + Oficial).
/// - Sección 1 («Validación de las 5 Estrategias frente al Resultado Real») con `QuinielaBoletoGrid` + columna de goles.
/// - Resto del informe Markdown de auditoría debajo.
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
                jornada.estado == JornadaEstado.fase1Prediccion
                    ? 'Primero debes sellar la apuesta definitiva «Oficial» (Fase 2) desde el menú Operaciones.'
                    : 'Cuando se publiquen los resultados oficiales y el escrutinio SELAE, importa la Fase 3 desde el menú Operaciones. Mientras tanto puedes minimizar este panel.',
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
    final balanceOficial = jornada.balanceOficial;

    return Column(
      children: [
        if (balanceOficial != null)
          _buildBalanceHeader(context, balanceOficial, euroFmt, isDark),
        if (auditoriaCruzada.isNotEmpty)
          _buildCrossAuditExpansion(context, auditoriaCruzada, euroFmt, isDark),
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
                    '1. Validación de las 5 Estrategias frente al Resultado Real',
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
    BalanceEconomico oficial,
    NumberFormat euroFmt,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final positive = oficial.beneficioEuros >= 0;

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
            label: 'Inversión Oficial',
            value: euroFmt.format(oficial.inversionEuros),
          ),
          _MetricPill(
            label: 'Premios Oficial',
            value: euroFmt.format(oficial.premiosEuros),
          ),
          _MetricPill(
            label: 'Beneficio Oficial',
            value: euroFmt.format(oficial.beneficioEuros),
            valueColor: positive
                ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
                : (isDark ? Colors.red.shade300 : Colors.red.shade800),
          ),
          _MetricPill(
            label: 'ROI Oficial',
            value:
                '${oficial.roiPorcentaje >= 0 ? '+' : ''}${oficial.roiPorcentaje.toStringAsFixed(2)}%',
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
        'Auditoría cruzada local (.txt vs. resultados · ${resultados.length} estrategias)',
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
              color: item.esOficial
                  ? (isDark
                      ? const Color(0xFF0C2D48)
                      : const Color(0xFFE0F2FE))
                  : theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: item.esOficial
                    ? (isDark
                        ? const Color(0xFF38BDF8)
                        : const Color(0xFF0284C7))
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
                width: item.esOficial ? 1.2 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (item.esOficial) ...[
                      Icon(
                        Icons.verified_outlined,
                        size: 15,
                        color: isDark
                            ? const Color(0xFF7DD3FC)
                            : const Color(0xFF0369A1),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        '${item.estrategia} (${item.totalApuestas} cols.)',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: item.esOficial
                              ? (isDark
                                  ? const Color(0xFFE0F2FE)
                                  : const Color(0xFF0369A1))
                              : null,
                        ),
                      ),
                    ),
                    Text(
                      'ROI ${item.roiCalculado >= 0 ? '+' : ''}${item.roiCalculado.toStringAsFixed(2)}%',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: item.roiCalculado >= 0
                            ? (isDark
                                ? Colors.green.shade300
                                : Colors.green.shade800)
                            : (isDark
                                ? Colors.red.shade300
                                : Colors.red.shade800),
                      ),
                    ),
                    const SizedBox(width: 10),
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
                  '  |  Inv: ${euroFmt.format(item.inversionCalculada)}'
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

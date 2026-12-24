import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import 'custom_pre_builder.dart';

/// Visor Markdown nativo con soporte completo GFM (tablas, listas, bloques),
/// contraste claro/oscuro y liberación controlada de `ScrollController`.
class MarkdownReportViewer extends StatefulWidget {
  final String data;
  final EdgeInsets padding;

  const MarkdownReportViewer({
    super.key,
    required this.data,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  State<MarkdownReportViewer> createState() => _MarkdownReportViewerState();
}

class _MarkdownReportViewerState extends State<MarkdownReportViewer> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bodyColor = isDark ? Colors.grey.shade200 : Colors.black87;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: Markdown(
        controller: _scrollController,
        data: widget.data,
        selectable: true,
        extensionSet: md.ExtensionSet.gitHubFlavored,
        padding: widget.padding,
        builders: {
          'pre': CustomPreBuilder(theme.brightness),
        },
        styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
          p: TextStyle(height: 1.5, fontSize: 14, color: bodyColor),
          listBullet: TextStyle(fontSize: 14, color: bodyColor),
          h1: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: titleColor,
          ),
          h2: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
          h3: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: titleColor,
          ),
          strong: TextStyle(fontWeight: FontWeight.w700, color: titleColor),
          horizontalRuleDecoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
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
          code: TextStyle(
            backgroundColor:
                isDark ? const Color(0xFF262D29) : Colors.grey.shade200,
            color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF14532D),
            fontFamily: 'monospace',
            fontSize: 12.5,
          ),
          blockquoteDecoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
            border: Border(
              left: BorderSide(color: theme.colorScheme.primary, width: 4),
            ),
          ),
        ),
      ),
    );
  }
}

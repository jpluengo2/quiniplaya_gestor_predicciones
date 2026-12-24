import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

/// Renderizador de bloques `<pre>` heredado y adaptado de `curso_web_flutter`
/// para destacar bloques JSON/texto técnico y notas informativas en informes JOBS.
class CustomPreBuilder extends MarkdownElementBuilder {
  final Brightness brightness;

  CustomPreBuilder(this.brightness);

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    var codeText = element.textContent;
    if (codeText.endsWith('\n')) {
      codeText = codeText.substring(0, codeText.length - 1);
    }

    var isStructuredCode = false;
    if (element.children != null && element.children!.isNotEmpty) {
      final child = element.children!.first;
      if (child is md.Element) {
        final cls = child.attributes['class'] ?? '';
        if (cls.contains('language-json') ||
            cls.contains('language-text') ||
            cls.contains('language-dart')) {
          isStructuredCode = true;
        }
      }
    }

    final isDark = brightness == Brightness.dark;

    if (isStructuredCode) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C201E) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark ? const Color(0xFF333B36) : Colors.grey.shade300,
          ),
        ),
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SelectableText(
            codeText,
            style: TextStyle(
              color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF14532D),
              fontFamily: 'Consolas',
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF2E260A)
            : Colors.amber.withValues(alpha: 0.14),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        border: Border(
          left: BorderSide(
            color: isDark ? Colors.amber.shade600 : Colors.amber.shade800,
            width: 4,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SelectableText(
          codeText,
          style: TextStyle(
            color: isDark ? Colors.amber.shade100 : Colors.amber.shade900,
            fontSize: 13,
            fontFamily: 'Consolas',
            height: 1.45,
          ),
        ),
      ),
    );
  }
}

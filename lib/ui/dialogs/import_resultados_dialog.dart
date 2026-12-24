import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/import_parser_service.dart';
import '../widgets/markdown_report_viewer.dart';

/// Acción 3: Carga de resultados reales, escrutinio e informe post-jornada (`jornada_cerrada`).
class ImportResultadosDialog extends StatefulWidget {
  final JornadaModel jornada;

  const ImportResultadosDialog({super.key, required this.jornada});

  @override
  State<ImportResultadosDialog> createState() => _ImportResultadosDialogState();
}

class _ImportResultadosDialogState extends State<ImportResultadosDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _resScrollController = ScrollController();

  CierreParseResult? _cierreParsed;
  String? _jsonFileName;
  String? _markdownContent;
  String? _mdFileName;
  String? _globalError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _resScrollController.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    final parser = context.read<QuiniplayaProvider>().parser;
    final result = await FilePicker.platform.pickFiles(
      dialogTitle:
          'Seleccionar JSON de resultados (.json) e informe de auditoría (.md)',
      type: FileType.custom,
      allowedExtensions: const ['json', 'md', 'txt'],
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;

    CierreParseResult? nextCierre = _cierreParsed;
    String? nextJsonName = _jsonFileName;
    String? nextMd = _markdownContent;
    String? nextMdName = _mdFileName;

    for (final pf in result.files) {
      final path = pf.path;
      if (path == null) continue;
      final content = await File(path).readAsString();
      final name = p.basename(path);
      final ext = p.extension(name).toLowerCase();

      if (ext == '.json') {
        nextCierre = parser.parseCierreResultadosJson(
          content,
          jornadaObjetivo: widget.jornada,
        );
        nextJsonName = name;
      } else if (ext == '.md') {
        nextMd = parser.extractMarkdownBlock(content);
        nextMdName = name;
      }
    }

    if (!mounted) return;
    setState(() {
      _cierreParsed = nextCierre;
      _jsonFileName = nextJsonName;
      _markdownContent = nextMd;
      _mdFileName = nextMdName;
      _globalError = null;
    });
  }

  Future<void> _pasteFromClipboard() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final raw = clip?.text ?? '';
    if (raw.trim().isEmpty) {
      setState(() => _globalError = 'El portapapeles está vacío.');
      return;
    }

    final parser = context.read<QuiniplayaProvider>().parser;
    final parsed = parser.parseCierreResultadosJson(
      raw,
      jornadaObjetivo: widget.jornada,
    );
    final md = parser.extractMarkdownBlock(raw);

    setState(() {
      _cierreParsed = parsed;
      _jsonFileName = 'Portapapeles (JSON)';
      if (md.trim().isNotEmpty && md.trim() != raw.trim() ||
          md.contains('#')) {
        _markdownContent = md;
        _mdFileName = 'Portapapeles (Markdown)';
      }
      _globalError = null;
    });
  }

  bool get _canConfirm =>
      !_isSaving &&
      _cierreParsed != null &&
      _cierreParsed!.isValid &&
      _markdownContent != null &&
      _markdownContent!.trim().isNotEmpty;

  Future<void> _confirmAndClose() async {
    if (!_canConfirm) return;
    setState(() {
      _isSaving = true;
      _globalError = null;
    });

    try {
      final provider = context.read<QuiniplayaProvider>();
      final closed = await provider.confirmarCierreResultados(
        jornada: widget.jornada,
        resultados: _cierreParsed!.resultados,
        escrutinio: _cierreParsed!.escrutinio,
        balance: _cierreParsed!.balance,
        resultadosMarkdown: _markdownContent!,
      );
      if (!mounted) return;
      Navigator.of(context).pop(closed);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _globalError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.fact_check_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '3. Resultados y Post-Jornada · ${widget.jornada.etiquetaCorta}',
                ),
                Text(
                  'Actualiza 01_jornadas/ y guarda auditoría en 03_resultados/ → jornada_cerrada',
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
        width: 960,
        height: 620,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _isSaving ? null : _pickFiles,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Seleccionar .json y .md'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                  label: const Text('Pegar desde portapapeles'),
                ),
                if (_jsonFileName != null)
                  Chip(
                    avatar: Icon(
                      (_cierreParsed?.isValid ?? false)
                          ? Icons.check_circle
                          : Icons.error_outline,
                      size: 16,
                      color: (_cierreParsed?.isValid ?? false)
                          ? Colors.green
                          : Colors.red,
                    ),
                    label: Text(_jsonFileName!),
                    visualDensity: VisualDensity.compact,
                  ),
                if (_mdFileName != null)
                  Chip(
                    avatar: const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Colors.green,
                    ),
                    label: Text(_mdFileName!),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),

            if (_globalError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red),
                ),
                child: Text(_globalError!),
              ),

            if (_cierreParsed != null && _cierreParsed!.errors.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final err in _cierreParsed!.errors)
                      Text('• $err', style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),

            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(
                  icon: Icon(Icons.sports_score_outlined, size: 18),
                  text: 'Resultados y Escrutinio (JSON)',
                ),
                Tab(
                  icon: Icon(Icons.article_outlined, size: 18),
                  text: 'Informe Auditoría (Markdown)',
                ),
              ],
            ),
            const SizedBox(height: 8),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildResultadosPreview(context, euroFmt),
                  (_markdownContent == null || _markdownContent!.trim().isEmpty)
                      ? const Center(
                          child: Text(
                            'Selecciona el archivo .md de auditoría post-jornada.',
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: MarkdownReportViewer(data: _markdownContent!),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _canConfirm ? _confirmAndClose : null,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.lock_outline, size: 18),
          label: const Text('Confirmar y cerrar jornada'),
        ),
      ],
    );
  }

  Widget _buildResultadosPreview(BuildContext context, NumberFormat euroFmt) {
    final parsed = _cierreParsed;
    if (parsed == null) {
      return const Center(
        child: Text(
          'Selecciona el archivo .json de resultados y escrutinio (puedes seleccionar .json y .md juntos).',
        ),
      );
    }

    return Scrollbar(
      controller: _resScrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _resScrollController,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final res in parsed.resultados)
                  Chip(
                    label: Text(
                      res.orden == 15
                          ? 'P15: ${res.marcadorPleno15 ?? res.signo}'
                          : '${res.orden}: ${res.signo}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (parsed.escrutinio.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Escrutinio oficial detectado:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              for (final cat in parsed.escrutinio)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '• ${cat.categoria}: ${cat.acertantes} acertantes — ${euroFmt.format(cat.premioEuros)}',
                  ),
                ),
            ],
            if (parsed.balance != null) ...[
              const SizedBox(height: 14),
              Text(
                'Balance global: Inversión ${euroFmt.format(parsed.balance!.global.inversionEuros)} · '
                'Premios ${euroFmt.format(parsed.balance!.global.premiosEuros)} · '
                'ROI ${parsed.balance!.global.roiPorcentaje.toStringAsFixed(2)}%',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

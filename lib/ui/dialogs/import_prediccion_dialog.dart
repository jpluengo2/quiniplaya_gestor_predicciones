import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/import_parser_service.dart';
import '../../services/local_storage_service.dart';
import '../widgets/markdown_report_viewer.dart';

class _TxtDraftItem {
  final String fileName;
  final ReduccionParseResult parsed;
  String estrategia;

  _TxtDraftItem({
    required this.fileName,
    required this.parsed,
    required this.estrategia,
  });
}

/// Acción 2: Carga simultánea (en bloque, al estilo de Post-Jornada) del informe
/// técnico de predicción (`.md`) y los archivos auxiliares `.txt` de reducción (0..N).
class ImportPrediccionDialog extends StatefulWidget {
  final JornadaModel jornada;

  const ImportPrediccionDialog({super.key, required this.jornada});

  @override
  State<ImportPrediccionDialog> createState() => _ImportPrediccionDialogState();
}

class _ImportPrediccionDialogState extends State<ImportPrediccionDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _txtListScrollCtrl = ScrollController();

  String? _mdFileName;
  String? _markdownContent;
  List<_TxtDraftItem> _txtItems = [];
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
    _txtListScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMultipleFiles() async {
    final parser = context.read<QuiniplayaProvider>().parser;
    final result = await FilePicker.platform.pickFiles(
      dialogTitle:
          'Seleccionar informe técnico (.md) y archivos de reducción (.txt)',
      type: FileType.custom,
      allowedExtensions: const ['md', 'txt'],
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;

    String? nextMd = _markdownContent;
    String? nextMdName = _mdFileName;
    final nextTxts = List<_TxtDraftItem>.from(_txtItems);
    var mdCountInSelection = 0;

    for (final pf in result.files) {
      final filePath = pf.path;
      if (filePath == null) continue;
      final content = await File(filePath).readAsString();
      final name = p.basename(filePath);
      final ext = p.extension(name).toLowerCase();

      if (ext == '.md') {
        mdCountInSelection++;
        nextMd = parser.extractMarkdownBlock(content);
        nextMdName = name;
      } else if (ext == '.txt') {
        final parsed = parser.validateReduccionTxt(
          fileName: name,
          content: content,
        );
        // Reemplaza si ya existía un archivo con el mismo nombre
        nextTxts.removeWhere((t) => t.fileName == name);
        nextTxts.add(
          _TxtDraftItem(
            fileName: name,
            parsed: parsed,
            estrategia: parsed.estrategiaSugerida,
          ),
        );
      }
    }

    if (!mounted) return;

    if (mdCountInSelection > 1) {
      setState(() {
        _globalError =
            'Selecciona únicamente un archivo .md de predicción (se encontraron $mdCountInSelection).';
      });
      return;
    }

    setState(() {
      _markdownContent = nextMd;
      _mdFileName = nextMdName;
      _txtItems = nextTxts;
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
    final mdContent = parser.extractMarkdownBlock(raw);
    final txtBlocks = parser.extractReduccionBlocks(raw);

    final nextTxts = <_TxtDraftItem>[];
    for (final block in txtBlocks) {
      final parsed = parser.validateReduccionTxt(
        fileName: block.suggestedName,
        content: block.content,
      );
      nextTxts.add(
        _TxtDraftItem(
          fileName: block.suggestedName,
          parsed: parsed,
          estrategia: parsed.estrategiaSugerida,
        ),
      );
    }

    setState(() {
      _markdownContent = mdContent;
      _mdFileName = 'Portapapeles (Markdown)';
      _txtItems = nextTxts;
      _globalError = null;
    });
  }

  bool get _hasDuplicateStrategies {
    final seen = <String>{};
    for (final item in _txtItems) {
      final key = item.estrategia.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) return true;
    }
    return false;
  }

  bool get _hasTxtErrors => _txtItems.any((t) => !t.parsed.isValid);

  bool get _canConfirm =>
      !_isSaving &&
      _markdownContent != null &&
      _markdownContent!.trim().isNotEmpty &&
      !_hasTxtErrors &&
      !_hasDuplicateStrategies;

  Future<void> _confirmAndSave() async {
    if (!_canConfirm) return;

    setState(() {
      _isSaving = true;
      _globalError = null;
    });

    try {
      final txtInputs = _txtItems
          .map(
            (i) => ReduccionArchivoInput(
              estrategia: i.estrategia.trim(),
              lineas: i.parsed.lineasValidas,
            ),
          )
          .toList();

      final provider = context.read<QuiniplayaProvider>();
      final updated = await provider.confirmarPrediccionYReducciones(
        jornada: widget.jornada,
        prediccionMarkdown: _markdownContent!,
        reducciones: txtInputs,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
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

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.upload_file_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '2. Predicción y Reducciones · ${widget.jornada.etiquetaCorta}',
                ),
                Text(
                  'Guarda en 02_predicciones/ y 04_reducciones/ · Validación simultánea',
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
                  onPressed: _isSaving ? null : _pickMultipleFiles,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Seleccionar .md y .txt'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                  label: const Text('Pegar desde portapapeles'),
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
                if (_txtItems.isNotEmpty)
                  Chip(
                    avatar: Icon(
                      _hasTxtErrors || _hasDuplicateStrategies
                          ? Icons.error_outline
                          : Icons.check_circle,
                      size: 16,
                      color: _hasTxtErrors || _hasDuplicateStrategies
                          ? Colors.red
                          : Colors.green,
                    ),
                    label: Text(
                      '${_txtItems.length} archivo(s) .txt',
                    ),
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

            if (_hasDuplicateStrategies)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: isDark ? 0.2 : 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: const Text(
                  'Hay dos archivos .txt con la misma estrategia asignada. Elige una estrategia distinta para cada archivo.',
                ),
              ),

            TabBar(
              controller: _tabController,
              tabs: [
                const Tab(
                  icon: Icon(Icons.article_outlined, size: 18),
                  text: 'Informe de Predicción (Markdown)',
                ),
                Tab(
                  icon: const Icon(Icons.table_rows_outlined, size: 18),
                  text: 'Reducciones .txt (${_txtItems.length})',
                ),
              ],
            ),
            const SizedBox(height: 8),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  (_markdownContent == null || _markdownContent!.trim().isEmpty)
                      ? const Center(
                          child: Text(
                            'Selecciona el archivo .md del informe técnico (puedes seleccionar el .md y los .txt a la vez).',
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF181A1B)
                                : Colors.white,
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: MarkdownReportViewer(data: _markdownContent!),
                        ),
                  _buildTxtBatchPreview(context, isDark),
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
          onPressed: _canConfirm ? _confirmAndSave : null,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Confirmar y guardar predicción'),
        ),
      ],
    );
  }

  Widget _buildTxtBatchPreview(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    if (_txtItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'No hay archivos .txt seleccionados (son opcionales).\nPuedes añadir uno o varios archivos .txt con el botón «Seleccionar .md y .txt» o confirmar solo con el informe Markdown.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Scrollbar(
      controller: _txtListScrollCtrl,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _txtListScrollCtrl,
        padding: const EdgeInsets.all(6),
        itemCount: _txtItems.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = _txtItems[index];
          final res = item.parsed;
          final targetName =
              '04_reducciones/${widget.jornada.filePrefix}_reduccion_${item.estrategia}.txt';

          return Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: res.isValid
                    ? theme.colorScheme.outlineVariant
                    : Colors.red.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      res.isValid
                          ? (res.estaVacio
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle)
                          : Icons.error_outline,
                      size: 18,
                      color: res.isValid
                          ? (res.estaVacio ? Colors.amber.shade700 : Colors.green)
                          : Colors.red,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.fileName,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Destino: $targetName · ${res.numeroLineas} línea(s) de 14 signos',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text('Estrategia: ', style: TextStyle(fontSize: 12)),
                    DropdownButton<String>(
                      value: EstrategiasJobs.todas.contains(item.estrategia)
                          ? item.estrategia
                          : EstrategiasJobs.standar5S,
                      isDense: true,
                      items: [
                        for (final est in EstrategiasJobs.todas)
                          DropdownMenuItem(value: est, child: Text(est)),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() => item.estrategia = val);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'Quitar archivo',
                      onPressed: () {
                        setState(() => _txtItems.removeAt(index));
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                if (res.warnings.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final w in res.warnings)
                    Text(
                      'Aviso: $w',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? Colors.amber.shade200
                            : Colors.amber.shade900,
                      ),
                    ),
                ],
                if (res.errors.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final err in res.errors.take(4))
                    Text(
                      '• $err',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.red.shade200 : Colors.red.shade800,
                      ),
                    ),
                  if (res.errors.length > 4)
                    Text(
                      '... y ${res.errors.length - 4} errores más.',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                ] else if (res.lineasValidas.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Muestra: ${res.lineasValidas.take(3).join('  |  ')}'
                    '${res.lineasValidas.length > 3 ? '  ...' : ''}',
                    style: const TextStyle(
                      fontFamily: 'Consolas',
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

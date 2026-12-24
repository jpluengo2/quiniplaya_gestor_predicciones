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

/// Acción 2: Carga simultánea del informe técnico de predicción (`.md`)
/// y los archivos auxiliares `.txt` de reducción (0..N).
/// En la pestaña de reducciones se muestran únicamente las cabeceras clicables de cada
/// fichero y, al pulsar una cabecera, se visualiza el contenido completo del archivo.
class ImportPrediccionDialog extends StatefulWidget {
  final JornadaModel jornada;

  const ImportPrediccionDialog({super.key, required this.jornada});

  @override
  State<ImportPrediccionDialog> createState() => _ImportPrediccionDialogState();
}

class _ImportPrediccionDialogState extends State<ImportPrediccionDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _txtContentScrollCtrl = ScrollController();

  String? _mdFileName;
  String? _markdownContent;
  List<_TxtDraftItem> _txtItems = [];
  int? _selectedTxtIndex;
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
    _txtContentScrollCtrl.dispose();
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
      if (_txtItems.isNotEmpty) {
        _selectedTxtIndex = (_selectedTxtIndex ?? 0).clamp(
          0,
          _txtItems.length - 1,
        );
      } else {
        _selectedTxtIndex = null;
      }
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
      _selectedTxtIndex = nextTxts.isNotEmpty ? 0 : null;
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
                    label: Text('${_txtItems.length} archivo(s) .txt'),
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
                  _buildTxtHeadersAndViewer(context, isDark),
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

  /// Pestaña de reducciones: muestra únicamente las cabeceras clicables de cada fichero
  /// y, al pulsar cualquiera, despliega debajo el contenido completo del archivo para inspección.
  Widget _buildTxtHeadersAndViewer(BuildContext context, bool isDark) {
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

    final activeIdx = (_selectedTxtIndex ?? 0).clamp(0, _txtItems.length - 1);
    final selectedItem = _txtItems[activeIdx];
    final selectedParsed = selectedItem.parsed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // --- CABECERAS CLICABLES DE CADA FICHERO (SIN FILAS DE MUESTRA) ---
        for (var i = 0; i < _txtItems.length; i++)
          _buildTxtHeaderTile(
            context,
            item: _txtItems[i],
            index: i,
            isSelected: i == activeIdx,
            isDark: isDark,
          ),

        const SizedBox(height: 8),

        // --- VISOR DEL CONTENIDO COMPLETO DEL FICHERO SELECCIONADO ---
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF181A1B) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.6),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.visibility_outlined, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Contenido completo: ${selectedItem.fileName} '
                          '(${selectedParsed.numeroLineas} línea(s) → '
                          '04_reducciones/${widget.jornada.filePrefix}_reduccion_${selectedItem.estrategia}.txt)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selectedParsed.errors.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: Colors.red.withValues(alpha: isDark ? 0.2 : 0.10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final err in selectedParsed.errors.take(6))
                          Text(
                            '• $err',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.red.shade200
                                  : Colors.red.shade900,
                            ),
                          ),
                        if (selectedParsed.errors.length > 6)
                          Text(
                            '... y ${selectedParsed.errors.length - 6} errores más.',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                if (selectedParsed.warnings.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: Colors.amber.withValues(alpha: isDark ? 0.2 : 0.14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final w in selectedParsed.warnings)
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
                    ),
                  ),
                Expanded(
                  child: selectedParsed.estaVacio
                      ? Center(
                          child: Text(
                            'El archivo está vacío (0 líneas). Puedes confirmarlo así si es intencionado.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : Scrollbar(
                          controller: _txtContentScrollCtrl,
                          thumbVisibility: true,
                          child: ListView.builder(
                            controller: _txtContentScrollCtrl,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            itemCount: selectedParsed.lineasValidas.length,
                            itemBuilder: (context, lineIdx) {
                              final col = selectedParsed.lineasValidas[lineIdx];
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 1.5),
                                child: SelectableText(
                                  '#${(lineIdx + 1).toString().padLeft(3, '0')}   ${col.split('').join(' ')}',
                                  style: const TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 13,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTxtHeaderTile(
    BuildContext context, {
    required _TxtDraftItem item,
    required int index,
    required bool isSelected,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final res = item.parsed;

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: isSelected
            ? theme.colorScheme.primaryContainer.withValues(
                alpha: isDark ? 0.45 : 0.55,
              )
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _selectedTxtIndex = index),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: !res.isValid
                    ? Colors.red.withValues(alpha: 0.75)
                    : (isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant),
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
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
                  child: Text(
                    '${item.fileName}  (${res.numeroLineas} líneas)',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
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
                  icon: const Icon(Icons.close, size: 17),
                  tooltip: 'Quitar archivo',
                  onPressed: () {
                    setState(() {
                      _txtItems.removeAt(index);
                      if (_txtItems.isEmpty) {
                        _selectedTxtIndex = null;
                      } else if ((_selectedTxtIndex ?? 0) >= _txtItems.length) {
                        _selectedTxtIndex = _txtItems.length - 1;
                      }
                    });
                  },
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

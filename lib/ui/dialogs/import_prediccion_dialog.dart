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

/// Elemento individual del flujo paso a paso (1 a 1) de validación en Acción 2.
class _PendingReviewItem {
  final bool isMarkdown;
  final String fileName;
  final String rawContent;
  String estrategia;
  final ReduccionParseResult? reduccionResult;
  bool aprobado = false;

  _PendingReviewItem({
    required this.isMarkdown,
    required this.fileName,
    required this.rawContent,
    this.estrategia = '',
    this.reduccionResult,
  });

  bool get tieneErrores =>
      isMarkdown ? rawContent.trim().isEmpty : !(reduccionResult?.isValid ?? false);
}

/// Acción 2: Alta de informe técnico de predicción (`.md`) + archivos auxiliares `.txt`.
/// Flujo acordado en 4 pasos:
/// 1) Selección múltiple de archivos (`.md` + 0..N `.txt`) o pegado desde portapapeles.
/// 2) Validación uno a uno mediante visualización y conformidad explícita de cada archivo
///    (en `.txt` se informa el nº de líneas —incluso 0 o vacío— y se validan los 14 signos [1,X,2]).
/// 3) Renombre y almacenamiento en `02_predicciones/` y `04_reducciones/`.
/// 4) Transición a `prediccion_validada` y visualización inmediata en Panel 3.
class ImportPrediccionDialog extends StatefulWidget {
  final JornadaModel jornada;

  const ImportPrediccionDialog({super.key, required this.jornada});

  @override
  State<ImportPrediccionDialog> createState() => _ImportPrediccionDialogState();
}

class _ImportPrediccionDialogState extends State<ImportPrediccionDialog> {
  final ScrollController _txtScrollController = ScrollController();

  List<_PendingReviewItem> _items = [];
  int _currentIndex = 0;
  bool _isSaving = false;
  String? _globalError;

  @override
  void dispose() {
    _txtScrollController.dispose();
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

    final mdItems = <_PendingReviewItem>[];
    final txtItems = <_PendingReviewItem>[];

    for (final pf in result.files) {
      final filePath = pf.path;
      if (filePath == null) continue;
      final content = await File(filePath).readAsString();
      final name = p.basename(filePath);
      final ext = p.extension(name).toLowerCase();

      if (ext == '.md') {
        mdItems.add(
          _PendingReviewItem(
            isMarkdown: true,
            fileName: name,
            rawContent: parser.extractMarkdownBlock(content),
          ),
        );
      } else if (ext == '.txt') {
        final parsed = parser.validateReduccionTxt(
          fileName: name,
          content: content,
        );
        txtItems.add(
          _PendingReviewItem(
            isMarkdown: false,
            fileName: name,
            rawContent: content,
            estrategia: parsed.estrategiaSugerida,
            reduccionResult: parsed,
          ),
        );
      }
    }

    if (!mounted) return;

    if (mdItems.isEmpty) {
      setState(() {
        _globalError =
            'Debes seleccionar al menos un archivo Markdown (.md) con el informe técnico de predicción.';
      });
      return;
    }

    if (mdItems.length > 1) {
      setState(() {
        _globalError =
            'Selecciona únicamente un archivo .md de predicción (se encontraron ${mdItems.length}).';
      });
      return;
    }

    setState(() {
      _globalError = null;
      _items = [...mdItems, ...txtItems];
      _currentIndex = 0;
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

    final nextItems = <_PendingReviewItem>[
      _PendingReviewItem(
        isMarkdown: true,
        fileName: '${widget.jornada.filePrefix}_prediccion.md (portapapeles)',
        rawContent: mdContent,
      ),
      for (final block in txtBlocks)
        () {
          final parsed = parser.validateReduccionTxt(
            fileName: block.suggestedName,
            content: block.content,
          );
          return _PendingReviewItem(
            isMarkdown: false,
            fileName: block.suggestedName,
            rawContent: block.content,
            estrategia: parsed.estrategiaSugerida,
            reduccionResult: parsed,
          );
        }(),
    ];

    setState(() {
      _globalError = null;
      _items = nextItems;
      _currentIndex = 0;
    });
  }

  bool get _hasDuplicateStrategies {
    final seen = <String>{};
    for (final item in _items) {
      if (item.isMarkdown) continue;
      final key = item.estrategia.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) return true;
    }
    return false;
  }

  bool get _allApprovedAndValid =>
      _items.isNotEmpty &&
      _items.any((i) => i.isMarkdown) &&
      !_hasDuplicateStrategies &&
      _items.every((i) => !i.tieneErrores && i.aprobado);

  void _approveCurrentAndAdvance() {
    final current = _items[_currentIndex];
    if (current.tieneErrores) return;

    setState(() {
      current.aprobado = true;
      if (_currentIndex < _items.length - 1) {
        _currentIndex++;
      }
    });
  }

  Future<void> _confirmAndSeal() async {
    if (!_allApprovedAndValid || _isSaving) return;

    setState(() {
      _isSaving = true;
      _globalError = null;
    });

    try {
      final mdItem = _items.firstWhere((i) => i.isMarkdown);
      final txtInputs = _items
          .where((i) => !i.isMarkdown)
          .map(
            (i) => ReduccionArchivoInput(
              estrategia: i.estrategia.trim(),
              lineas: i.reduccionResult?.lineasValidas ?? const [],
            ),
          )
          .toList();

      final provider = context.read<QuiniplayaProvider>();
      final updated = await provider.confirmarPrediccionYReducciones(
        jornada: widget.jornada,
        prediccionMarkdown: mdItem.rawContent,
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
    final current = _items.isNotEmpty ? _items[_currentIndex] : null;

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
                  'Validación individual archivo por archivo → 02_predicciones/ y 04_reducciones/',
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
            // --- SELECCIÓN MÚLTIPLE O PORTAPAPELES ---
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _isSaving ? null : _pickMultipleFiles,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Seleccionar .md y .txt (múltiple)'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                  label: const Text('Pegar desde portapapeles'),
                ),
                if (_items.isNotEmpty)
                  Text(
                    'Aprobados: ${_items.where((i) => i.aprobado).length} / ${_items.length}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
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
                  border: Border.all(color: Colors.red.withValues(alpha: 0.6)),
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
                  'Hay dos archivos .txt con la misma estrategia asignada. Asigna un nombre distinto a cada reducción.',
                ),
              ),

            // --- BARRA DE PASOS (1 A 1) ---
            if (_items.isNotEmpty) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _items.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: i == _currentIndex,
                          avatar: Icon(
                            _items[i].tieneErrores
                                ? Icons.error_outline
                                : (_items[i].aprobado
                                    ? Icons.check_circle
                                    : Icons.pending_outlined),
                            size: 16,
                            color: _items[i].tieneErrores
                                ? Colors.red
                                : (_items[i].aprobado ? Colors.green : null),
                          ),
                          label: Text(
                            _items[i].isMarkdown
                                ? '${i + 1}. Informe (.md)'
                                : '${i + 1}. ${_items[i].estrategia} (${_items[i].reduccionResult?.numeroLineas ?? 0} lín.)',
                          ),
                          onSelected: (_) => setState(() => _currentIndex = i),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // --- VISOR DEL ARCHIVO ACTIVO EN REVISIÓN ---
            Expanded(
              child: current == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.library_books_outlined,
                            size: 46,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Selecciona el informe técnico (.md) junto con los archivos de reducción (.txt) que desees incluir.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Los archivos .txt admiten cualquier número de líneas (incluso 0) y se validan uno a uno.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : _buildReviewCard(context, current, isDark),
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
          onPressed: _allApprovedAndValid && !_isSaving ? _confirmAndSeal : null,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.verified_outlined, size: 18),
          label: const Text('Confirmar y sellar predicción'),
        ),
      ],
    );
  }

  Widget _buildReviewCard(
    BuildContext context,
    _PendingReviewItem item,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final targetName = item.isMarkdown
        ? '02_predicciones/${widget.jornada.filePrefix}_prediccion.md'
        : '04_reducciones/${widget.jornada.filePrefix}_reduccion_${item.estrategia}.txt';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          // Cabecera de archivo actual
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.6),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Archivo ${_currentIndex + 1} de ${_items.length}: ${item.fileName}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Destino final: $targetName',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (!item.isMarkdown)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Estrategia: ',
                        style: TextStyle(fontSize: 12.5),
                      ),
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
                          setState(() {
                            item.estrategia = val;
                          });
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Contenido del archivo actual
          Expanded(
            child: item.isMarkdown
                ? (item.rawContent.trim().isEmpty
                    ? const Center(
                        child: Text(
                          'El archivo Markdown está vacío.',
                          style: TextStyle(color: Colors.red),
                        ),
                      )
                    : MarkdownReportViewer(
                        key: ValueKey('preview_md_${item.fileName}'),
                        data: item.rawContent,
                      ))
                : _buildTxtReviewBody(context, item, isDark),
          ),

          const Divider(height: 1),

          // Pie de conformidad individual del archivo actual
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                if (_currentIndex > 0)
                  TextButton.icon(
                    onPressed: () => setState(() => _currentIndex--),
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: const Text('Anterior'),
                  ),
                const Spacer(),
                if (item.aprobado)
                  const Chip(
                    avatar: Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 18,
                    ),
                    label: Text('Archivo conforme'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed:
                        item.tieneErrores ? null : _approveCurrentAndAdvance,
                    icon: const Icon(Icons.thumb_up_alt_outlined, size: 17),
                    label: Text(
                      _currentIndex < _items.length - 1
                          ? 'Dar conformidad y pasar al siguiente'
                          : 'Dar conformidad a este archivo',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTxtReviewBody(
    BuildContext context,
    _PendingReviewItem item,
    bool isDark,
  ) {
    final res = item.reduccionResult!;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              Chip(
                avatar: const Icon(Icons.format_list_numbered, size: 16),
                label: Text(
                  'Líneas de reducción detectadas: ${res.numeroLineas}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                avatar: Icon(
                  res.isValid ? Icons.check_circle_outline : Icons.error_outline,
                  size: 16,
                  color: res.isValid ? Colors.green : Colors.red,
                ),
                label: Text(
                  res.isValid
                      ? 'Validación 14 signos [1, X, 2]: Correcta'
                      : '${res.errors.length} error(es) de formato',
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (res.errors.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: isDark ? 0.2 : 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withValues(alpha: 0.6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final err in res.errors.take(6))
                    Text('• $err', style: const TextStyle(fontSize: 12)),
                  if (res.errors.length > 6)
                    Text('... y ${res.errors.length - 6} errores más.'),
                ],
              ),
            ),

          if (res.warnings.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: isDark ? 0.2 : 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade700),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final w in res.warnings)
                    Text('• $w', style: const TextStyle(fontSize: 12.5)),
                ],
              ),
            ),

          Expanded(
            child: res.estaVacio
                ? Center(
                    child: Text(
                      'Archivo vacío (0 líneas). Pulsa «Dar conformidad» si deseas archivarlo así.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : Scrollbar(
                    controller: _txtScrollController,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _txtScrollController,
                      itemCount: res.lineasValidas.length,
                      itemBuilder: (context, idx) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '${(idx + 1).toString().padLeft(3, '0')}:  ${res.lineasValidas[idx].split('').join(' ')}',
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
    );
  }
}

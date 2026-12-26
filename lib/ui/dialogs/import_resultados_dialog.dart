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

enum _Fase3Slot {
  jsonResultados,
  mdAuditoria,
}

/// Fase 3: Carga de resultados reales, escrutinio e informe post-jornada (`fase3_cerrada`).
/// Guarda en `05_resultados/` (JSON) y `06_auditoria/` (Markdown) con cabecera de 2 iconos clicables.
class ImportResultadosDialog extends StatefulWidget {
  final JornadaModel jornada;

  const ImportResultadosDialog({super.key, required this.jornada});

  @override
  State<ImportResultadosDialog> createState() => _ImportResultadosDialogState();
}

class _ImportResultadosDialogState extends State<ImportResultadosDialog> {
  final ScrollController _resScrollController = ScrollController();

  _Fase3Slot _activeSlot = _Fase3Slot.jsonResultados;
  CierreParseResult? _cierreParsed;
  String? _jsonFileName;
  String? _markdownContent;
  String? _mdFileName;
  String? _globalError;
  bool _isSaving = false;

  @override
  void dispose() {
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
        final extracted = parser.extractMarkdownBlock(content);
        nextMd = extracted.isNotEmpty ? extracted : content.trim();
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
    var loadedSomething = false;
    var nextCierre = _cierreParsed;
    var nextJsonName = _jsonFileName;
    var nextMd = _markdownContent;
    var nextMdName = _mdFileName;

    final extractedJson = parser.extractJsonBlock(raw);
    if (extractedJson.startsWith('{') && extractedJson.endsWith('}')) {
      nextCierre = parser.parseCierreResultadosJson(
        raw,
        jornadaObjetivo: widget.jornada,
      );
      nextJsonName = 'Portapapeles';
      loadedSomething = true;
    }

    final md = parser.extractMarkdownBlock(raw);
    if (md.trim().isNotEmpty &&
        !md.trim().startsWith('{') &&
        (md.contains('#') || _activeSlot == _Fase3Slot.mdAuditoria)) {
      nextMd = md;
      nextMdName = 'Portapapeles';
      loadedSomething = true;
    }

    setState(() {
      if (!loadedSomething) {
        _globalError =
            'No se detectó un JSON de resultados ni un informe Markdown de auditoría en el portapapeles.';
        return;
      }
      _cierreParsed = nextCierre;
      _jsonFileName = nextJsonName;
      _markdownContent = nextMd;
      _mdFileName = nextMdName;
      _globalError = null;
    });
  }

  bool get _isJsonReady => _cierreParsed != null && _cierreParsed!.isValid;
  bool get _isMdReady =>
      _markdownContent != null && _markdownContent!.trim().isNotEmpty;
  bool get _canConfirm => !_isSaving && _isJsonReady && _isMdReady;

  Future<void> _confirmAndClose() async {
    if (!_canConfirm) return;
    setState(() {
      _isSaving = true;
      _globalError = null;
    });

    try {
      final provider = context.read<QuiniplayaProvider>();
      final closed = await provider.confirmarFase3Cierre(
        jornada: widget.jornada,
        resultados: _cierreParsed!.resultados,
        escrutinio: _cierreParsed!.escrutinio,
        balance: _cierreParsed!.balance,
        auditoriaMarkdown: _markdownContent!,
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
    final roiOficial =
        _cierreParsed?.balance?.porEstrategia[EstrategiasJobs.oficial]?.roiPorcentaje;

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
                  '3. Fase 3: Resultados y Auditoría · ${widget.jornada.etiquetaCorta}',
                ),
                Text(
                  'Guarda en 05_resultados/ (JSON) y 06_auditoria/ (Markdown)',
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

            // --- CABECERA DE 2 ICONOS CLICABLES (JSON RESULTADOS + MD AUDITORÍA) ---
            Row(
              children: [
                Expanded(
                  child: _Fase3SlotCard(
                    icon: Icons.sports_score_outlined,
                    title: 'JSON Resultados y Balance',
                    subtitle: _cierreParsed == null
                        ? 'Pendiente'
                        : (_isJsonReady
                            ? '15 signos${roiOficial != null ? ' · ROI Of. ${roiOficial.toStringAsFixed(1)}%' : ''}'
                            : '${_cierreParsed!.errors.length} error(es)'),
                    isLoaded: _cierreParsed != null,
                    isValid: _isJsonReady,
                    isSelected: _activeSlot == _Fase3Slot.jsonResultados,
                    onTap: () =>
                        setState(() => _activeSlot = _Fase3Slot.jsonResultados),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Fase3SlotCard(
                    icon: Icons.article_outlined,
                    title: 'MD Auditoría (5 Estrategias)',
                    subtitle: _isMdReady
                        ? (_mdFileName ?? 'Informe listo')
                        : 'Pendiente',
                    isLoaded: _isMdReady,
                    isValid: _isMdReady,
                    isSelected: _activeSlot == _Fase3Slot.mdAuditoria,
                    onTap: () =>
                        setState(() => _activeSlot = _Fase3Slot.mdAuditoria),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Expanded(
              child: _activeSlot == _Fase3Slot.jsonResultados
                  ? _buildResultadosPreview(context, euroFmt, isDark)
                  : _buildMdPreview(context, theme, isDark),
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
          label: const Text('Confirmar y cerrar Fase 3'),
        ),
      ],
    );
  }

  Widget _buildResultadosPreview(
    BuildContext context,
    NumberFormat euroFmt,
    bool isDark,
  ) {
    final parsed = _cierreParsed;
    if (parsed == null) {
      return const Center(
        child: Text(
          'Selecciona el archivo .json de resultados y el .md de auditoría o pega la respuesta del Prompt 3.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final oficialBal = parsed.balance?.porEstrategia[EstrategiasJobs.oficial];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (parsed.errors.isNotEmpty)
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
                for (final err in parsed.errors)
                  Text('• $err', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        Expanded(
          child: Scrollbar(
            controller: _resScrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _resScrollController,
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_jsonFileName != null) ...[
                    Text(
                      'Origen: $_jsonFileName  →  05_resultados/${widget.jornada.filePrefix}_resultados.json',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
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
                  if (oficialBal != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0C2D48)
                            : const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF0284C7),
                        ),
                      ),
                      child: Text(
                        'Balance Oficial (Peña): Inversión ${euroFmt.format(oficialBal.inversionEuros)} · '
                        'Premios ${euroFmt.format(oficialBal.premiosEuros)} · '
                        'Beneficio ${euroFmt.format(oficialBal.beneficioEuros)} · '
                        'ROI ${oficialBal.roiPorcentaje.toStringAsFixed(2)}%',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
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
                    const Text(
                      'Desglose por estrategia reducida:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    for (final entry in parsed.balance!.porEstrategia.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '• ${entry.key}: Inv. ${euroFmt.format(entry.value.inversionEuros)} · '
                          'Premios ${euroFmt.format(entry.value.premiosEuros)} · '
                          'ROI ${entry.value.roiPorcentaje.toStringAsFixed(2)}%',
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

  Widget _buildMdPreview(BuildContext context, ThemeData theme, bool isDark) {
    if (!_isMdReady) {
      return const Center(
        child: Text(
          'Selecciona el archivo .md de auditoría post-jornada (5 estrategias).',
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF181A1B) : Colors.white,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: MarkdownReportViewer(data: _markdownContent!),
    );
  }
}

class _Fase3SlotCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isLoaded;
  final bool isValid;
  final bool isSelected;
  final VoidCallback onTap;

  const _Fase3SlotCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isLoaded,
    required this.isValid,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasError = isLoaded && !isValid;

    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(
              alpha: isDark ? 0.5 : 0.65,
            )
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: hasError
                  ? Colors.red
                  : (isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: hasError
                            ? Colors.red
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                !isLoaded
                    ? Icons.radio_button_unchecked
                    : (isValid ? Icons.check_circle : Icons.error_outline),
                size: 18,
                color: !isLoaded
                    ? theme.colorScheme.onSurfaceVariant
                    : (isValid ? Colors.green : Colors.red),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

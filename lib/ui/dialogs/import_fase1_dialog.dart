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
import '../../services/local_storage_service.dart';
import '../widgets/markdown_report_viewer.dart';

enum _Fase1Slot {
  json,
  md,
  txt5S,
  txt6S,
  txtAlt,
}

/// Fase 1 unificada: Alta del boleto (`01_jornadas/`), Informe de Predicción (`02_predicciones/`)
/// y los 3 archivos `.txt` teóricos (`03_reducciones/`).
///
/// Operativa simplificada por cabecera de 5 iconos clicables:
/// el usuario pulsa cada icono (`JSON`, `MD`, `5S`, `6S`, `Alt.`) para inspeccionar
/// su contenido y confirmar la carga completa con los botones habituales inferiores.
class ImportFase1Dialog extends StatefulWidget {
  const ImportFase1Dialog({super.key});

  @override
  State<ImportFase1Dialog> createState() => _ImportFase1DialogState();
}

class _ImportFase1DialogState extends State<ImportFase1Dialog> {
  final TextEditingController _temporadaCtrl = TextEditingController();
  final TextEditingController _jornadaNumCtrl = TextEditingController();
  final TextEditingController _fechasCtrl = TextEditingController();
  final ScrollController _tableVerticalCtrl = ScrollController();
  final ScrollController _tableHorizontalCtrl = ScrollController();
  final ScrollController _txtScrollCtrl = ScrollController();

  _Fase1Slot _activeSlot = _Fase1Slot.json;

  // JSON (Boleto)
  JornadaModel? _draft;
  String? _jsonSourceLabel;
  List<String> _jsonErrors = const [];
  List<String> _jsonWarnings = const [];

  // Markdown (Informe Predicción)
  String? _markdownContent;
  String? _mdSourceLabel;

  // 3 archivos .txt teóricos indexados por estrategia
  final Map<String, ReduccionParseResult> _txts = {};

  String? _globalError;
  bool _isSaving = false;

  @override
  void dispose() {
    _temporadaCtrl.dispose();
    _jornadaNumCtrl.dispose();
    _fechasCtrl.dispose();
    _tableVerticalCtrl.dispose();
    _tableHorizontalCtrl.dispose();
    _txtScrollCtrl.dispose();
    super.dispose();
  }

  String _strategyOfSlot(_Fase1Slot slot) {
    return switch (slot) {
      _Fase1Slot.txt5S => EstrategiasJobs.standar5S,
      _Fase1Slot.txt6S => EstrategiasJobs.standar6S,
      _Fase1Slot.txtAlt => EstrategiasJobs.alternativa,
      _ => '',
    };
  }

  Future<void> _pickFiles() async {
    final provider = context.read<QuiniplayaProvider>();
    final parser = provider.parser;

    final result = await FilePicker.platform.pickFiles(
      dialogTitle:
          'Seleccionar archivos de Fase 1 (.json, .md y los 3 .txt teóricos)',
      type: FileType.custom,
      allowedExtensions: const ['json', 'md', 'txt'],
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;

    var nextDraft = _draft;
    var nextJsonSource = _jsonSourceLabel;
    var nextJsonErrors = List<String>.from(_jsonErrors);
    var nextJsonWarnings = List<String>.from(_jsonWarnings);
    var nextMd = _markdownContent;
    var nextMdSource = _mdSourceLabel;
    final nextTxts = Map<String, ReduccionParseResult>.from(_txts);
    String? errMsg;

    for (final pf in result.files) {
      final path = pf.path;
      if (path == null) continue;
      final content = await File(path).readAsString();
      final name = p.basename(path);
      final ext = p.extension(name).toLowerCase();

      if (ext == '.json') {
        final parsed = parser.parseAltaJornadaJson(
          content,
          fallbackTemporada: provider.temporadaActiva,
        );
        nextDraft = parsed.jornada;
        nextJsonSource = name;
        nextJsonErrors = List<String>.from(parsed.errors);
        nextJsonWarnings = List<String>.from(parsed.warnings);
      } else if (ext == '.md') {
        final extracted = parser.extractMarkdownBlock(content);
        nextMd = extracted.isNotEmpty ? extracted : content.trim();
        nextMdSource = name;
      } else if (ext == '.txt') {
        final detected = parser.detectEstrategiaFromName(name);
        if (detected == EstrategiasJobs.oficial) {
          errMsg =
              'El archivo "$name" corresponde a la apuesta Oficial (Fase 2), no a Fase 1.';
          continue;
        }
        final targetStrategy = (detected != null &&
                EstrategiasJobs.reduciblesTeoricas.contains(detected))
            ? detected
            : _firstPendingTxtStrategy(nextTxts);
        if (targetStrategy == null) {
          errMsg =
              'No se pudo identificar la estrategia teórica de "$name" (Standar-5S, Standar-6S o Alternativa).';
          continue;
        }
        nextTxts[targetStrategy] = parser.validateReduccionTxt(
          fileName: name,
          content: content,
          estrategiaOverride: targetStrategy,
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _draft = nextDraft;
      _jsonSourceLabel = nextJsonSource;
      _jsonErrors = nextJsonErrors;
      _jsonWarnings = nextJsonWarnings;
      if (_draft != null) {
        _temporadaCtrl.text = _draft!.temporada;
        _jornadaNumCtrl.text =
            _draft!.numeroJornada > 0 ? '${_draft!.numeroJornada}' : '';
        _fechasCtrl.text = _draft!.fechas;
      }
      _checkDuplicateError(provider);
      _markdownContent = nextMd;
      _mdSourceLabel = nextMdSource;
      _txts
        ..clear()
        ..addAll(nextTxts);
      _globalError = errMsg;
    });
  }

  String? _firstPendingTxtStrategy(Map<String, ReduccionParseResult> current) {
    final activeStr = _strategyOfSlot(_activeSlot);
    if (activeStr.isNotEmpty && !current.containsKey(activeStr)) {
      return activeStr;
    }
    for (final est in EstrategiasJobs.reduciblesTeoricas) {
      if (!current.containsKey(est)) return est;
    }
    return activeStr.isNotEmpty ? activeStr : null;
  }

  Future<void> _pasteFromClipboard() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final raw = clip?.text ?? '';
    if (raw.trim().isEmpty) {
      setState(() => _globalError = 'El portapapeles está vacío.');
      return;
    }

    final provider = context.read<QuiniplayaProvider>();
    final parser = provider.parser;

    var loadedSomething = false;
    var nextDraft = _draft;
    var nextJsonSource = _jsonSourceLabel;
    var nextJsonErrors = List<String>.from(_jsonErrors);
    var nextJsonWarnings = List<String>.from(_jsonWarnings);
    var nextMd = _markdownContent;
    var nextMdSource = _mdSourceLabel;
    final nextTxts = Map<String, ReduccionParseResult>.from(_txts);

    // 1. Intentar extraer JSON si existe bloque JSON o llave raíz
    final extractedJson = parser.extractJsonBlock(raw);
    if (extractedJson.startsWith('{') && extractedJson.endsWith('}')) {
      final parsed = parser.parseAltaJornadaJson(
        raw,
        fallbackTemporada: provider.temporadaActiva,
      );
      nextDraft = parsed.jornada;
      nextJsonSource = 'Portapapeles';
      nextJsonErrors = List<String>.from(parsed.errors);
      nextJsonWarnings = List<String>.from(parsed.warnings);
      loadedSomething = true;
    }

    // 2. Intentar extraer Markdown
    final extractedMd = parser.extractMarkdownBlock(raw);
    if (extractedMd.trim().isNotEmpty &&
        !extractedMd.trim().startsWith('{') &&
        (extractedMd.contains('#') || _activeSlot == _Fase1Slot.md)) {
      nextMd = extractedMd;
      nextMdSource = 'Portapapeles';
      loadedSomething = true;
    }

    // 3. Intentar extraer bloques .txt
    final txtBlocks = parser.extractReduccionBlocks(raw);
    for (final block in txtBlocks) {
      final detected = parser.detectEstrategiaFromName(block.suggestedName);
      if (detected == EstrategiasJobs.oficial) continue;
      final targetStrategy = (detected != null &&
              EstrategiasJobs.reduciblesTeoricas.contains(detected))
          ? detected
          : _firstPendingTxtStrategy(nextTxts);
      if (targetStrategy == null) continue;
      nextTxts[targetStrategy] = parser.validateReduccionTxt(
        fileName: block.suggestedName,
        content: block.content,
        estrategiaOverride: targetStrategy,
      );
      loadedSomething = true;
    }

    setState(() {
      if (!loadedSomething) {
        _globalError =
            'No se detectó ningún bloque JSON, Markdown ni .txt válido en el portapapeles.';
        return;
      }
      _draft = nextDraft;
      _jsonSourceLabel = nextJsonSource;
      _jsonErrors = nextJsonErrors;
      _jsonWarnings = nextJsonWarnings;
      if (_draft != null) {
        _temporadaCtrl.text = _draft!.temporada;
        _jornadaNumCtrl.text =
            _draft!.numeroJornada > 0 ? '${_draft!.numeroJornada}' : '';
        _fechasCtrl.text = _draft!.fechas;
      }
      _checkDuplicateError(provider);
      _markdownContent = nextMd;
      _mdSourceLabel = nextMdSource;
      _txts
        ..clear()
        ..addAll(nextTxts);
      _globalError = null;
    });
  }

  void _syncHeaderAndRevalidate() {
    final current = _draft;
    if (current == null) return;
    final provider = context.read<QuiniplayaProvider>();

    final updated = current.copyWith(
      temporada: _temporadaCtrl.text.trim(),
      numeroJornada: int.tryParse(_jornadaNumCtrl.text.trim()) ?? 0,
      fechas: _fechasCtrl.text.trim(),
    );

    final val = provider.parser.validateJornadaAlta(updated);
    setState(() {
      _draft = updated;
      _jsonErrors = List<String>.from(val.errors);
      _jsonWarnings = List<String>.from(val.warnings);
      _checkDuplicateError(provider);
    });
  }

  void _checkDuplicateError(QuiniplayaProvider provider) {
    final d = _draft;
    if (d == null || d.temporada.isEmpty || d.numeroJornada <= 0) return;
    if (provider.existsJornada(d.temporada, d.numeroJornada)) {
      _jsonErrors.add(
        'Ya existe la ${d.etiquetaCorta} en el repositorio. '
        'Usa "Borrar jornada seleccionada" si deseas reemplazarla.',
      );
    }
  }

  Future<void> _editPartido(int index) async {
    final current = _draft;
    if (current == null) return;
    final edited = await showDialog<PartidoQuiniela>(
      context: context,
      builder: (ctx) => _EditPartidoDialog(partido: current.partidos[index]),
    );
    if (edited == null || !mounted) return;

    final nextList = List<PartidoQuiniela>.from(current.partidos);
    nextList[index] = edited;
    final updated = current.copyWith(partidos: nextList);
    final provider = context.read<QuiniplayaProvider>();
    final val = provider.parser.validateJornadaAlta(updated);

    setState(() {
      _draft = updated;
      _jsonErrors = List<String>.from(val.errors);
      _jsonWarnings = List<String>.from(val.warnings);
      _checkDuplicateError(provider);
    });
  }

  bool get _isJsonReady => _draft != null && _jsonErrors.isEmpty;
  bool get _isMdReady =>
      _markdownContent != null && _markdownContent!.trim().isNotEmpty;

  bool _isTxtReady(String est) {
    final res = _txts[est];
    return res != null && res.isValid;
  }

  bool get _allTxtsReady =>
      EstrategiasJobs.reduciblesTeoricas.every(_isTxtReady);

  bool get _canConfirm =>
      !_isSaving && _isJsonReady && _isMdReady && _allTxtsReady;

  Future<void> _confirmAndSeal() async {
    if (!_canConfirm) return;
    setState(() {
      _isSaving = true;
      _globalError = null;
    });

    try {
      final reducciones = [
        for (final est in EstrategiasJobs.reduciblesTeoricas)
          ReduccionArchivoInput(
            estrategia: est,
            lineas: _txts[est]!.lineasValidas,
          ),
      ];

      final provider = context.read<QuiniplayaProvider>();
      final saved = await provider.confirmarFase1Prediccion(
        jornada: _draft!,
        prediccionMarkdown: _markdownContent!,
        reducciones: reducciones,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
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
          const Icon(Icons.add_circle_outline),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Fase 1: Predicción (JSON + .md + 3 .txt)'),
                Text(
                  'Guarda en 01_jornadas/, 02_predicciones/ y 03_reducciones/',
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
        width: 1020,
        height: 660,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- BOTONES DE CARGA ---
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _isSaving ? null : _pickFiles,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Seleccionar archivos (.json, .md, .txt)'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                  label: const Text('Pegar desde portapapeles'),
                ),
                if (_draft != null && _draft!.numeroJornada > 0)
                  Chip(
                    avatar: const Icon(Icons.save_outlined, size: 16),
                    label: Text(_draft!.filePrefix),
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

            // --- CABECERA DE 5 ICONOS CLICABLES (JSON + MD + TXT1 + TXT2 + TXT3) ---
            Row(
              children: [
                Expanded(
                  child: _FileSlotIconCard(
                    icon: Icons.data_object_rounded,
                    title: 'JSON Boleto',
                    subtitle: _draft == null
                        ? 'Pendiente'
                        : (_jsonErrors.isEmpty
                            ? '15 partidos · OK'
                            : '${_jsonErrors.length} error(es)'),
                    status: _draft == null
                        ? _SlotStatus.pending
                        : (_jsonErrors.isEmpty
                            ? _SlotStatus.valid
                            : _SlotStatus.error),
                    isSelected: _activeSlot == _Fase1Slot.json,
                    onTap: () => setState(() => _activeSlot = _Fase1Slot.json),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FileSlotIconCard(
                    icon: Icons.article_outlined,
                    title: 'MD Predicción',
                    subtitle: _isMdReady ? 'Informe listo' : 'Pendiente',
                    status: _isMdReady ? _SlotStatus.valid : _SlotStatus.pending,
                    isSelected: _activeSlot == _Fase1Slot.md,
                    onTap: () => setState(() => _activeSlot = _Fase1Slot.md),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTxtSlotCard(
                    slot: _Fase1Slot.txt5S,
                    estrategia: EstrategiasJobs.standar5S,
                    shortTitle: 'TXT Standar-5S',
                    euroFmt: euroFmt,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTxtSlotCard(
                    slot: _Fase1Slot.txt6S,
                    estrategia: EstrategiasJobs.standar6S,
                    shortTitle: 'TXT Standar-6S',
                    euroFmt: euroFmt,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTxtSlotCard(
                    slot: _Fase1Slot.txtAlt,
                    estrategia: EstrategiasJobs.alternativa,
                    shortTitle: 'TXT Alternativa',
                    euroFmt: euroFmt,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // --- VISOR DEL ARCHIVO PULSADO EN CABECERA ---
            Expanded(
              child: switch (_activeSlot) {
                _Fase1Slot.json => _buildJsonViewer(context, theme),
                _Fase1Slot.md => _buildMdViewer(context, theme, isDark),
                _Fase1Slot.txt5S => _buildTxtViewer(
                    context,
                    EstrategiasJobs.standar5S,
                    euroFmt,
                    isDark,
                  ),
                _Fase1Slot.txt6S => _buildTxtViewer(
                    context,
                    EstrategiasJobs.standar6S,
                    euroFmt,
                    isDark,
                  ),
                _Fase1Slot.txtAlt => _buildTxtViewer(
                    context,
                    EstrategiasJobs.alternativa,
                    euroFmt,
                    isDark,
                  ),
              },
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
          onPressed: _canConfirm ? _confirmAndSeal : null,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Confirmar y sellar Fase 1'),
        ),
      ],
    );
  }

  Widget _buildTxtSlotCard({
    required _Fase1Slot slot,
    required String estrategia,
    required String shortTitle,
    required NumberFormat euroFmt,
  }) {
    final parsed = _txts[estrategia];
    final status = parsed == null
        ? _SlotStatus.pending
        : (parsed.isValid ? _SlotStatus.valid : _SlotStatus.error);
    final subtitle = parsed == null
        ? 'Pendiente'
        : (parsed.isValid
            ? '${parsed.numeroLineas} ap. · ${euroFmt.format(parsed.costeEstimadoEuros)}'
            : '${parsed.errors.length} error(es)');

    return _FileSlotIconCard(
      icon: Icons.table_rows_outlined,
      title: shortTitle,
      subtitle: subtitle,
      status: status,
      isSelected: _activeSlot == slot,
      onTap: () => setState(() => _activeSlot = slot),
    );
  }

  Widget _buildJsonViewer(BuildContext context, ThemeData theme) {
    if (_draft == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.data_object_rounded,
              size: 46,
              color: theme.colorScheme.primary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 10),
            const Text(
              'Selecciona los archivos de Fase 1 o pega la respuesta completa del Prompt 1.',
            ),
            const SizedBox(height: 4),
            Text(
              'Pulsa cada icono de la cabecera para revisar JSON, informe Markdown y las 3 reducciones .txt antes de confirmar.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 140,
              child: TextField(
                controller: _temporadaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Temporada',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncHeaderAndRevalidate(),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 120,
              child: TextField(
                controller: _jornadaNumCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nº Jornada',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncHeaderAndRevalidate(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _fechasCtrl,
                decoration: const InputDecoration(
                  labelText: 'Fechas',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncHeaderAndRevalidate(),
              ),
            ),
            if (_jsonSourceLabel != null) ...[
              const SizedBox(width: 10),
              Chip(
                avatar: const Icon(Icons.description_outlined, size: 15),
                label: Text(_jsonSourceLabel!),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (_jsonErrors.isNotEmpty)
          _ValidationBanner(
            isError: true,
            title: 'Errores en JSON de Fase 1 (${_jsonErrors.length})',
            items: _jsonErrors,
          ),
        if (_jsonWarnings.isNotEmpty)
          _ValidationBanner(
            isError: false,
            title: 'Avisos informativos (${_jsonWarnings.length})',
            items: _jsonWarnings,
          ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Scrollbar(
              controller: _tableVerticalCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _tableVerticalCtrl,
                child: Scrollbar(
                  controller: _tableHorizontalCtrl,
                  thumbVisibility: true,
                  notificationPredicate: (n) => n.depth == 0,
                  child: SingleChildScrollView(
                    controller: _tableHorizontalCtrl,
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 34,
                      dataRowMinHeight: 32,
                      dataRowMaxHeight: 38,
                      columnSpacing: 12,
                      columns: const [
                        DataColumn(label: Text('Nº')),
                        DataColumn(label: Text('Local')),
                        DataColumn(label: Text('Visitante')),
                        DataColumn(label: Text('Horario')),
                        DataColumn(label: Text('% LAE')),
                        DataColumn(label: Text('% Real')),
                        DataColumn(label: Text('General')),
                        DataColumn(label: Text('5S')),
                        DataColumn(label: Text('6S')),
                        DataColumn(label: Text('Alt.')),
                        DataColumn(label: Text('Editar')),
                      ],
                      rows: [
                        for (var i = 0; i < _draft!.partidos.length; i++)
                          _buildRow(i, _draft!.partidos[i]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  DataRow _buildRow(int index, PartidoQuiniela pItem) {
    return DataRow(
      cells: [
        DataCell(Text(pItem.esPleno15 ? 'P15' : '${pItem.orden}')),
        DataCell(Text(pItem.local)),
        DataCell(Text(pItem.visitante)),
        DataCell(Text(pItem.diaHora)),
        DataCell(
          Text(
            '${pItem.porcentajeLae.p1}/${pItem.porcentajeLae.pX}/${pItem.porcentajeLae.p2}',
          ),
        ),
        DataCell(
          Text(
            '${pItem.probabilidadReal.p1}/${pItem.probabilidadReal.pX}/${pItem.probabilidadReal.p2}',
          ),
        ),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.general))),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.standar5S))),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.standar6S))),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.alternativa))),
        DataCell(
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            tooltip: 'Editar partido ${pItem.orden}',
            onPressed: () => _editPartido(index),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    );
  }

  Widget _buildMdViewer(BuildContext context, ThemeData theme, bool isDark) {
    if (!_isMdReady) {
      return const Center(
        child: Text(
          'Informe de Predicción (.md) pendiente. Selecciónalo junto con el resto de archivos o pégalo desde el portapapeles.',
          textAlign: TextAlign.center,
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF181A1B) : Colors.white,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.6),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Row(
              children: [
                const Icon(Icons.article_outlined, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Origen: ${_mdSourceLabel ?? 'Informe'}  →  02_predicciones/${_draft?.filePrefix ?? 'JXX_temporada'}_prediccion.md',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: MarkdownReportViewer(data: _markdownContent!)),
        ],
      ),
    );
  }

  Widget _buildTxtViewer(
    BuildContext context,
    String estrategia,
    NumberFormat euroFmt,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final parsed = _txts[estrategia];

    if (parsed == null) {
      return Center(
        child: Text(
          'Archivo .txt de "$estrategia" pendiente.\nSelecciónalo o pega la respuesta completa del Prompt 1.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final prefix = _draft?.filePrefix ?? 'JXX_temporada';
    return Container(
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.6),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Row(
              children: [
                Icon(
                  parsed.isValid ? Icons.check_circle : Icons.error_outline,
                  size: 17,
                  color: parsed.isValid ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$estrategia · ${parsed.numeroLineas} apuestas (${euroFmt.format(parsed.costeEstimadoEuros)})  →  03_reducciones/${prefix}_reduccion_$estrategia.txt',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (parsed.errors.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              color: Colors.red.withValues(alpha: isDark ? 0.2 : 0.10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final err in parsed.errors.take(6))
                    Text(
                      '• $err',
                      style: TextStyle(
                        fontSize: 12,
                        color:
                            isDark ? Colors.red.shade200 : Colors.red.shade900,
                      ),
                    ),
                  if (parsed.errors.length > 6)
                    Text(
                      '... y ${parsed.errors.length - 6} errores más.',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                ],
              ),
            ),
          Expanded(
            child: parsed.lineasValidas.isEmpty
                ? const Center(
                    child: Text('No hay columnas válidas para mostrar.'),
                  )
                : Scrollbar(
                    controller: _txtScrollCtrl,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _txtScrollCtrl,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      itemCount: parsed.lineasValidas.length,
                      itemBuilder: (context, idx) {
                        final col = parsed.lineasValidas[idx];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: SelectableText(
                            '#${(idx + 1).toString().padLeft(3, '0')}   ${col.split('').join(' ')}',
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

enum _SlotStatus { pending, valid, error }

class _FileSlotIconCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final _SlotStatus status;
  final bool isSelected;
  final VoidCallback onTap;

  const _FileSlotIconCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final statusIcon = switch (status) {
      _SlotStatus.valid => Icons.check_circle,
      _SlotStatus.error => Icons.error_outline,
      _SlotStatus.pending => Icons.radio_button_unchecked,
    };
    final statusColor = switch (status) {
      _SlotStatus.valid => Colors.green,
      _SlotStatus.error => Colors.red,
      _SlotStatus.pending => theme.colorScheme.onSurfaceVariant,
    };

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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: status == _SlotStatus.error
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
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: status == _SlotStatus.error
                            ? Colors.red
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(statusIcon, size: 17, color: statusColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditPartidoDialog extends StatefulWidget {
  final PartidoQuiniela partido;

  const _EditPartidoDialog({required this.partido});

  @override
  State<_EditPartidoDialog> createState() => _EditPartidoDialogState();
}

class _EditPartidoDialogState extends State<_EditPartidoDialog> {
  late final TextEditingController _localCtrl;
  late final TextEditingController _visitanteCtrl;
  late final TextEditingController _diaHoraCtrl;
  late final TextEditingController _lae1Ctrl;
  late final TextEditingController _laeXCtrl;
  late final TextEditingController _lae2Ctrl;
  late final TextEditingController _real1Ctrl;
  late final TextEditingController _realXCtrl;
  late final TextEditingController _real2Ctrl;
  late final TextEditingController _genCtrl;
  late final TextEditingController _s5Ctrl;
  late final TextEditingController _s6Ctrl;
  late final TextEditingController _altCtrl;

  @override
  void initState() {
    super.initState();
    final p = widget.partido;
    _localCtrl = TextEditingController(text: p.local);
    _visitanteCtrl = TextEditingController(text: p.visitante);
    _diaHoraCtrl = TextEditingController(text: p.diaHora);
    _lae1Ctrl = TextEditingController(text: '${p.porcentajeLae.p1}');
    _laeXCtrl = TextEditingController(text: '${p.porcentajeLae.pX}');
    _lae2Ctrl = TextEditingController(text: '${p.porcentajeLae.p2}');
    _real1Ctrl = TextEditingController(text: '${p.probabilidadReal.p1}');
    _realXCtrl = TextEditingController(text: '${p.probabilidadReal.pX}');
    _real2Ctrl = TextEditingController(text: '${p.probabilidadReal.p2}');
    _genCtrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.general));
    _s5Ctrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.standar5S));
    _s6Ctrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.standar6S));
    _altCtrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.alternativa));
  }

  @override
  void dispose() {
    _localCtrl.dispose();
    _visitanteCtrl.dispose();
    _diaHoraCtrl.dispose();
    _lae1Ctrl.dispose();
    _laeXCtrl.dispose();
    _lae2Ctrl.dispose();
    _real1Ctrl.dispose();
    _realXCtrl.dispose();
    _real2Ctrl.dispose();
    _genCtrl.dispose();
    _s5Ctrl.dispose();
    _s6Ctrl.dispose();
    _altCtrl.dispose();
    super.dispose();
  }

  void _save() {
    num parseNum(TextEditingController c, num fallback) =>
        num.tryParse(c.text.trim().replaceAll(',', '.')) ?? fallback;

    final updated = widget.partido.copyWith(
      local: _localCtrl.text.trim(),
      visitante: _visitanteCtrl.text.trim(),
      diaHora: _diaHoraCtrl.text.trim(),
      porcentajeLae: SignosPorcentaje(
        p1: parseNum(_lae1Ctrl, widget.partido.porcentajeLae.p1),
        pX: parseNum(_laeXCtrl, widget.partido.porcentajeLae.pX),
        p2: parseNum(_lae2Ctrl, widget.partido.porcentajeLae.p2),
      ),
      probabilidadReal: SignosPorcentaje(
        p1: parseNum(_real1Ctrl, widget.partido.probabilidadReal.p1),
        pX: parseNum(_realXCtrl, widget.partido.probabilidadReal.pX),
        p2: parseNum(_real2Ctrl, widget.partido.probabilidadReal.p2),
      ),
      pronosticos: {
        EstrategiasJobs.general: _genCtrl.text.trim(),
        EstrategiasJobs.standar5S: _s5Ctrl.text.trim(),
        EstrategiasJobs.standar6S: _s6Ctrl.text.trim(),
        EstrategiasJobs.alternativa: _altCtrl.text.trim(),
      },
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.partido.esPleno15
            ? 'Editar Pleno al 15'
            : 'Editar Partido ${widget.partido.orden}',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _localCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Local',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _visitanteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Visitante',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _diaHoraCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Horario',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _lae1Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'LAE 1',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _laeXCtrl,
                      decoration: const InputDecoration(
                        labelText: 'LAE X',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _lae2Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'LAE 2',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _real1Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Real 1',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _realXCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Real X',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _real2Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Real 2',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _genCtrl,
                      decoration: const InputDecoration(
                        labelText: 'General',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _s5Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Standar-5S',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _s6Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Standar-6S',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _altCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Alternativa',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Aplicar cambios'),
        ),
      ],
    );
  }
}

class _ValidationBanner extends StatelessWidget {
  final bool isError;
  final String title;
  final List<String> items;

  const _ValidationBanner({
    required this.isError,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isError ? Colors.red : Colors.amber;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: isError
                  ? (isDark ? Colors.red.shade200 : Colors.red.shade900)
                  : (isDark ? Colors.amber.shade200 : Colors.amber.shade900),
            ),
          ),
          const SizedBox(height: 4),
          for (final item in items.take(5))
            Text(
              '• $item',
              style: const TextStyle(fontSize: 12),
            ),
          if (items.length > 5)
            Text(
              '... y ${items.length - 5} más.',
              style:
                  const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic),
            ),
        ],
      ),
    );
  }
}

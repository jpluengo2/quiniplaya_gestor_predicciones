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

enum _Fase2Slot {
  jsonOficial,
  txtOficial,
}

/// Fase 2: Sellado de la Apuesta Definitiva «Oficial» (`04_oficial/`).
/// - Importa únicamente `oficial.json` y `reduccion_Oficial.txt` (rechaza `.md`).
/// - Cabecera simplificada de 2 iconos clicables para inspeccionar ambos ficheros.
/// - Valida aritmética a 0,75 €/apuesta, exactitud de líneas == `totalApuestas`
///   y coherencia signo a signo entre `oficial.json` y `reduccion_Oficial.txt`.
class ImportOficialDialog extends StatefulWidget {
  final JornadaModel jornada;

  const ImportOficialDialog({super.key, required this.jornada});

  @override
  State<ImportOficialDialog> createState() => _ImportOficialDialogState();
}

class _ImportOficialDialogState extends State<ImportOficialDialog> {
  final TextEditingController _sistemaCtrl = TextEditingController();
  final TextEditingController _apuestasCtrl = TextEditingController();
  final TextEditingController _inversionCtrl = TextEditingController();
  final TextEditingController _pleno15Ctrl = TextEditingController();
  final ScrollController _tableScrollCtrl = ScrollController();
  final ScrollController _txtScrollCtrl = ScrollController();

  _Fase2Slot _activeSlot = _Fase2Slot.jsonOficial;

  ApuestaOficial? _apuestaDraft;
  String? _jsonSourceLabel;
  List<String> _jsonErrors = const [];
  List<String> _jsonWarnings = const [];

  String? _rawTxtContent;
  String? _txtSourceLabel;
  ReduccionParseResult? _txtParsed;

  String? _globalError;
  bool _isSaving = false;

  @override
  void dispose() {
    _sistemaCtrl.dispose();
    _apuestasCtrl.dispose();
    _inversionCtrl.dispose();
    _pleno15Ctrl.dispose();
    _tableScrollCtrl.dispose();
    _txtScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    final parser = context.read<QuiniplayaProvider>().parser;
    final result = await FilePicker.platform.pickFiles(
      dialogTitle:
          'Seleccionar JSON de apuesta Oficial (.json) y reducción (.txt)',
      type: FileType.custom,
      allowedExtensions: const ['json', 'txt', 'md'],
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;

    var nextApuesta = _apuestaDraft;
    var nextJsonSource = _jsonSourceLabel;
    var nextJsonErrors = List<String>.from(_jsonErrors);
    var nextJsonWarnings = List<String>.from(_jsonWarnings);
    var nextRawTxt = _rawTxtContent;
    var nextTxtSource = _txtSourceLabel;
    String? errMsg;

    for (final pf in result.files) {
      final path = pf.path;
      if (path == null) continue;
      final name = p.basename(path);
      final ext = p.extension(name).toLowerCase();

      if (ext == '.md') {
        errMsg =
            'La Fase 2 (04_oficial/) solo admite el JSON oficial y el archivo .txt de reducidas (no archivos .md).';
        continue;
      }

      final content = await File(path).readAsString();
      if (ext == '.json') {
        final parsed = parser.parseApuestaOficialJson(
          content,
          jornadaObjetivo: widget.jornada,
        );
        nextApuesta = parsed.apuesta;
        nextJsonSource = name;
        nextJsonErrors = List<String>.from(parsed.errors);
        nextJsonWarnings = List<String>.from(parsed.warnings);
      } else if (ext == '.txt') {
        nextRawTxt = content;
        nextTxtSource = name;
      }
    }

    if (!mounted) return;
    setState(() {
      _apuestaDraft = nextApuesta;
      _jsonSourceLabel = nextJsonSource;
      _jsonErrors = nextJsonErrors;
      _jsonWarnings = nextJsonWarnings;
      _syncControllersFromDraft();
      _rawTxtContent = nextRawTxt;
      _txtSourceLabel = nextTxtSource;
      _revalidateTxt(parser);
      _globalError = errMsg;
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
    var nextApuesta = _apuestaDraft;
    var nextJsonSource = _jsonSourceLabel;
    var nextJsonErrors = List<String>.from(_jsonErrors);
    var nextJsonWarnings = List<String>.from(_jsonWarnings);
    var nextRawTxt = _rawTxtContent;
    var nextTxtSource = _txtSourceLabel;

    final extractedJson = parser.extractJsonBlock(raw);
    if (extractedJson.startsWith('{') && extractedJson.endsWith('}')) {
      final parsed = parser.parseApuestaOficialJson(
        raw,
        jornadaObjetivo: widget.jornada,
      );
      nextApuesta = parsed.apuesta;
      nextJsonSource = 'Portapapeles';
      nextJsonErrors = List<String>.from(parsed.errors);
      nextJsonWarnings = List<String>.from(parsed.warnings);
      loadedSomething = true;
    }

    final txtBlocks = parser.extractReduccionBlocks(raw);
    if (txtBlocks.isNotEmpty) {
      final chosen = txtBlocks.firstWhere(
        (b) =>
            parser.detectEstrategiaFromName(b.suggestedName) ==
            EstrategiasJobs.oficial,
        orElse: () => txtBlocks.first,
      );
      nextRawTxt = chosen.content;
      nextTxtSource = 'Portapapeles (${chosen.suggestedName})';
      loadedSomething = true;
    }

    setState(() {
      if (!loadedSomething) {
        _globalError =
            'No se detectó un JSON de apuesta Oficial ni un bloque .txt de reducción en el portapapeles.';
        return;
      }
      _apuestaDraft = nextApuesta;
      _jsonSourceLabel = nextJsonSource;
      _jsonErrors = nextJsonErrors;
      _jsonWarnings = nextJsonWarnings;
      _syncControllersFromDraft();
      _rawTxtContent = nextRawTxt;
      _txtSourceLabel = nextTxtSource;
      _revalidateTxt(parser);
      _globalError = null;
    });
  }

  void _syncControllersFromDraft() {
    final d = _apuestaDraft;
    if (d == null) return;
    _sistemaCtrl.text = d.sistema;
    _apuestasCtrl.text = d.totalApuestas > 0 ? '${d.totalApuestas}' : '';
    _inversionCtrl.text = d.inversionEuros.toStringAsFixed(2);
    _pleno15Ctrl.text = d.pleno15;
  }

  void _revalidateTxt(ImportParserService parser) {
    if (_rawTxtContent == null) {
      _txtParsed = null;
      return;
    }
    _txtParsed = parser.validateReduccionOficialContraJson(
      fileName: _txtSourceLabel ?? 'reduccion_Oficial.txt',
      content: _rawTxtContent!,
      apuestaOficial: _apuestaDraft,
    );
  }

  void _syncMetaAndRevalidate() {
    final current = _apuestaDraft;
    if (current == null) return;
    final parser = context.read<QuiniplayaProvider>().parser;

    final updated = current.copyWith(
      sistema: _sistemaCtrl.text.trim(),
      totalApuestas: int.tryParse(_apuestasCtrl.text.trim()) ?? 0,
      inversionEuros:
          double.tryParse(_inversionCtrl.text.trim().replaceAll(',', '.')) ??
              0.0,
      pleno15: _pleno15Ctrl.text.trim().toUpperCase(),
    );

    final val = parser.validateApuestaOficial(
      updated,
      jornadaObjetivo: widget.jornada,
    );

    setState(() {
      _apuestaDraft = updated;
      _jsonErrors = List<String>.from(val.errors);
      _jsonWarnings = List<String>.from(val.warnings);
      _revalidateTxt(parser);
    });
  }

  Future<void> _editSigno(int index) async {
    final current = _apuestaDraft;
    if (current == null || index < 0 || index >= current.pronosticos.length) {
      return;
    }
    final pron = current.pronosticos[index];
    final partido = index < widget.jornada.partidos.length
        ? widget.jornada.partidos[index]
        : null;
    final edited = await showDialog<String>(
      context: context,
      builder: (ctx) => _EditOficialSignoDialog(
        orden: pron.orden,
        encuentro: partido != null
            ? '${partido.local} - ${partido.visitante}'
            : 'Partido ${pron.orden}',
        signosActuales: pron.signos,
      ),
    );
    if (edited == null || !mounted) return;

    final nextList = List<PronosticoOficial>.from(current.pronosticos);
    nextList[index] = pron.copyWith(signos: edited.trim().toUpperCase());
    final updated = current.copyWith(pronosticos: nextList);
    final parser = context.read<QuiniplayaProvider>().parser;
    final val = parser.validateApuestaOficial(
      updated,
      jornadaObjetivo: widget.jornada,
    );

    setState(() {
      _apuestaDraft = updated;
      _jsonErrors = List<String>.from(val.errors);
      _jsonWarnings = List<String>.from(val.warnings);
      _revalidateTxt(parser);
    });
  }

  bool get _isJsonReady => _apuestaDraft != null && _jsonErrors.isEmpty;
  bool get _isTxtReady => _txtParsed != null && _txtParsed!.isValid;
  bool get _canConfirm => !_isSaving && _isJsonReady && _isTxtReady;

  Future<void> _confirmAndSeal() async {
    if (!_canConfirm) return;
    setState(() {
      _isSaving = true;
      _globalError = null;
    });

    try {
      final provider = context.read<QuiniplayaProvider>();
      final updated = await provider.confirmarFase2Oficial(
        jornada: widget.jornada,
        apuestaOficial: _apuestaDraft!,
        lineasOficial: _txtParsed!.lineasValidas,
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
    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.verified_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '2. Fase 2: Sellado Apuesta Oficial · ${widget.jornada.etiquetaCorta}',
                ),
                Text(
                  'Guarda en 04_oficial/ (oficial.json + reduccion_Oficial.txt · sin .md)',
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
                  label: const Text('Seleccionar .json y .txt'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                  label: const Text('Pegar desde portapapeles'),
                ),
                if (_apuestaDraft != null)
                  Chip(
                    avatar: const Icon(Icons.verified_outlined, size: 16),
                    label: Text(_apuestaDraft!.resumenCorto),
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

            // --- CABECERA DE 2 ICONOS CLICABLES (JSON OFICIAL + TXT OFICIAL) ---
            Row(
              children: [
                Expanded(
                  child: _OficialSlotCard(
                    icon: Icons.data_object_rounded,
                    title: 'JSON Apuesta Oficial',
                    subtitle: _apuestaDraft == null
                        ? 'Pendiente'
                        : (_jsonErrors.isEmpty
                            ? '${_apuestaDraft!.sistema} · ${_apuestaDraft!.totalApuestas} ap. · OK'
                            : '${_jsonErrors.length} error(es)'),
                    isLoaded: _apuestaDraft != null,
                    isValid: _isJsonReady,
                    isSelected: _activeSlot == _Fase2Slot.jsonOficial,
                    onTap: () =>
                        setState(() => _activeSlot = _Fase2Slot.jsonOficial),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _OficialSlotCard(
                    icon: Icons.table_rows_outlined,
                    title: 'TXT Reducción Oficial',
                    subtitle: _txtParsed == null
                        ? 'Pendiente'
                        : (_txtParsed!.isValid
                            ? '${_txtParsed!.numeroLineas} ap. · ${euroFmt.format(_txtParsed!.costeEstimadoEuros)} · Coherente'
                            : '${_txtParsed!.errors.length} error(es)'),
                    isLoaded: _txtParsed != null,
                    isValid: _isTxtReady,
                    isSelected: _activeSlot == _Fase2Slot.txtOficial,
                    onTap: () =>
                        setState(() => _activeSlot = _Fase2Slot.txtOficial),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // --- VISOR DEL ICONO ACTIVO ---
            Expanded(
              child: _activeSlot == _Fase2Slot.jsonOficial
                  ? _buildJsonOficialViewer(context, theme, isDark)
                  : _buildTxtOficialViewer(context, theme, euroFmt, isDark),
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
              : const Icon(Icons.verified_outlined, size: 18),
          label: const Text('Confirmar y sellar Fase 2 (Oficial)'),
        ),
      ],
    );
  }

  Widget _buildJsonOficialViewer(
    BuildContext context,
    ThemeData theme,
    bool isDark,
  ) {
    if (_apuestaDraft == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.verified_outlined,
              size: 46,
              color: theme.colorScheme.primary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 10),
            const Text(
              'Selecciona los archivos oficial.json + reduccion_Oficial.txt o pega la respuesta del Prompt 2.',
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
            Expanded(
              flex: 2,
              child: TextField(
                controller: _sistemaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Sistema (ej. 5S-7D-2T)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncMetaAndRevalidate(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _apuestasCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Apuestas',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncMetaAndRevalidate(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _inversionCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Inversión (€)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncMetaAndRevalidate(),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _pleno15Ctrl,
                decoration: const InputDecoration(
                  labelText: 'Pleno al 15',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _syncMetaAndRevalidate(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_jsonErrors.isNotEmpty)
          _OficialBanner(
            isError: true,
            title: 'Errores en JSON Oficial (${_jsonErrors.length})',
            items: _jsonErrors,
          ),
        if (_jsonWarnings.isNotEmpty)
          _OficialBanner(
            isError: false,
            title: 'Avisos (${_jsonWarnings.length})',
            items: _jsonWarnings,
          ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Scrollbar(
              controller: _tableScrollCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _tableScrollCtrl,
                child: DataTable(
                  headingRowHeight: 34,
                  dataRowMinHeight: 32,
                  dataRowMaxHeight: 38,
                  columns: const [
                    DataColumn(label: Text('Nº')),
                    DataColumn(label: Text('Encuentro')),
                    DataColumn(label: Text('Signos Oficial')),
                    DataColumn(label: Text('Editar')),
                  ],
                  rows: [
                    for (var i = 0; i < _apuestaDraft!.pronosticos.length; i++)
                      DataRow(
                        cells: [
                          DataCell(Text('${_apuestaDraft!.pronosticos[i].orden}')),
                          DataCell(
                            Text(
                              i < widget.jornada.partidos.length
                                  ? '${widget.jornada.partidos[i].local} - ${widget.jornada.partidos[i].visitante}'
                                  : 'Partido ${_apuestaDraft!.pronosticos[i].orden}',
                            ),
                          ),
                          DataCell(
                            Text(
                              _apuestaDraft!.pronosticos[i].signos,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip:
                                  'Editar signo partido ${_apuestaDraft!.pronosticos[i].orden}',
                              onPressed: () => _editSigno(i),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    DataRow(
                      color: WidgetStateProperty.all(
                        isDark
                            ? const Color(0xFF2B2410)
                            : const Color(0xFFFFFBEB),
                      ),
                      cells: [
                        const DataCell(
                          Text('P15',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        DataCell(
                          Text(
                            widget.jornada.partidos.length >= 15
                                ? '${widget.jornada.partidos[14].local} - ${widget.jornada.partidos[14].visitante}'
                                : 'Pleno al 15',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataCell(
                          Text(
                            _apuestaDraft!.pleno15.isEmpty
                                ? '—'
                                : _apuestaDraft!.pleno15,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const DataCell(Text('Editable arriba')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTxtOficialViewer(
    BuildContext context,
    ThemeData theme,
    NumberFormat euroFmt,
    bool isDark,
  ) {
    final parsed = _txtParsed;
    if (parsed == null) {
      return const Center(
        child: Text(
          'Archivo reduccion_Oficial.txt pendiente.\nSelecciónalo o pega la respuesta del Prompt 2.',
          textAlign: TextAlign.center,
        ),
      );
    }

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
                    'Oficial · ${parsed.numeroLineas} apuestas (${euroFmt.format(parsed.costeEstimadoEuros)})  →  04_oficial/${widget.jornada.filePrefix}_reduccion_Oficial.txt',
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
                  for (final err in parsed.errors.take(8))
                    Text(
                      '• $err',
                      style: TextStyle(
                        fontSize: 12,
                        color:
                            isDark ? Colors.red.shade200 : Colors.red.shade900,
                      ),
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

class _OficialSlotCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isLoaded;
  final bool isValid;
  final bool isSelected;
  final VoidCallback onTap;

  const _OficialSlotCard({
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

class _EditOficialSignoDialog extends StatefulWidget {
  final int orden;
  final String encuentro;
  final String signosActuales;

  const _EditOficialSignoDialog({
    required this.orden,
    required this.encuentro,
    required this.signosActuales,
  });

  @override
  State<_EditOficialSignoDialog> createState() =>
      _EditOficialSignoDialogState();
}

class _EditOficialSignoDialogState extends State<_EditOficialSignoDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.signosActuales);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Editar partido ${widget.orden} (Oficial)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.encuentro),
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            decoration: const InputDecoration(
              labelText: 'Signos (1, X, 2, 1X, 12, X2, 1X2)',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}

class _OficialBanner extends StatelessWidget {
  final bool isError;
  final String title;
  final List<String> items;

  const _OficialBanner({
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
            Text('• $item', style: const TextStyle(fontSize: 12)),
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

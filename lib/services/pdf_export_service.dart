import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/jornada_model.dart';
import '../ui/widgets/quiniela_boleto_grid.dart';
import 'auditoria_txt_service.dart';

/// Servicio de exportación nativa a PDF para el menú «Descargas»:
/// 1) PDF del Boleto Maestro (estilo visual SELAE + escrutinio al mismo ancho)
/// 2) PDF del Informe de Predicción (SIN archivos .txt de reducidas ni sus datos)
/// 3) PDF del Informe de Auditoría Post-Jornada (balance + boleto visual con goles + cruce + informe)
class PdfExportService {
  static final PdfColor _coral = PdfColor.fromHex('#D9534F');
  static final PdfColor _coralLight = PdfColor.fromHex('#E27D7D');
  static final PdfColor _navy = PdfColor.fromHex('#1E3A8A');
  static final PdfColor _blueSoft = PdfColor.fromHex('#EFF6FF');
  static final PdfColor _greenFill = PdfColor.fromHex('#16A34A');
  static final PdfColor _greenSoft = PdfColor.fromHex('#DCFCE7');
  static final PdfColor _redFill = PdfColor.fromHex('#DC2626');
  static final PdfColor _grayHeader = PdfColor.fromHex('#F1F5F9');
  static final PdfColor _oficialSoft = PdfColor.fromHex('#E0F2FE');
  static final PdfColor _oficialSecondary = PdfColor.fromHex('#BAE6FD');
  static final PdfColor _oficialFill = PdfColor.fromHex('#0EA5E9');
  static final PdfColor _oficialBorder = PdfColor.fromHex('#0284C7');
  static final PdfColor _oficialText = PdfColor.fromHex('#0369A1');

  Future<pw.ThemeData> _loadTheme() async {
    try {
      final regularFile = File(r'C:\Windows\Fonts\arial.ttf');
      final boldFile = File(r'C:\Windows\Fonts\arialbd.ttf');
      final italicFile = File(r'C:\Windows\Fonts\ariali.ttf');
      if (await regularFile.exists() && await boldFile.exists()) {
        final regularBytes = await regularFile.readAsBytes();
        final boldBytes = await boldFile.readAsBytes();
        final italicBytes = await italicFile.exists()
            ? await italicFile.readAsBytes()
            : regularBytes;
        return pw.ThemeData.withFont(
          base: pw.Font.ttf(ByteData.sublistView(regularBytes)),
          bold: pw.Font.ttf(ByteData.sublistView(boldBytes)),
          italic: pw.Font.ttf(ByteData.sublistView(italicBytes)),
          boldItalic: pw.Font.ttf(ByteData.sublistView(boldBytes)),
        );
      }
    } catch (_) {
      // Respaldo estándar en entornos sin fuentes Windows
    }
    return pw.ThemeData.withFont(
      base: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
    );
  }

  /// Limpia emojis o glifos sin soporte en fuentes de texto plano.
  String _cleanText(String raw) {
    return raw
        .replaceAll('✅', '[OK]')
        .replaceAll('❌', '[X]')
        .replaceAll('✓', '[OK]')
        .replaceAll('✗', '[X]')
        .replaceAll('→', '->')
        .replaceAll('↑', '+')
        .replaceAll('↓', '-')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('«', '"')
        .replaceAll('»', '"')
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('€', 'EUR');
  }

  /// 1) Genera el PDF del Boleto Maestro (A4 Horizontal).
  Future<Uint8List> buildBoletoMaestroPdf(JornadaModel jornada) async {
    final theme = await _loadTheme();
    final doc = pw.Document(theme: theme);
    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: 'EUR',
      decimalDigits: 2,
    );
    final intFmt = NumberFormat.decimalPattern('es_ES');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          _buildPdfHeaderBanner(
            title: 'LA QUINIPLAYA - BOLETO MAESTRO',
            subtitle:
                'Jornada ${jornada.numeroJornada} · ${jornada.fechas} · ${jornada.temporada}'
                '${jornada.tieneOficial ? ' · Oficial: ${jornada.apuestaOficial!.resumenCorto}' : ''}',
            accent: _navy,
          ),
          pw.SizedBox(height: 12),
          _buildVisualBoletoPdfTable(
            jornada: jornada,
            showHorario: true,
            showPorcentajes: true,
          ),
          if (jornada.tieneResultados &&
              jornada.escrutinio != null &&
              jornada.escrutinio!.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text(
              'Escrutinio Oficial SELAE',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.5),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: _blueSoft),
                  children: [
                    _pdfCell('Categoría', bold: true),
                    _pdfCell(
                      'Acertantes',
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                    _pdfCell('Premio', bold: true, align: pw.TextAlign.right),
                  ],
                ),
                for (final cat in jornada.escrutinio!)
                  pw.TableRow(
                    children: [
                      _pdfCell(_cleanText(cat.categoria)),
                      _pdfCell(
                        intFmt.format(cat.acertantes),
                        align: pw.TextAlign.right,
                      ),
                      _pdfCell(
                        euroFmt.format(cat.premioEuros),
                        bold: cat.premioEuros > 0,
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  /// 2) Genera el PDF del Informe de Predicción (A4 Vertical).
  /// Por especificación 3.c, NO se incluyen los archivos `.txt` de reducidas ni sus columnas.
  Future<Uint8List> buildPrediccionPdf({
    required JornadaModel jornada,
    required String markdown,
  }) async {
    final theme = await _loadTheme();
    final doc = pw.Document(theme: theme);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          _buildPdfHeaderBanner(
            title: 'LA QUINIPLAYA - INFORME DE PREDICCION',
            subtitle:
                'Jornada ${jornada.numeroJornada} · ${jornada.fechas} · ${jornada.temporada}',
            accent: PdfColor.fromHex('#0F766E'),
          ),
          pw.SizedBox(height: 12),
          ..._markdownToPdfWidgets(markdown),
        ],
      ),
    );

    return doc.save();
  }

  /// 3) Genera el PDF del Informe de Auditoría Post-Jornada (A4 Vertical).
  Future<Uint8List> buildAuditoriaPdf({
    required JornadaModel jornada,
    required String markdown,
    required List<AuditoriaCruzadaResultado> auditoriaCruzada,
  }) async {
    final theme = await _loadTheme();
    final doc = pw.Document(theme: theme);
    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: 'EUR',
      decimalDigits: 2,
    );
    final marcadores =
        QuinielaBoletoGrid.extractMarcadoresFromAuditoriaMd(markdown);
    final remainingMd =
        QuinielaBoletoGrid.stripSection1FromAuditoriaMd(markdown);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          _buildPdfHeaderBanner(
            title: 'LA QUINIPLAYA - AUDITORIA POST-JORNADA',
            subtitle:
                'Jornada ${jornada.numeroJornada} · ${jornada.fechas} · ${jornada.temporada}',
            accent: PdfColor.fromHex('#9A3412'),
          ),
          if (jornada.balanceOficial != null) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: _oficialSoft,
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(color: _oficialBorder, width: 0.7),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  _pdfMetric(
                    'Inversión Oficial',
                    euroFmt.format(jornada.balanceOficial!.inversionEuros),
                  ),
                  _pdfMetric(
                    'Premios Oficial',
                    euroFmt.format(jornada.balanceOficial!.premiosEuros),
                  ),
                  _pdfMetric(
                    'Beneficio Oficial',
                    euroFmt.format(jornada.balanceOficial!.beneficioEuros),
                  ),
                  _pdfMetric(
                    'ROI Oficial',
                    '${jornada.balanceOficial!.roiPorcentaje.toStringAsFixed(2)}%',
                  ),
                ],
              ),
            ),
          ],
          pw.SizedBox(height: 12),
          pw.Text(
            '1. Validación de las 5 Estrategias frente al Resultado Real',
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.SizedBox(height: 6),
          _buildVisualBoletoPdfTable(
            jornada: jornada,
            showHorario: false,
            showPorcentajes: false,
            marcadoresPorOrden: marcadores,
          ),
          if (auditoriaCruzada.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text(
              'Verificación Local Cruzada (.txt frente a resultados · ${auditoriaCruzada.length} estrategias)',
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: _grayHeader),
                  children: [
                    _pdfCell('Estrategia', bold: true),
                    _pdfCell('Apuestas', bold: true, align: pw.TextAlign.right),
                    _pdfCell('14/13/12/11/10', bold: true),
                    _pdfCell('Premios', bold: true, align: pw.TextAlign.right),
                    _pdfCell('ROI', bold: true, align: pw.TextAlign.right),
                  ],
                ),
                for (final item in auditoriaCruzada)
                  pw.TableRow(
                    decoration: item.esOficial
                        ? pw.BoxDecoration(color: _oficialSoft)
                        : null,
                    children: [
                      _pdfCell(
                        item.estrategia,
                        bold: true,
                        color: item.esOficial ? _oficialText : null,
                      ),
                      _pdfCell(
                        '${item.totalApuestas}',
                        align: pw.TextAlign.right,
                      ),
                      _pdfCell(
                        '${item.aciertosPorCategoria[14] ?? 0} / '
                        '${item.aciertosPorCategoria[13] ?? 0} / '
                        '${item.aciertosPorCategoria[12] ?? 0} / '
                        '${item.aciertosPorCategoria[11] ?? 0} / '
                        '${item.aciertosPorCategoria[10] ?? 0}',
                      ),
                      _pdfCell(
                        euroFmt.format(item.premiosCalculados),
                        align: pw.TextAlign.right,
                      ),
                      _pdfCell(
                        '${item.roiCalculado >= 0 ? '+' : ''}${item.roiCalculado.toStringAsFixed(2)}%',
                        bold: true,
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
              ],
            ),
          ],
          pw.SizedBox(height: 12),
          ..._markdownToPdfWidgets(remainingMd),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildPdfHeaderBanner({
    required String title,
    required String subtitle,
    required PdfColor accent,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: pw.BoxDecoration(
        color: accent,
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            _cleanText(title),
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.Text(
            _cleanText(subtitle),
            style: const pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9.5,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfMetric(String label, String value) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
  }

  pw.Widget _buildVisualBoletoPdfTable({
    required JornadaModel jornada,
    required bool showHorario,
    required bool showPorcentajes,
    Map<int, String>? marcadoresPorOrden,
  }) {
    final hasResults = jornada.tieneResultados;
    final estrategias = jornada.estrategiasVisibles;
    final rows = <pw.TableRow>[];

    rows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(color: _blueSoft),
        children: [
          _pdfCell('Nº', bold: true, align: pw.TextAlign.center),
          _pdfCell('Encuentro', bold: true),
          if (showHorario)
            _pdfCell('Hora', bold: true, align: pw.TextAlign.center),
          if (marcadoresPorOrden != null)
            _pdfCell('Goles', bold: true, align: pw.TextAlign.center),
          _pdfCell('REAL', bold: true, align: pw.TextAlign.center),
          for (final est in estrategias)
            est == EstrategiasJobs.oficial
                ? pw.Container(
                    color: _oficialSecondary,
                    child: _pdfCell(
                      EstrategiasJobs.etiquetaColumna(est),
                      bold: true,
                      align: pw.TextAlign.center,
                      color: _oficialText,
                    ),
                  )
                : _pdfCell(
                    EstrategiasJobs.etiquetaColumna(est),
                    bold: true,
                    align: pw.TextAlign.center,
                  ),
          if (showPorcentajes) ...[
            _pdfCell('% LAE (1/X/2)', bold: true, align: pw.TextAlign.center),
            _pdfCell('% REAL (1/X/2)', bold: true, align: pw.TextAlign.center),
          ],
        ],
      ),
    );

    for (final pItem in jornada.partidos) {
      final res = jornada.resultadoDeOrden(pItem.orden);
      final isP15 = pItem.esPleno15;
      final marcador = marcadoresPorOrden?[pItem.orden] ??
          (isP15 ? (res?.marcadorPleno15 ?? '') : '');

      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: (pItem.orden == 4 ||
                    pItem.orden == 8 ||
                    pItem.orden == 11 ||
                    pItem.orden == 14)
                ? PdfColors.white
                : PdfColors.white,
          ),
          children: [
            _pdfCell(
              '${pItem.orden}',
              bold: true,
              align: pw.TextAlign.center,
              color: _navy,
            ),
            _pdfCell(
              _cleanText('${pItem.local} - ${pItem.visitante}'),
              bold: isP15,
              color: _navy,
            ),
            if (showHorario)
              _pdfCell(
                _cleanText(pItem.diaHora),
                align: pw.TextAlign.center,
                fontSize: 7.5,
              ),
            if (marcadoresPorOrden != null)
              _pdfCell(
                marcador.isEmpty ? '-' : marcador,
                bold: true,
                align: pw.TextAlign.center,
              ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(2.5),
              child: isP15
                  ? _pdfPleno15Boxes(
                      marcador: hasResults ? (res?.marcadorPleno15 ?? '') : '',
                      isRealColumn: true,
                    )
                  : _pdf1X2Boxes(
                      pronostico: hasResults ? (res?.signo ?? '') : '',
                      isRealColumn: true,
                    ),
            ),
            for (final est in estrategias)
              pw.Container(
                color: est == EstrategiasJobs.oficial ? _oficialSoft : null,
                padding: const pw.EdgeInsets.all(2.0),
                child: isP15
                    ? _pdfPleno15Boxes(
                        marcador: jornada.pronosticoEfectivo(pItem, est),
                        resultadoReal: hasResults ? res?.marcadorPleno15 : null,
                        isRealColumn: false,
                        isOficialColumn: est == EstrategiasJobs.oficial,
                      )
                    : _pdf1X2Boxes(
                        pronostico: jornada.pronosticoEfectivo(pItem, est),
                        signoReal: hasResults ? res?.signo : null,
                        isRealColumn: false,
                        isOficialColumn: est == EstrategiasJobs.oficial,
                      ),
              ),
            if (showPorcentajes) ...[
              _pdfCell(
                '${pItem.porcentajeLae.p1} / ${pItem.porcentajeLae.pX} / ${pItem.porcentajeLae.p2}',
                align: pw.TextAlign.center,
                fontSize: 8,
              ),
              _pdfCell(
                '${pItem.probabilidadReal.p1} / ${pItem.probabilidadReal.pX} / ${pItem.probabilidadReal.p2}',
                align: pw.TextAlign.center,
                fontSize: 8,
              ),
            ],
          ],
        ),
      );
    }

    if (hasResults) {
      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: _grayHeader),
          children: [
            _pdfCell('TOT', bold: true, align: pw.TextAlign.center),
            _pdfCell('Aciertos base (1-14) + P15', bold: true),
            if (showHorario) _pdfCell(''),
            if (marcadoresPorOrden != null) _pdfCell(''),
            _pdfCell('14+P15', bold: true, align: pw.TextAlign.center),
            for (final est in estrategias)
              pw.Container(
                color:
                    est == EstrategiasJobs.oficial ? _oficialSecondary : null,
                child: _pdfCell(
                  '${jornada.aciertosBaseDe(est) ?? 0}/14'
                  '${(jornada.aciertaPleno15De(est) ?? false) ? ' +P15' : ''}',
                  bold: true,
                  align: pw.TextAlign.center,
                  color: est == EstrategiasJobs.oficial ? _oficialText : null,
                ),
              ),
            if (showPorcentajes) ...[
              _pdfCell(''),
              _pdfCell(''),
            ],
          ],
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: _coralLight, width: 0.6),
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: rows,
    );
  }

  pw.Widget _pdf1X2Boxes({
    required String pronostico,
    String? signoReal,
    required bool isRealColumn,
    bool isOficialColumn = false,
  }) {
    final cleanPron = pronostico.trim().toUpperCase();
    final cleanReal = signoReal?.trim().toUpperCase();
    final hasEval = !isRealColumn && cleanReal != null && cleanReal.isNotEmpty;
    final hit = hasEval && cleanPron.contains(cleanReal);
    final borderCol = isOficialColumn ? _oficialBorder : _coral;

    return pw.Container(
      width: 54,
      height: 15,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: borderCol, width: 0.7),
      ),
      child: pw.Row(
        children: [
          for (var i = 0; i < 3; i++)
            pw.Expanded(
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  color: _boxColor(
                    const ['1', 'X', '2'][i],
                    cleanPron,
                    cleanReal,
                    isRealColumn,
                    isOficialColumn,
                    hasEval,
                    hit,
                  ),
                  border: i > 0
                      ? pw.Border(
                          left: pw.BorderSide(color: borderCol, width: 0.5),
                        )
                      : null,
                ),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  const ['1', 'X', '2'][i],
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    fontWeight: cleanPron.contains(const ['1', 'X', '2'][i])
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                    color: _boxTextColor(
                      const ['1', 'X', '2'][i],
                      cleanPron,
                      cleanReal,
                      isRealColumn,
                      isOficialColumn,
                      hasEval,
                      hit,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  PdfColor? _boxColor(
    String sign,
    String pron,
    String? real,
    bool isRealCol,
    bool isOficialCol,
    bool hasEval,
    bool hit,
  ) {
    if (!pron.contains(sign)) return null;
    if (isRealCol) return _navy;
    if (!hasEval) return isOficialCol ? _oficialFill : _redFill;
    if (hit && sign == real) return isOficialCol ? _oficialFill : _greenFill;
    if (hit) return isOficialCol ? _oficialSecondary : _greenSoft;
    return _redFill;
  }

  PdfColor _boxTextColor(
    String sign,
    String pron,
    String? real,
    bool isRealCol,
    bool isOficialCol,
    bool hasEval,
    bool hit,
  ) {
    if (!pron.contains(sign)) return isOficialCol ? _oficialBorder : _coralLight;
    if (isRealCol || !hasEval) return PdfColors.white;
    if (hit && sign != real) {
      return isOficialCol ? _oficialText : PdfColor.fromHex('#14532D');
    }
    return PdfColors.white;
  }

  pw.Widget _pdfPleno15Boxes({
    required String marcador,
    String? resultadoReal,
    required bool isRealColumn,
    bool isOficialColumn = false,
  }) {
    final clean = marcador.trim().toUpperCase();
    final parts = clean.contains('-') ? clean.split('-') : const ['', ''];
    final home = parts.isNotEmpty ? parts[0].trim() : '';
    final away = parts.length > 1 ? parts[1].trim() : '';
    final hasEval = !isRealColumn &&
        resultadoReal != null &&
        resultadoReal.trim().isNotEmpty;
    final hit = hasEval && clean == resultadoReal.trim().toUpperCase();
    final borderCol = isOficialColumn ? _oficialBorder : _coral;

    pw.Widget row(String target) {
      return pw.Container(
        width: 54,
        height: 11,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: borderCol, width: 0.6),
        ),
        child: pw.Row(
          children: [
            for (var i = 0; i < 4; i++)
              pw.Expanded(
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    color: target == const ['0', '1', '2', 'M'][i]
                        ? (isRealColumn
                            ? _navy
                            : (hasEval
                                ? (hit
                                    ? (isOficialColumn
                                        ? _oficialFill
                                        : _greenFill)
                                    : _redFill)
                                : (isOficialColumn
                                    ? _oficialFill
                                    : _redFill)))
                        : null,
                    border: i > 0
                        ? pw.Border(
                            left: pw.BorderSide(color: borderCol, width: 0.4),
                          )
                        : null,
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    const ['0', '1', '2', 'M'][i],
                    style: pw.TextStyle(
                      fontSize: 6.5,
                      fontWeight: target == const ['0', '1', '2', 'M'][i]
                          ? pw.FontWeight.bold
                          : pw.FontWeight.normal,
                      color: target == const ['0', '1', '2', 'M'][i]
                          ? PdfColors.white
                          : (isOficialColumn ? _oficialBorder : _coralLight),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return pw.Column(
      children: [
        row(home),
        pw.SizedBox(height: 1.5),
        row(away),
      ],
    );
  }

  pw.Widget _pdfCell(
    String text, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
    double fontSize = 8,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

  /// Convierte Markdown GFM (títulos, tablas, listas, separadores, párrafos) a widgets PDF.
  List<pw.Widget> _markdownToPdfWidgets(String markdown) {
    final widgets = <pw.Widget>[];
    final lines = markdown.split(RegExp(r'\r?\n'));
    var i = 0;

    while (i < lines.length) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        i++;
        continue;
      }

      if (line == '---' || line == '***') {
        widgets.add(pw.Divider(color: PdfColors.grey400, thickness: 0.7));
        i++;
        continue;
      }

      // Tabla Markdown
      if (line.startsWith('|')) {
        final tableLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          tableLines.add(lines[i].trim());
          i++;
        }
        final tableWidget = _buildMarkdownPdfTable(tableLines);
        if (tableWidget != null) {
          widgets.add(pw.SizedBox(height: 4));
          widgets.add(tableWidget);
          widgets.add(pw.SizedBox(height: 8));
        }
        continue;
      }

      if (line.startsWith('# ')) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
            child: pw.Text(
              _stripInlineMd(line.substring(2)),
              style: pw.TextStyle(
                fontSize: 13.5,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
        );
      } else if (line.startsWith('## ')) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8, bottom: 3),
            child: pw.Text(
              _stripInlineMd(line.substring(3)),
              style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#0F766E'),
              ),
            ),
          ),
        );
      } else if (line.startsWith('### ')) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
            child: pw.Text(
              _stripInlineMd(line.substring(4)),
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        );
      } else if (line.startsWith('* ') || line.startsWith('- ')) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 10, bottom: 2.5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('• ', style: const pw.TextStyle(fontSize: 9)),
                pw.Expanded(
                  child: pw.Text(
                    _stripInlineMd(line.substring(2)),
                    style: const pw.TextStyle(fontSize: 9, lineSpacing: 1.8),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(
              _stripInlineMd(line),
              style: const pw.TextStyle(fontSize: 9, lineSpacing: 1.8),
            ),
          ),
        );
      }
      i++;
    }

    return widgets;
  }

  pw.Widget? _buildMarkdownPdfTable(List<String> lines) {
    final parsedRows = <List<String>>[];
    for (final line in lines) {
      final cells = line
          .split('|')
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.isEmpty) continue;
      // Omitir fila separadora | :---: | --- |
      final isSeparator = cells.every(
        (c) => RegExp(r'^:?-{2,}:?$').hasMatch(c),
      );
      if (isSeparator) continue;
      parsedRows.add(cells);
    }
    if (parsedRows.isEmpty) return null;

    final colCount = parsedRows.first.length;
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      children: [
        for (var r = 0; r < parsedRows.length; r++)
          pw.TableRow(
            decoration: r == 0 ? pw.BoxDecoration(color: _grayHeader) : null,
            children: [
              for (var c = 0; c < colCount; c++)
                _pdfCell(
                  c < parsedRows[r].length
                      ? _stripInlineMd(parsedRows[r][c])
                      : '',
                  bold: r == 0,
                  fontSize: 7.5,
                ),
            ],
          ),
      ],
    );
  }

  String _stripInlineMd(String text) {
    return _cleanText(
      text
          .replaceAll('**', '')
          .replaceAll('`', '')
          .replaceAll(RegExp(r'(?<!\w)\*(?!\s)'), '')
          .replaceAll(RegExp(r'(?<!\s)\*(?!\w)'), ''),
    );
  }
}

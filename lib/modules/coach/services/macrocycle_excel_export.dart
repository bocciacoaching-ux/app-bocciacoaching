import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';

/// Resultado de exportar: la ruta del archivo (móvil/escritorio) o `null`
/// cuando el navegador lo descargó directamente (web).
class MacrocycleExportResult {
  final String fileName;
  final String? filePath;
  const MacrocycleExportResult({required this.fileName, this.filePath});

  bool get downloadedInBrowser => filePath == null;
}

/// Exporta un macrociclo a Excel (.xlsx) con el membrete de Boccia Coaching.
///
/// Hoja "Plan anual": membrete de la marca, ficha del macrociclo y la
/// planilla semanal en formato "Macro 2026" (meses, semanas, eventos,
/// etapas, mesociclos, microciclos, pico de rendimiento, escala de carga,
/// distribución de entrenamiento y leyenda).
///
/// Hoja "Resumen": el mismo membrete y tablas de etapas, mesociclos,
/// eventos y microciclos.
///
/// Funciona en web (descarga el archivo) y en móvil/escritorio (lo guarda y
/// devuelve la ruta para abrirlo o compartirlo).
class MacrocycleExcelExport {
  static const xlsxMimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  // ── Colores de la marca ────────────────────────────────────────────
  static const _navy = '#2F536A';
  static const _blue = '#477D9E';
  static const _aqua = '#A9D9DB';
  static const _cream = '#F2F7ED';
  static const _ink = '#2C3A4B';
  static const _muted = '#6D7580';
  static const _line = '#DADEE3';
  static const _zebra = '#F4F6F9';

  static ExcelColor _c(String hex) => ExcelColor.fromHexString(hex);

  /// Genera el archivo y lo guarda (o descarga en web).
  static Future<MacrocycleExportResult> exportToExcel(
    Macrocycle macrocycle, {
    String? coachName,
    String? teamName,
    Map<MesocycleType, TrainingDistribution> mesoDistributions = const {},
  }) async {
    final bytes = buildBytes(macrocycle,
        coachName: coachName, teamName: teamName, mesoDistributions: mesoDistributions);
    final fileName = fileNameFor(macrocycle);
    final path = await saveReportFile(
      Uint8List.fromList(bytes),
      fileName,
      mimeType: xlsxMimeType,
    );
    return MacrocycleExportResult(fileName: fileName, filePath: path);
  }

  static String fileNameFor(Macrocycle m) {
    String clean(String s) => s
        .trim()
        .replaceAll(RegExp(r'[^\wÁÉÍÓÚáéíóúÑñÜü\s-]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    final athlete = clean(m.athleteName);
    return 'Macrociclo_${clean(m.name)}${athlete.isEmpty ? '' : '_$athlete'}_${m.startDate.year}.xlsx';
  }

  /// Bytes del .xlsx (sin guardar).
  static List<int> buildBytes(
    Macrocycle macrocycle, {
    String? coachName,
    String? teamName,
    Map<MesocycleType, TrainingDistribution> mesoDistributions = const {},
  }) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';

    final plan = excel['Plan anual'];
    final summary = excel['Resumen'];
    if (defaultSheet != 'Plan anual' && excel.sheets.containsKey(defaultSheet)) {
      excel.delete(defaultSheet);
    }
    excel.setDefaultSheet('Plan anual');

    final info = _Info(macrocycle, coachName: coachName, teamName: teamName);
    _buildPlanSheet(plan, macrocycle, info, mesoDistributions);
    _buildSummarySheet(summary, macrocycle, info, mesoDistributions);

    return excel.encode() ?? <int>[];
  }

  // ══════════════════════════════════════════════════════════════════
  // MEMBRETE
  // ══════════════════════════════════════════════════════════════════

  /// Dibuja el membrete en las filas 0-8 y devuelve la siguiente fila libre.
  static int _letterhead(Sheet sheet, int lastCol, _Info info, String subtitle) {
    // Fila 0: marca
    _merge(sheet, 0, 0, lastCol, 0);
    _set(sheet, 0, 0, 'BOCCIA COACHING', CellStyle(
      bold: true,
      fontSize: 20,
      fontColorHex: _c('#FFFFFF'),
      backgroundColorHex: _c(_navy),
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    ));
    sheet.setRowHeight(0, 34);

    // Fila 1: subtítulo
    _merge(sheet, 0, 1, lastCol, 1);
    _set(sheet, 0, 1, subtitle, CellStyle(
      italic: true,
      fontSize: 11,
      fontColorHex: _c(_cream),
      backgroundColorHex: _c(_blue),
      verticalAlign: VerticalAlign.Center,
    ));
    sheet.setRowHeight(1, 20);

    // Fila 2: franja aguamarina
    _merge(sheet, 0, 2, lastCol, 2);
    _set(sheet, 0, 2, '', CellStyle(backgroundColorHex: _c(_aqua)));
    sheet.setRowHeight(2, 5);

    // Filas 4-7: ficha en dos columnas
    final mid = (lastCol + 1) ~/ 2;
    final rows = <(String, String, String, String)>[
      ('Macrociclo', info.name, 'Atleta', info.athlete),
      ('Período', info.period, 'Duración', info.duration),
      ('Equipo', info.team, 'Entrenador', info.coach),
      ('Etapas / mesociclos', info.structure, 'Generado', info.generated),
    ];
    final labelStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c(_navy),
      backgroundColorHex: _c(_cream),
      bottomBorder: _border(),
    );
    final valueStyle = CellStyle(
      fontSize: 10,
      fontColorHex: _c(_ink),
      bottomBorder: _border(),
    );
    for (var i = 0; i < rows.length; i++) {
      final r = 4 + i;
      final (l1, v1, l2, v2) = rows[i];
      final labelEnd1 = lastCol >= 13 ? 1 : 0;
      _merge(sheet, 0, r, labelEnd1, r);
      _set(sheet, 0, r, l1, labelStyle);
      _merge(sheet, labelEnd1 + 1, r, mid - 1, r);
      _set(sheet, labelEnd1 + 1, r, v1, valueStyle);
      final labelEnd2 = lastCol >= 13 ? mid + 1 : mid;
      _merge(sheet, mid, r, labelEnd2, r);
      _set(sheet, mid, r, l2, labelStyle);
      _merge(sheet, labelEnd2 + 1, r, lastCol, r);
      _set(sheet, labelEnd2 + 1, r, v2, valueStyle);
      sheet.setRowHeight(r, 18);
    }

    sheet.headerFooter = HeaderFooter(
      oddHeader: '&L&"-,Bold"BOCCIA COACHING&R${_hf(info.name)} · ${_hf(info.athlete)}',
      oddFooter: '&LGenerado con Boccia Coaching el ${_hf(info.generated)}&RPágina &P de &N',
    );
    return 9;
  }

  /// Pie con la firma de la marca.
  static void _footer(Sheet sheet, int row, int lastCol, _Info info) {
    _merge(sheet, 0, row, lastCol, row);
    _set(sheet, 0, row, '', CellStyle(backgroundColorHex: _c(_aqua)));
    sheet.setRowHeight(row, 4);
    _merge(sheet, 0, row + 1, lastCol, row + 1);
    _set(sheet, 0, row + 1,
        'Documento generado con Boccia Coaching · ${info.generated}',
        CellStyle(italic: true, fontSize: 9, fontColorHex: _c(_muted)));
  }

  // ══════════════════════════════════════════════════════════════════
  // HOJA 1: PLAN ANUAL (formato Macro 2026)
  // ══════════════════════════════════════════════════════════════════

  static void _buildPlanSheet(
    Sheet sheet,
    Macrocycle m,
    _Info info,
    Map<MesocycleType, TrainingDistribution> mesoDistributions,
  ) {
    final micros = m.microcycles;
    final weeks = micros.length;
    const c0 = 1; // columna B = primera semana
    final lastCol = (c0 + weeks - 1) < 13 ? 13 : c0 + weeks - 1;

    var row = _letterhead(sheet, lastCol, info,
        'Planificación deportiva · Plan anual del macrociclo');

    // Título de la planilla
    _merge(sheet, 0, row, lastCol, row);
    _set(sheet, 0, row,
        'MACROCICLO DE BOCCIA ${m.name.toUpperCase()} ${m.startDate.year}',
        CellStyle(
          bold: true,
          fontSize: 13,
          fontColorHex: _c('#FFFFFF'),
          backgroundColorHex: _c(_navy),
          horizontalAlign: HorizontalAlign.Center,
          verticalAlign: VerticalAlign.Center,
        ));
    sheet.setRowHeight(row, 22);
    row++;

    final label = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c(_navy),
      backgroundColorHex: _c(_zebra),
      leftBorder: _border(),
      rightBorder: _border(),
      bottomBorder: _border(),
    );
    CellStyle cell({String? bg, String? fg, bool bold = false, int size = 9}) => CellStyle(
          fontSize: size,
          bold: bold,
          fontColorHex: _c(fg ?? _ink),
          backgroundColorHex: bg == null ? ExcelColor.none : _c(bg),
          horizontalAlign: HorizontalAlign.Center,
          verticalAlign: VerticalAlign.Center,
          leftBorder: _border(),
          rightBorder: _border(),
          bottomBorder: _border(),
        );
    final header = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c('#FFFFFF'),
      backgroundColorHex: _c(_blue),
      horizontalAlign: HorizontalAlign.Center,
      leftBorder: _border('#FFFFFF'),
    );

    // ── Meses ──
    _set(sheet, 0, row, 'Meses', label);
    if (weeks > 0) {
      var start = 0;
      for (var i = 1; i <= weeks; i++) {
        final changed = i == weeks ||
            micros[i].startDate.month != micros[start].startDate.month ||
            micros[i].startDate.year != micros[start].startDate.year;
        if (!changed) continue;
        if (i - 1 > start) _merge(sheet, c0 + start, row, c0 + i - 1, row);
        _set(sheet, c0 + start, row, _monthNames[micros[start].startDate.month - 1], header);
        start = i;
      }
    }
    row++;

    // ── Semanas y fechas ──
    _set(sheet, 0, row, 'Semanas', label);
    _set(sheet, 0, row + 1, 'Fecha inicio', label);
    _set(sheet, 0, row + 2, 'Fecha fin', label);
    for (var i = 0; i < weeks; i++) {
      final current = _isCurrentWeek(micros[i]);
      final bg = current ? _aqua : null;
      _setInt(sheet, c0 + i, row, micros[i].number, cell(bold: true, bg: bg));
      _setInt(sheet, c0 + i, row + 1, micros[i].startDate.day, cell(bg: bg));
      _setInt(sheet, c0 + i, row + 2, micros[i].endDate.day, cell(bg: bg));
    }
    row += 3;

    // ── Eventos ──
    final eventRows = <(String, bool Function(MacrocycleEvent), String, String)>[
      ('Concentraciones / campus', (e) => e.type == EventType.concentracion || e.type == EventType.campus, 'L', '#6366F1'),
      ('Competencias', (e) => e.type == EventType.competencia, 'CN', '#C0392B'),
      ('Evaluaciones COA', (e) => e.type == EventType.evaluacion, 'X', '#0EA5E9'),
      ('Controles técnicos', (e) => e.type == EventType.controlTecnico, 'X', _blue),
      ('Intercambios', (e) => e.type == EventType.intercambio, 'X', '#14B8A6'),
      ('Descanso', (e) => e.type == EventType.descanso, 'D', '#1B9337'),
    ];
    for (final (name, match, mark, color) in eventRows) {
      _set(sheet, 0, row, name, label);
      for (var i = 0; i < weeks; i++) {
        final hit = m.events.any((e) => match(e) && _overlaps(e, micros[i]));
        _set(sheet, c0 + i, row, hit ? mark : '',
            hit ? cell(bold: true, fg: color) : cell());
      }
      row++;
    }

    // ── Etapa ──
    _set(sheet, 0, row, 'Etapa', label);
    for (var i = 0; i < weeks; i++) {
      final type = _periodTypeOf(m, micros[i]);
      _set(sheet, c0 + i, row, _periodAbbrev(micros, i),
          cell(bold: true, bg: _periodHex(type)));
    }
    row++;

    // ── Mesociclo ──
    _set(sheet, 0, row, 'Mesociclo', label);
    for (var i = 0; i < weeks; i++) {
      final meso = _mesoOf(m, micros[i]);
      _set(sheet, c0 + i, row, meso == null ? _mesoAbbrevFromName(micros[i].mesocycleName ?? '') : _mesoAbbrev(meso.type), cell());
    }
    row++;

    // ── Microciclo ──
    _set(sheet, 0, row, 'Microciclo', label);
    for (var i = 0; i < weeks; i++) {
      _set(sheet, c0 + i, row, _microLabel(micros[i].type),
          cell(bg: _microHex(micros[i].type), bold: true));
    }
    row++;

    // ── Pico de rendimiento ──
    _set(sheet, 0, row, 'Pico de rendimiento', label);
    for (var i = 0; i < weeks; i++) {
      final peak = micros[i].hasPeakPerformance || micros[i].type == MicrocycleType.competitivo;
      _set(sheet, c0 + i, row, peak ? '▲' : '',
          peak ? cell(bold: true, fg: '#C0392B', bg: '#FADBD8') : cell());
    }
    row++;

    // ── Escala de carga (barras) ──
    final barPct = <int>[];
    final barHex = <String>[];
    for (final micro in micros) {
      final competition = m.events.any((e) => e.type == EventType.competencia && _overlaps(e, micro));
      if (competition) {
        barPct.add(100);
        barHex.add('#E74C3C');
      } else if (micro.type == MicrocycleType.competitivo || micro.type == MicrocycleType.choque) {
        barPct.add(micro.type == MicrocycleType.competitivo ? 100 : _barPercent(micro.type));
        barHex.add('#EAB308');
      } else {
        barPct.add(_barPercent(micro.type));
        barHex.add(_blue);
      }
    }
    _merge(sheet, 0, row, lastCol, row);
    _set(sheet, 0, row, 'CARGA DE ENTRENAMIENTO', CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c(_navy),
      backgroundColorHex: _c(_cream),
    ));
    row++;
    for (var s = 0; s <= 10; s++) {
      final threshold = (10 - s) * 10;
      _set(sheet, 0, row, '$threshold%',
          CellStyle(fontSize: 8, fontColorHex: _c(_muted), horizontalAlign: HorizontalAlign.Right));
      for (var i = 0; i < weeks; i++) {
        final fill = threshold == 0 ? barPct[i] > 0 : barPct[i] >= threshold;
        _set(sheet, c0 + i, row, '',
            CellStyle(backgroundColorHex: fill ? _c(barHex[i]) : ExcelColor.none,
                leftBorder: _border('#FFFFFF'), rightBorder: _border('#FFFFFF')));
      }
      sheet.setRowHeight(row, 9);
      row++;
    }
    row++;

    // ── Distribución del entrenamiento ──
    _merge(sheet, 0, row, lastCol, row);
    _set(sheet, 0, row, 'DISTRIBUCIÓN DEL ENTRENAMIENTO (%)', CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c(_navy),
      backgroundColorHex: _c(_cream),
    ));
    row++;
    final categories = <(String, String, double Function(TrainingDistribution))>[
      ('FÍSICA GENERAL', '#D6EAF8', (d) => d.fisicaGeneral),
      ('FÍSICA ESPECÍFICA', '#E0E7FF', (d) => d.fisicaEspecial),
      ('TÉCNICA', '#D5F5E3', (d) => d.tecnica),
      ('TÁCTICA', '#FEF9E7', (d) => d.tactica),
      ('TEÓRICA', '#FADBD8', (d) => d.teorica),
      ('PSICOLÓGICA', '#D1F2EB', (d) => d.psicologica),
    ];
    // Fila con el mesociclo de cada semana (los porcentajes salen de su tipo
    // cuando el entrenador definió la distribución por mesociclo).
    _set(sheet, 0, row, 'Tipo de mesociclo', label);
    for (var i = 0; i < weeks; i++) {
      final meso = _mesoOf(m, micros[i]);
      _set(sheet, c0 + i, row, meso == null ? '' : _mesoAbbrev(meso.type),
          cell(bold: true, bg: meso != null && mesoDistributions.containsKey(meso.type) ? '#D5F5E3' : null));
    }
    row++;
    for (final (name, bg, value) in categories) {
      _set(sheet, 0, row, name, CellStyle(
        bold: true,
        fontSize: 9,
        fontColorHex: _c(_ink),
        backgroundColorHex: _c(bg),
        leftBorder: _border(),
        bottomBorder: _border(),
      ));
      for (var i = 0; i < weeks; i++) {
        _set(sheet, c0 + i, row, '${(value(micros[i].trainingDistribution) * 100).round()}%', cell());
      }
      row++;
    }
    final totalStyle = CellStyle(
      bold: true,
      fontSize: 9,
      fontColorHex: _c('#FFFFFF'),
      backgroundColorHex: _c(_navy),
      horizontalAlign: HorizontalAlign.Center,
    );
    _set(sheet, 0, row, 'TOTAL', totalStyle);
    for (var i = 0; i < weeks; i++) {
      _set(sheet, c0 + i, row, '${(micros[i].trainingDistribution.total * 100).round()}%', totalStyle);
    }
    row += 2;

    row = _legend(sheet, row, lastCol);
    _footer(sheet, row + 1, lastCol, info);

    // Anchos
    sheet.setColumnWidth(0, 26);
    for (var col = 1; col <= lastCol; col++) {
      sheet.setColumnWidth(col, col < c0 + weeks ? 6.5 : 9.0);
    }
  }

  /// Leyenda de abreviaturas. Devuelve la siguiente fila libre.
  static int _legend(Sheet sheet, int row, int lastCol) {
    _merge(sheet, 0, row, lastCol, row);
    _set(sheet, 0, row, 'LEYENDA', CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c('#FFFFFF'),
      backgroundColorHex: _c(_blue),
    ));
    row++;

    final heads = ['Etapa', '', 'Meso', '', 'Micro', '', 'LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'Prom.'];
    for (var i = 0; i < heads.length; i++) {
      _set(sheet, i, row, heads[i], CellStyle(
        bold: true,
        fontSize: 9,
        fontColorHex: _c(_navy),
        backgroundColorHex: _c(_zebra),
        horizontalAlign: HorizontalAlign.Center,
      ));
    }
    row++;

    // (etapa, nombre etapa, color etapa, meso, nombre meso, micro, nombre micro, días, promedio)
    final rows = <(String, String, String, String, String, String, String, List<String>, String)>[
      ('TO', 'TRANSICIÓN', '#E3F1F1', 'MR', 'MESOCICLO DE RECUPERACIÓN', 'μ1', 'MICROCICLO INCORPORACIÓN', ['30%', '60%', '30%', '60%', '30%', ''], '42%'),
      ('G1', 'PREPARACIÓN GENERAL', '#DCE7EF', 'MI', 'MESOCICLO DE INCORPORACIÓN', 'μ2', 'MICROCICLO ORDINARIO', ['60%', '30%', '60%', '30%', '60%', ''], '48%'),
      ('E1', 'PREPARACIÓN ESPECIAL', '#D0F1ED', 'MB', 'MESOCICLO DE BASE', 'μ3', 'MICROCICLO ESTABILIZADOR', ['70%', '40%', '70%', '40%', '70%', ''], '58%'),
      ('P1', 'PRECOMPETITIVO', '#D0F1ED', 'ME', 'MESOCICLO DE ESTABILIZACIÓN', 'μ4', 'MICROCICLO DE CHOQUE 1 VOLUMEN', ['80%', '20%', '80%', '20%', '80%', ''], '56%'),
      ('C1', 'COMPETITIVO', '#FADBD8', 'MC', 'MESOCICLO DE CONTROL', 'μ5', 'MICROCICLO DE CHOQUE 2 INTENSIDAD', ['100%', '10%', '100%', '10%', '100%', ''], '64%'),
      ('CN', 'CAMPEONATO NACIONAL', '#FFFFFF', 'MP', 'MESOCICLO PRECOMPETITIVO', 'μ6', 'MICROCICLO DE CHOQUE 3 COMPETENCIA', ['100%', '100%', '100%', '100%', '100%', '100%'], '100%'),
      ('CI', 'CAMPEONATO INTERNACIONAL', '#FFFFFF', 'MCP', 'MESOCICLO COMPETITIVO', 'μ7', 'MICROCICLO DE RECUPERACIÓN', ['70%', '40%', '20%', '70%', '40%', '20%'], '43%'),
      ('', '', '#FFFFFF', '', '', 'EV', 'MICROCICLO DE EVALUACIÓN', ['', '', '', '', '', ''], ''),
      ('', '', '#FFFFFF', '', '', 'DE', 'MICROCICLO DE DESCARGA', ['', '', '', '', '', ''], ''),
      ('B1', 'ETAPA ATR (POR BLOQUES)', '#DCE7EF', 'AC', 'BLOQUE DE ACUMULACIÓN (VOLUMEN, BASE)', '', '', ['', '', '', '', '', ''], ''),
      ('RC', 'RECUPERACIÓN', '#E3F1F1', 'TF', 'BLOQUE DE TRANSFORMACIÓN (ESPECÍFICO, INTENSIDAD)', '', '', ['', '', '', '', '', ''], ''),
      ('', '', '#FFFFFF', 'RE', 'BLOQUE DE REALIZACIÓN (DESCARGA Y COMPETENCIA)', '', '', ['', '', '', '', '', ''], ''),
    ];
    final text = CellStyle(fontSize: 9, fontColorHex: _c(_ink), bottomBorder: _border());
    final bold = CellStyle(fontSize: 9, bold: true, fontColorHex: _c(_navy), bottomBorder: _border());
    for (final (stage, stageName, stageBg, meso, mesoName, micro, microName, days, avg) in rows) {
      _set(sheet, 0, row, stage, CellStyle(
        fontSize: 9,
        bold: true,
        fontColorHex: _c(_navy),
        backgroundColorHex: _c(stageBg),
        bottomBorder: _border(),
      ));
      _set(sheet, 1, row, stageName, text);
      _set(sheet, 2, row, meso, bold);
      _set(sheet, 3, row, mesoName, text);
      _set(sheet, 4, row, micro, bold);
      _set(sheet, 5, row, microName, text);
      for (var d = 0; d < days.length; d++) {
        final value = days[d];
        final pct = int.tryParse(value.replaceAll('%', '')) ?? 0;
        _set(sheet, 6 + d, row, value, CellStyle(
          fontSize: 9,
          horizontalAlign: HorizontalAlign.Center,
          fontColorHex: _c(pct >= 90 ? '#FFFFFF' : _ink),
          backgroundColorHex: value.isEmpty ? ExcelColor.none : _c(_intensityHex(pct)),
          bottomBorder: _border(),
        ));
      }
      _set(sheet, 12, row, avg, CellStyle(
        fontSize: 9,
        bold: true,
        horizontalAlign: HorizontalAlign.Center,
        bottomBorder: _border(),
      ));
      row++;
    }
    return row;
  }

  // ══════════════════════════════════════════════════════════════════
  // HOJA 2: RESUMEN
  // ══════════════════════════════════════════════════════════════════

  static void _buildSummarySheet(
    Sheet sheet,
    Macrocycle m,
    _Info info,
    Map<MesocycleType, TrainingDistribution> mesoDistributions,
  ) {
    const lastCol = 13;
    var row = _letterhead(sheet, lastCol, info, 'Planificación deportiva · Resumen del macrociclo');

    final head = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _c('#FFFFFF'),
      backgroundColorHex: _c(_blue),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );
    CellStyle body(int index, {bool center = false, String? fg, bool bold = false}) => CellStyle(
          fontSize: 9,
          bold: bold,
          fontColorHex: _c(fg ?? _ink),
          backgroundColorHex: index.isOdd ? _c(_zebra) : ExcelColor.none,
          horizontalAlign: center ? HorizontalAlign.Center : HorizontalAlign.Left,
          verticalAlign: VerticalAlign.Center,
          textWrapping: TextWrapping.WrapText,
          bottomBorder: _border(),
        );

    int section(String title, List<String> columns, List<List<String>> data,
        {List<int>? spans, String? Function(int row, int col)? color}) {
      _merge(sheet, 0, row, lastCol, row);
      _set(sheet, 0, row, title.toUpperCase(), CellStyle(
        bold: true,
        fontSize: 11,
        fontColorHex: _c(_navy),
        backgroundColorHex: _c(_cream),
        bottomBorder: Border(borderStyle: BorderStyle.Medium, borderColorHex: _c(_aqua)),
      ));
      sheet.setRowHeight(row, 20);
      row++;
      final widths = spans ?? List.filled(columns.length, 1);
      var col = 0;
      for (var i = 0; i < columns.length; i++) {
        if (widths[i] > 1) _merge(sheet, col, row, col + widths[i] - 1, row);
        _set(sheet, col, row, columns[i], head);
        col += widths[i];
      }
      row++;
      if (data.isEmpty) {
        _merge(sheet, 0, row, lastCol, row);
        _set(sheet, 0, row, 'Sin registros', body(0, fg: _muted));
        row++;
      }
      for (var r = 0; r < data.length; r++) {
        col = 0;
        for (var i = 0; i < columns.length; i++) {
          if (widths[i] > 1) _merge(sheet, col, row, col + widths[i] - 1, row);
          final fg = color?.call(r, i);
          _set(sheet, col, row, data[r][i],
              body(r, center: widths[i] == 1, fg: fg, bold: fg != null));
          col += widths[i];
        }
        row++;
      }
      return row + 1;
    }

    // El modelo por bloques (ATR) no tiene etapas.
    if (!m.isBlockModel) {
      row = section(
        'Etapas',
        ['Etapa', 'Tipo', 'Inicio', 'Fin', 'Semanas'],
        [
          for (final p in m.periods)
            [p.name, p.type.label, _date(p.startDate), _date(p.endDate), '${p.weeks}'],
        ],
        spans: [4, 3, 2, 2, 3],
      );
    }

    row = section(
      'Mesociclos',
      ['#', 'Mesociclo', 'Tipo', 'Inicio', 'Fin', 'Sem.', 'Objetivo'],
      [
        for (final ms in m.mesocycles)
          ['${ms.number}', ms.name, ms.type.label, _date(ms.startDate), _date(ms.endDate), '${ms.weeks}', ms.objective ?? ''],
      ],
      spans: [1, 3, 2, 2, 2, 1, 3],
    );

    // Porcentaje promedio de cada componente en las semanas de cada mesociclo.
    String pct(double v) => '${(v * 100).round()}%';
    row = section(
      'Distribución por mesociclo (%)',
      ['#', 'Mesociclo', 'Tipo', 'Sem.', 'Física general', 'Física específica', 'Técnica', 'Táctica', 'Teórica', 'Psicológica'],
      [
        for (final ms in m.mesocycles)
          () {
            final avg = _mesoAverage(m, ms);
            return [
              '${ms.number}',
              ms.name,
              ms.type.label + (mesoDistributions.containsKey(ms.type) ? ' ✓' : ''),
              '${ms.weeks}',
              for (final v in avg) pct(v),
            ];
          }(),
      ],
      spans: [1, 3, 2, 1, 1, 1, 1, 1, 1, 2],
    );

    if (mesoDistributions.isNotEmpty) {
      final defined = MesocycleType.values.where(mesoDistributions.containsKey).toList();
      row = section(
        'Distribución definida por el entrenador para cada tipo de mesociclo',
        ['Tipo de mesociclo', 'Física general', 'Física específica', 'Técnica', 'Táctica', 'Teórica', 'Psicológica', 'Total'],
        [
          for (final t in defined)
            [
              t.label,
              pct(mesoDistributions[t]!.fisicaGeneral),
              pct(mesoDistributions[t]!.fisicaEspecial),
              pct(mesoDistributions[t]!.tecnica),
              pct(mesoDistributions[t]!.tactica),
              pct(mesoDistributions[t]!.teorica),
              pct(mesoDistributions[t]!.psicologica),
              pct(mesoDistributions[t]!.total),
            ],
        ],
        spans: [3, 2, 2, 1, 1, 1, 2, 2],
      );
    }

    final events = [...m.events]..sort((a, b) => a.startDate.compareTo(b.startDate));
    row = section(
      'Eventos',
      ['Evento', 'Tipo', 'Inicio', 'Fin', 'Días', 'Lugar', 'Notas'],
      [
        for (final e in events)
          [e.name, e.type.label, _date(e.startDate), _date(e.endDate), '${e.durationDays}', e.location ?? '', e.notes ?? ''],
      ],
      spans: [3, 2, 2, 2, 1, 2, 2],
      color: (r, c) => c == 1 ? _eventHex(events[r].type) : null,
    );

    row = section(
      'Microciclos',
      ['#', 'Sem.', 'Inicio', 'Fin', 'Etapa', 'Mesociclo', 'Tipo', 'Pico', 'FG', 'FE', 'TÉC', 'TÁC', 'TEO', 'PSI'],
      [
        for (final mi in m.microcycles)
          [
            '${mi.number}',
            '${mi.weekNumber}',
            _date(mi.startDate),
            _date(mi.endDate),
            mi.periodName ?? '',
            mi.mesocycleName ?? '',
            mi.type.label,
            mi.hasPeakPerformance ? 'Sí' : '',
            for (final v in [
              mi.trainingDistribution.fisicaGeneral,
              mi.trainingDistribution.fisicaEspecial,
              mi.trainingDistribution.tecnica,
              mi.trainingDistribution.tactica,
              mi.trainingDistribution.teorica,
              mi.trainingDistribution.psicologica,
            ])
              '${(v * 100).round()}%',
          ],
      ],
      color: (r, c) => c == 6 ? _microTextHex(m.microcycles[r].type) : null,
    );

    if ((m.notes ?? '').trim().isNotEmpty) {
      row = section('Notas', ['Observaciones'], [[m.notes!.trim()]], spans: [lastCol + 1]);
    }

    _footer(sheet, row, lastCol, info);

    sheet.setColumnWidth(0, 14);
    for (var c = 1; c <= lastCol; c++) {
      sheet.setColumnWidth(c, 11);
    }
  }

  // ══════════════════════════════════════════════════════════════════
  // HELPERS
  // ══════════════════════════════════════════════════════════════════

  static Border _border([String hex = _line]) =>
      Border(borderStyle: BorderStyle.Thin, borderColorHex: _c(hex));

  static void _merge(Sheet sheet, int c1, int r1, int c2, int r2) {
    if (c2 <= c1 && r2 <= r1) return;
    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: c1, rowIndex: r1),
      CellIndex.indexByColumnRow(columnIndex: c2, rowIndex: r2),
    );
  }

  static void _set(Sheet sheet, int col, int row, String value, CellStyle style) {
    final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = TextCellValue(value);
    cell.cellStyle = style;
  }

  static void _setInt(Sheet sheet, int col, int row, int value, CellStyle style) {
    final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = IntCellValue(value);
    cell.cellStyle = style;
  }

  /// Texto seguro para el encabezado/pie de impresión (el & es especial).
  static String _hf(String s) => s.replaceAll('&', '&&');

  static const _monthNames = [
    'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO',
    'JULIO', 'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
  ];

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _overlaps(MacrocycleEvent e, Microcycle micro) =>
      !_day(micro.startDate).isAfter(_day(e.endDate)) &&
      !_day(micro.endDate).isBefore(_day(e.startDate));

  static bool _isCurrentWeek(Microcycle micro) {
    final today = _day(DateTime.now());
    return !today.isBefore(_day(micro.startDate)) && !today.isAfter(_day(micro.endDate));
  }

  static PeriodType? _periodTypeOf(Macrocycle m, Microcycle micro) {
    for (final p in m.periods) {
      if (p.name == micro.periodName) return p.type;
    }
    final day = _day(micro.startDate);
    for (final p in m.periods) {
      if (!day.isBefore(_day(p.startDate)) && !day.isAfter(_day(p.endDate))) return p.type;
    }
    return null;
  }

  /// Promedio de los porcentajes de las semanas de un mesociclo.
  static List<double> _mesoAverage(Macrocycle m, Mesocycle meso) {
    final weeks = m.microcycles
        .where((mi) =>
            mi.mesocycleName == meso.name ||
            (!_day(mi.startDate).isBefore(_day(meso.startDate)) &&
                !_day(mi.startDate).isAfter(_day(meso.endDate))))
        .toList();
    final avg = List<double>.filled(6, 0);
    if (weeks.isEmpty) return avg;
    for (final mi in weeks) {
      final d = mi.trainingDistribution;
      final v = [d.fisicaGeneral, d.fisicaEspecial, d.tecnica, d.tactica, d.teorica, d.psicologica];
      for (var i = 0; i < 6; i++) {
        avg[i] += v[i] / weeks.length;
      }
    }
    return avg;
  }

  static Mesocycle? _mesoOf(Macrocycle m, Microcycle micro) {
    for (final ms in m.mesocycles) {
      if (ms.name == micro.mesocycleName) return ms;
    }
    return null;
  }

  /// Abreviatura de la etapa, solo en la primera semana de cada tramo.
  static String _periodAbbrev(List<Microcycle> micros, int index) {
    final name = micros[index].periodName ?? '';
    if (index > 0 && micros[index - 1].periodName == name) return '';
    final lower = name.toLowerCase();
    String prefix;
    if (lower.startsWith('etapa')) {
      prefix = 'B';
    } else if (lower.contains('recuperaci')) {
      return 'RC';
    } else if (lower.contains('general')) {
      prefix = 'G';
    } else if (lower.contains('especial')) {
      prefix = 'E';
    } else if (lower.contains('transici')) {
      return 'TO';
    } else if (lower.contains('precompet')) {
      prefix = 'P';
    } else if (lower.contains('compet')) {
      prefix = 'C';
    } else {
      return '';
    }
    var count = 0;
    for (var j = 0; j <= index; j++) {
      final pn = micros[j].periodName ?? '';
      final starts = j == 0 || micros[j - 1].periodName != pn;
      if (starts && _samePrefix(pn, prefix)) count++;
    }
    return '$prefix$count';
  }

  static bool _samePrefix(String name, String prefix) {
    final lower = name.toLowerCase();
    return switch (prefix) {
      'B' => lower.startsWith('etapa'),
      'G' => lower.contains('general'),
      'E' => lower.contains('especial'),
      'P' => lower.contains('precompet'),
      'C' => lower.contains('compet') && !lower.contains('precompet'),
      _ => false,
    };
  }

  static String? _periodHex(PeriodType? type) => switch (type) {
        PeriodType.preparatorioGeneral => '#DCE7EF',
        PeriodType.preparatorioEspecial => '#D0F1ED',
        PeriodType.competitivo => '#FADBD8',
        PeriodType.transicion => '#E3F1F1',
        PeriodType.etapa => '#DCE7EF',
        null => null,
      };

  static String _mesoAbbrev(MesocycleType type) => switch (type) {
        MesocycleType.introductorio => 'MI',
        MesocycleType.desarrollador => 'MB',
        MesocycleType.estabilizador => 'ME',
        MesocycleType.precompetitivo => 'MP',
        MesocycleType.competitivo => 'MCP',
        MesocycleType.recuperacion => 'MR',
        MesocycleType.acumulacion => 'AC',
        MesocycleType.transformacion => 'TF',
        MesocycleType.realizacion => 'RE',
      };

  static String _mesoAbbrevFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('introduc')) return 'MI';
    if (lower.contains('desarroll') || lower.contains('base')) return 'MB';
    if (lower.contains('estabiliz')) return 'ME';
    if (lower.contains('precompet') || lower.contains('pre-compet')) return 'MP';
    if (lower.contains('compet')) return 'MCP';
    if (lower.contains('recuper')) return 'MR';
    if (lower.contains('acumulac')) return 'AC';
    if (lower.contains('transforma')) return 'TF';
    if (lower.contains('realizac')) return 'RE';
    return '';
  }

  static String _microLabel(MicrocycleType type) => switch (type) {
        MicrocycleType.transitorio => 'μ1',
        MicrocycleType.ordinario => 'μ2',
        MicrocycleType.activacion => 'μ3',
        MicrocycleType.estabilizacion => 'ES',
        MicrocycleType.intensidad => 'μ6',
        MicrocycleType.choque => 'μ4',
        MicrocycleType.competitivo => 'μ5',
        MicrocycleType.recuperacion => 'μ7',
        MicrocycleType.evaluacion => 'EV',
        MicrocycleType.descarga => 'DE',
      };

  static String _microHex(MicrocycleType type) => switch (type) {
        MicrocycleType.ordinario => '#FFFFFF',
        MicrocycleType.choque => '#F3E8FF',
        MicrocycleType.activacion => '#FEF9C3',
        MicrocycleType.estabilizacion => '#E0E7FF',
        MicrocycleType.intensidad => '#FFEDD5',
        MicrocycleType.competitivo => '#FADBD8',
        MicrocycleType.recuperacion => '#D5F5E3',
        MicrocycleType.transitorio => '#E3F1F1',
        MicrocycleType.evaluacion => '#E0F2FE',
        MicrocycleType.descarga => '#CCFBF1',
      };

  static String _microTextHex(MicrocycleType type) => switch (type) {
        MicrocycleType.ordinario => _blue,
        MicrocycleType.choque => '#A855F7',
        MicrocycleType.activacion => '#B7791F',
        MicrocycleType.estabilizacion => '#4338CA',
        MicrocycleType.intensidad => '#C2410C',
        MicrocycleType.competitivo => '#C0392B',
        MicrocycleType.recuperacion => '#1B9337',
        MicrocycleType.transitorio => '#5E8C8E',
        MicrocycleType.evaluacion => '#0284C7',
        MicrocycleType.descarga => '#0F766E',
      };

  static String _eventHex(EventType type) => switch (type) {
        EventType.competencia => '#C0392B',
        EventType.concentracion => '#6366F1',
        EventType.campus => '#A855F7',
        EventType.evaluacion => '#0284C7',
        EventType.descanso => '#1B9337',
        EventType.controlTecnico => _blue,
        EventType.intercambio => '#0F766E',
        EventType.otro => _muted,
      };

  /// Intensidad diaria de la leyenda: azules de la marca de claro a oscuro.
  static String _intensityHex(int pct) {
    if (pct >= 90) return _navy;
    if (pct >= 70) return '#7FA6BE';
    if (pct >= 50) return _aqua;
    if (pct >= 30) return '#D7ECED';
    return '#EEF6F6';
  }

  /// Llenado de la barra de carga según el tipo de μ (promedios de la leyenda).
  static int _barPercent(MicrocycleType type) => switch (type) {
        MicrocycleType.transitorio => 42,
        MicrocycleType.ordinario => 48,
        MicrocycleType.activacion => 58,
        MicrocycleType.estabilizacion => 52,
        MicrocycleType.intensidad => 62,
        MicrocycleType.choque => 56,
        MicrocycleType.competitivo => 64,
        MicrocycleType.recuperacion => 43,
        MicrocycleType.evaluacion => 50,
        MicrocycleType.descarga => 40,
      };
}

/// Datos de la ficha del membrete.
class _Info {
  final String name;
  final String athlete;
  final String period;
  final String duration;
  final String team;
  final String coach;
  final String structure;
  final String generated;

  _Info(Macrocycle m, {String? coachName, String? teamName})
      : name = m.name,
        athlete = m.athleteName.isEmpty ? '—' : m.athleteName,
        period = '${_d(m.startDate)} al ${_d(m.endDate)}',
        duration = '${m.microcycles.isEmpty ? m.totalWeeks : m.microcycles.length} semanas (${m.totalDays} días)',
        team = (teamName ?? '').trim().isEmpty ? '—' : teamName!.trim(),
        coach = (coachName ?? '').trim().isEmpty ? '—' : coachName!.trim(),
        structure = m.isBlockModel
            ? 'Por bloques (ATR) · ${m.mesocycles.length} mesociclos · ${m.events.length} eventos'
            : '${m.periods.length} etapas · ${m.mesocycles.length} mesociclos · ${m.events.length} eventos',
        generated = _d(DateTime.now());

  static String _d(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

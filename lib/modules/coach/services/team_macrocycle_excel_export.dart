import 'package:get/get.dart';
import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/team_macrocycle.dart';

/// Resultado de exportar el macrociclo general.
class TeamMacroExportResult {
  final String fileName;
  final String? filePath;
  const TeamMacroExportResult(this.fileName, this.filePath);

  bool get downloadedInBrowser => filePath == null;
}

/// Atleta para el informe (id + nombre).
class TeamMacroExportAthlete {
  final String id;
  final String name;
  const TeamMacroExportAthlete(this.id, this.name);
}

/// Exporta el macrociclo general del equipo a Excel (.xlsx) con el membrete de
/// Boccia Coaching:
///
/// * **Calendario**: planilla por semanas de toda la temporada. Una fila por
///   evento (pintada con el color de su alcance) y una fila por atleta con las
///   semanas en que tiene eventos.
/// * **Eventos**: listado con fechas, tipo, alcance, lugar y atletas.
/// * **Atletas por evento**: matriz atletas × eventos y total de eventos de
///   cada atleta por alcance (local, regional, nacional, internacional).
class TeamMacrocycleExcelExport {
  static const xlsxMimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static const _navy = '#2F536A';
  static const _blue = '#477D9E';
  static const _aqua = '#A9D9DB';
  static const _cream = '#F2F7ED';
  static const _ink = '#2C3A4B';
  static const _muted = '#6D7580';
  static const _line = '#DADEE3';
  static const _zebra = '#F4F6F9';

  static ExcelColor _c(String hex) => ExcelColor.fromHexString(hex);

  static String levelHex(EventLevel? l) => switch (l) {
        EventLevel.local => '#16A34A',
        EventLevel.regional => '#0EA5E9',
        EventLevel.nacional => '#F59E0B',
        EventLevel.internacional => '#9333EA',
        null => '#858C94',
      };

  static String _typeHex(EventType t) => switch (t) {
        EventType.competencia => '#EE1619',
        EventType.descanso => '#1B9337',
        EventType.evaluacion => '#DA821E',
        _ => '#477D9E',
      };

  static Future<TeamMacroExportResult> export(
    TeamMacrocycle macro, {
    required List<TeamMacroExportAthlete> athletes,
    String? teamName,
    String? coachName,
  }) async {
    final bytes = buildBytes(macro, athletes: athletes, teamName: teamName, coachName: coachName);
    final fileName = fileNameFor(macro);
    final path = await saveReportFile(Uint8List.fromList(bytes), fileName, mimeType: xlsxMimeType);
    return TeamMacroExportResult(fileName, path);
  }

  static String fileNameFor(TeamMacrocycle m) {
    String clean(String s) =>
        s.trim().replaceAll(RegExp(r'[^\wÁÉÍÓÚáéíóúÑñÜü\s-]'), '').replaceAll(RegExp(r'\s+'), '_');
    return 'Macrociclo_general_${clean(m.name)}_${m.startDate.year}.xlsx';
  }

  static List<int> buildBytes(
    TeamMacrocycle macro, {
    required List<TeamMacroExportAthlete> athletes,
    String? teamName,
    String? coachName,
  }) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    final calendar = excel['Calendario'];
    final events = excel['Eventos'];
    final matrix = excel['Atletas por evento'];
    if (defaultSheet != 'Calendario' && excel.sheets.containsKey(defaultSheet)) excel.delete(defaultSheet);
    excel.setDefaultSheet('Calendario');

    final sortedAthletes = [...athletes]..sort((a, b) => a.name.compareTo(b.name));
    final info = _Info(macro, sortedAthletes.length, teamName: teamName, coachName: coachName);
    _calendarSheet(calendar, macro, sortedAthletes, info);
    _eventsSheet(events, macro, sortedAthletes, info);
    _matrixSheet(matrix, macro, sortedAthletes, info);
    return excel.encode() ?? <int>[];
  }

  // ══════════════════════════════════════════════════════════════════
  // MEMBRETE
  // ══════════════════════════════════════════════════════════════════

  static int _letterhead(Sheet sheet, int lastCol, _Info info, String subtitle) {
    _merge(sheet, 0, 0, lastCol, 0);
    _set(sheet, 0, 0, 'BOCCIA COACHING',
        CellStyle(bold: true, fontSize: 20, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(_navy), verticalAlign: VerticalAlign.Center));
    sheet.setRowHeight(0, 34);
    _merge(sheet, 0, 1, lastCol, 1);
    _set(sheet, 0, 1, subtitle,
        CellStyle(italic: true, fontSize: 11, fontColorHex: _c(_cream), backgroundColorHex: _c(_blue), verticalAlign: VerticalAlign.Center));
    sheet.setRowHeight(1, 20);
    _merge(sheet, 0, 2, lastCol, 2);
    _set(sheet, 0, 2, '', CellStyle(backgroundColorHex: _c(_aqua)));
    sheet.setRowHeight(2, 5);

    final rows = <(String, String)>[
      ('Macrociclo general', info.name),
      ('Equipo', info.team),
      ('Entrenador', info.coach),
      ('teamMacrocycleExcelExport.periodo'.tr, info.period),
      ('Atletas / eventos', info.counts),
    ];
    final labelStyle = CellStyle(bold: true, fontSize: 10, fontColorHex: _c(_navy), backgroundColorHex: _c(_cream), bottomBorder: _border());
    final valueStyle = CellStyle(fontSize: 10, fontColorHex: _c(_ink), bottomBorder: _border());
    final labelEnd = lastCol >= 6 ? 1 : 0;
    for (var i = 0; i < rows.length; i++) {
      final r = 4 + i;
      _merge(sheet, 0, r, labelEnd, r);
      _set(sheet, 0, r, rows[i].$1, labelStyle);
      _merge(sheet, labelEnd + 1, r, lastCol, r);
      _set(sheet, labelEnd + 1, r, rows[i].$2, valueStyle);
    }
    sheet.headerFooter = HeaderFooter(
      oddHeader: '&L&"-,Bold"BOCCIA COACHING&R${_hf(info.name)}',
      oddFooter: 'teamMacrocycleExcelExport.lgeneradoConBocciaCoaching'.trParams({'a': '${_hf(info.generated)}'}),
    );
    return 10;
  }

  static void _footer(Sheet sheet, int row, int lastCol, _Info info) {
    _merge(sheet, 0, row, lastCol, row);
    _set(sheet, 0, row, '', CellStyle(backgroundColorHex: _c(_aqua)));
    sheet.setRowHeight(row, 4);
    _merge(sheet, 0, row + 1, lastCol, row + 1);
    _set(sheet, 0, row + 1, 'teamMacrocycleExcelExport.documentoGeneradoConBoccia'.trParams({'a': '${info.generated}'}),
        CellStyle(italic: true, fontSize: 9, fontColorHex: _c(_muted)));
  }

  // ══════════════════════════════════════════════════════════════════
  // HOJA 1: CALENDARIO POR SEMANAS
  // ══════════════════════════════════════════════════════════════════

  static void _calendarSheet(Sheet sheet, TeamMacrocycle m, List<TeamMacroExportAthlete> athletes, _Info info) {
    // Semanas (lunes a domingo) de toda la temporada.
    final weeks = <DateTime>[];
    var w = _day(m.startDate).subtract(Duration(days: m.startDate.weekday - 1));
    while (!w.isAfter(m.endDate)) {
      weeks.add(w);
      w = w.add(const Duration(days: 7));
    }
    const c0 = 3; // A: nombre, B: alcance, C: fechas; desde D las semanas
    final lastCol = c0 + weeks.length - 1;
    var row = _letterhead(sheet, lastCol < 8 ? 8 : lastCol, info, 'teamMacrocycleExcelExport.calendarioGeneralTemporadaPor'.tr);

    final head = CellStyle(bold: true, fontSize: 9, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(_navy),
        horizontalAlign: HorizontalAlign.Center, verticalAlign: VerticalAlign.Center, leftBorder: _border('#FFFFFF'));
    final sub = CellStyle(fontSize: 8, fontColorHex: _c(_navy), backgroundColorHex: _c(_cream),
        horizontalAlign: HorizontalAlign.Center, bottomBorder: _border(), leftBorder: _border());

    // Fila de meses (celdas combinadas) y fila de semanas.
    _set(sheet, 0, row, 'MES', head);
    _merge(sheet, 0, row, c0 - 1, row);
    var i = 0;
    while (i < weeks.length) {
      final month = weeks[i].month;
      final year = weeks[i].year;
      var j = i;
      while (j + 1 < weeks.length && weeks[j + 1].month == month && weeks[j + 1].year == year) {
        j++;
      }
      _merge(sheet, c0 + i, row, c0 + j, row);
      _set(sheet, c0 + i, row, '${_monthNames[month - 1].toUpperCase()} ${year % 100}', head);
      i = j + 1;
    }
    row++;
    _set(sheet, 0, row, 'Evento', sub);
    _set(sheet, 1, row, 'Alcance', sub);
    _set(sheet, 2, row, 'Fechas', sub);
    for (var k = 0; k < weeks.length; k++) {
      _set(sheet, c0 + k, row, '${weeks[k].day}', sub);
    }
    row++;

    bool overlaps(TeamMacroEvent e, DateTime weekStart) {
      final weekEnd = weekStart.add(const Duration(days: 6));
      return !e.endDate.isBefore(weekStart) && !e.startDate.isAfter(weekEnd);
    }

    // Una fila por evento.
    final nameStyle = CellStyle(fontSize: 9, bold: true, fontColorHex: _c(_ink), bottomBorder: _border());
    final textStyle = CellStyle(fontSize: 9, fontColorHex: _c(_ink), bottomBorder: _border());
    final empty = CellStyle(bottomBorder: _border(), leftBorder: _border());
    for (final e in m.events) {
      _set(sheet, 0, row, e.name, nameStyle);
      _set(sheet, 1, row, e.level?.label ?? '—',
          CellStyle(fontSize: 9, bold: true, fontColorHex: _c(levelHex(e.level)), bottomBorder: _border()));
      _set(sheet, 2, row, _range(e.startDate, e.endDate), textStyle);
      for (var k = 0; k < weeks.length; k++) {
        if (overlaps(e, weeks[k])) {
          _set(sheet, c0 + k, row, _typeLetter(e.type), CellStyle(
            fontSize: 8, bold: true, fontColorHex: _c('#FFFFFF'),
            backgroundColorHex: _c(levelHex(e.level)), horizontalAlign: HorizontalAlign.Center,
            leftBorder: _border('#FFFFFF'),
          ));
        } else {
          _set(sheet, c0 + k, row, '', empty);
        }
      }
      row++;
    }

    // Una fila por atleta: semanas con eventos (letra del tipo del primero).
    row++;
    _merge(sheet, 0, row, c0 - 1, row);
    _set(sheet, 0, row, 'ATLETAS', head);
    for (var k = 0; k < weeks.length; k++) {
      _set(sheet, c0 + k, row, '', head);
    }
    row++;
    for (final (idx, a) in athletes.indexed) {
      final zebra = idx.isOdd ? _zebra : '#FFFFFF';
      final own = m.events.where((e) => e.includes(a.id)).toList();
      _set(sheet, 0, row, a.name, CellStyle(fontSize: 9, bold: true, fontColorHex: _c(_ink), backgroundColorHex: _c(zebra), bottomBorder: _border()));
      _set(sheet, 1, row, '${own.length} eventos', CellStyle(fontSize: 9, fontColorHex: _c(_muted), backgroundColorHex: _c(zebra), bottomBorder: _border()));
      _set(sheet, 2, row, '', CellStyle(backgroundColorHex: _c(zebra), bottomBorder: _border()));
      for (var k = 0; k < weeks.length; k++) {
        final inWeek = own.where((e) => overlaps(e, weeks[k])).toList();
        if (inWeek.isEmpty) {
          _set(sheet, c0 + k, row, '', CellStyle(backgroundColorHex: _c(zebra), bottomBorder: _border(), leftBorder: _border()));
        } else {
          final e = inWeek.first;
          _set(sheet, c0 + k, row, inWeek.length > 1 ? '${_typeLetter(e.type)}+' : _typeLetter(e.type), CellStyle(
            fontSize: 8, bold: true, fontColorHex: _c('#FFFFFF'),
            backgroundColorHex: _c(levelHex(e.level)), horizontalAlign: HorizontalAlign.Center,
            leftBorder: _border('#FFFFFF'),
          ));
        }
      }
      row++;
    }

    // Leyenda.
    row++;
    final legend = <(String, String)>[
      for (final l in EventLevel.values) (l.label, levelHex(l)),
      ('teamMacrocycleExcelExport.sinAlcance'.tr, levelHex(null)),
    ];
    _set(sheet, 0, row, 'Alcance', CellStyle(bold: true, fontSize: 9, fontColorHex: _c(_navy)));
    for (final (k, item) in legend.indexed) {
      _set(sheet, 1 + k * 2, row, '', CellStyle(backgroundColorHex: _c(item.$2)));
      _set(sheet, 2 + k * 2, row, item.$1, CellStyle(fontSize: 9, fontColorHex: _c(_ink)));
    }
    row++;
    _set(sheet, 0, row, 'Tipo (letra)', CellStyle(bold: true, fontSize: 9, fontColorHex: _c(_navy)));
    _merge(sheet, 1, row, lastCol < 10 ? 10 : lastCol, row);
    _set(sheet, 1, row, EventType.values.map((t) => '${_typeLetter(t)} = ${t.label}').join('   ·   '),
        CellStyle(fontSize: 9, fontColorHex: _c(_ink)));
    row += 2;
    _footer(sheet, row, lastCol < 8 ? 8 : lastCol, info);

    sheet.setColumnWidth(0, 30);
    sheet.setColumnWidth(1, 13);
    sheet.setColumnWidth(2, 18);
    for (var k = 0; k < weeks.length; k++) {
      sheet.setColumnWidth(c0 + k, 4.2);
    }
  }

  // ══════════════════════════════════════════════════════════════════
  // HOJA 2: EVENTOS
  // ══════════════════════════════════════════════════════════════════

  static void _eventsSheet(Sheet sheet, TeamMacrocycle m, List<TeamMacroExportAthlete> athletes, _Info info) {
    final headers = ['N°', 'tmx.inicio'.tr, 'tmx.fin'.tr, 'tmx.dias'.tr, 'tmx.evento'.tr, 'tmx.tipo'.tr, 'tmx.alcance'.tr,
      'tmx.lugar'.tr, 'tmx.nAtletas'.tr, 'menu.atletas'.tr, 'tmx.notas'.tr];
    final lastCol = headers.length - 1;
    var row = _letterhead(sheet, lastCol, info, 'teamMacrocycleExcelExport.eventosTemporada'.tr);
    final head = CellStyle(bold: true, fontSize: 10, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(_navy),
        horizontalAlign: HorizontalAlign.Center, verticalAlign: VerticalAlign.Center);
    for (var c = 0; c < headers.length; c++) {
      _set(sheet, c, row, headers[c], head);
    }
    sheet.setRowHeight(row, 22);
    row++;

    final names = {for (final a in athletes) a.id: a.name};
    for (final (idx, e) in m.events.indexed) {
      final zebra = idx.isOdd ? _zebra : '#FFFFFF';
      CellStyle s({bool bold = false, String? color, bool center = false, bool wrap = false}) => CellStyle(
            fontSize: 10,
            bold: bold,
            fontColorHex: _c(color ?? _ink),
            backgroundColorHex: _c(zebra),
            bottomBorder: _border(),
            horizontalAlign: center ? HorizontalAlign.Center : HorizontalAlign.Left,
            verticalAlign: VerticalAlign.Top,
            textWrapping: wrap ? TextWrapping.WrapText : null,
          );
      final ids = e.allAthletes ? athletes.map((a) => a.id).toList() : e.athleteIds.where(names.containsKey).toList();
      _setInt(sheet, 0, row, idx + 1, s(center: true));
      _set(sheet, 1, row, _date(e.startDate), s(center: true));
      _set(sheet, 2, row, _date(e.endDate), s(center: true));
      _setInt(sheet, 3, row, e.durationDays, s(center: true));
      _set(sheet, 4, row, e.name, s(bold: true));
      _set(sheet, 5, row, e.type.label, s(color: _typeHex(e.type), bold: true));
      _set(sheet, 6, row, e.level?.label ?? '—', s(color: levelHex(e.level), bold: true));
      _set(sheet, 7, row, e.location ?? '', s());
      _setInt(sheet, 8, row, ids.length, s(center: true, bold: true));
      _set(sheet, 9, row, e.allAthletes ? 'Todos' : ids.map((id) => names[id]!).join(', '), s(wrap: true));
      _set(sheet, 10, row, e.notes ?? '', s(wrap: true));
      row++;
    }

    // Totales por alcance.
    row++;
    _set(sheet, 4, row, 'teamMacrocycleExcelExport.eventosPorAlcance'.tr, CellStyle(bold: true, fontSize: 10, fontColorHex: _c(_navy)));
    row++;
    for (final l in [...EventLevel.values, null]) {
      final count = m.events.where((e) => e.level == l).length;
      if (count == 0 && l == null) continue;
      _set(sheet, 4, row, l?.label ?? 'teamMacrocycleExcelExport.sinAlcance'.tr, CellStyle(fontSize: 10, bold: true, fontColorHex: _c(levelHex(l))));
      _setInt(sheet, 5, row, count, CellStyle(fontSize: 10, bold: true));
      row++;
    }
    row++;
    _footer(sheet, row, lastCol, info);

    const widths = [5.0, 11.0, 11.0, 6.0, 30.0, 15.0, 13.0, 18.0, 10.0, 45.0, 30.0];
    for (var c = 0; c < widths.length; c++) {
      sheet.setColumnWidth(c, widths[c]);
    }
  }

  // ══════════════════════════════════════════════════════════════════
  // HOJA 3: ATLETAS POR EVENTO
  // ══════════════════════════════════════════════════════════════════

  static void _matrixSheet(Sheet sheet, TeamMacrocycle m, List<TeamMacroExportAthlete> athletes, _Info info) {
    final events = m.events;
    const c0 = 1;
    final levelCols = EventLevel.values.length + 1; // + total
    final firstSummary = c0 + events.length;
    final lastCol = firstSummary + levelCols - 1;
    var row = _letterhead(sheet, lastCol < 8 ? 8 : lastCol, info, 'teamMacrocycleExcelExport.atletasVanCadaEvento'.tr);

    // Encabezado: eventos (con su alcance y fecha) + totales por alcance.
    final head = CellStyle(bold: true, fontSize: 9, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(_navy),
        horizontalAlign: HorizontalAlign.Center, verticalAlign: VerticalAlign.Center, textWrapping: TextWrapping.WrapText);
    _set(sheet, 0, row, 'Atleta', head);
    for (final (k, e) in events.indexed) {
      _set(sheet, c0 + k, row, '${e.name}\n${_date(e.startDate)}', CellStyle(
        bold: true, fontSize: 8, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(levelHex(e.level)),
        horizontalAlign: HorizontalAlign.Center, verticalAlign: VerticalAlign.Center,
        textWrapping: TextWrapping.WrapText, leftBorder: _border('#FFFFFF'),
      ));
    }
    for (final (k, l) in EventLevel.values.indexed) {
      _set(sheet, firstSummary + k, row, l.label, CellStyle(
        bold: true, fontSize: 9, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(levelHex(l)),
        horizontalAlign: HorizontalAlign.Center, verticalAlign: VerticalAlign.Center, leftBorder: _border('#FFFFFF'),
      ));
    }
    _set(sheet, lastCol, row, 'Total', head);
    sheet.setRowHeight(row, 48);
    row++;

    for (final (idx, a) in athletes.indexed) {
      final zebra = idx.isOdd ? _zebra : '#FFFFFF';
      _set(sheet, 0, row, a.name, CellStyle(fontSize: 10, bold: true, fontColorHex: _c(_ink), backgroundColorHex: _c(zebra), bottomBorder: _border()));
      for (final (k, e) in events.indexed) {
        final goes = e.includes(a.id);
        _set(sheet, c0 + k, row, goes ? '✔' : '', CellStyle(
          fontSize: 10, bold: true, fontColorHex: _c(levelHex(e.level)),
          backgroundColorHex: _c(zebra), horizontalAlign: HorizontalAlign.Center,
          bottomBorder: _border(), leftBorder: _border(),
        ));
      }
      final own = events.where((e) => e.includes(a.id)).toList();
      for (final (k, l) in EventLevel.values.indexed) {
        _setInt(sheet, firstSummary + k, row, own.where((e) => e.level == l).length, CellStyle(
          fontSize: 10, backgroundColorHex: _c(zebra), horizontalAlign: HorizontalAlign.Center,
          bottomBorder: _border(), leftBorder: _border(),
        ));
      }
      _setInt(sheet, lastCol, row, own.length, CellStyle(
        fontSize: 10, bold: true, backgroundColorHex: _c(_cream), horizontalAlign: HorizontalAlign.Center,
        bottomBorder: _border(), leftBorder: _border(),
      ));
      row++;
    }

    // Total de atletas por evento.
    final total = CellStyle(bold: true, fontSize: 10, fontColorHex: _c(_navy), backgroundColorHex: _c(_cream),
        horizontalAlign: HorizontalAlign.Center, topBorder: _border(_navy));
    _set(sheet, 0, row, 'teamMacrocycle.atletasPorEvento'.tr, CellStyle(bold: true, fontSize: 10, fontColorHex: _c(_navy), backgroundColorHex: _c(_cream), topBorder: _border(_navy)));
    for (final (k, e) in events.indexed) {
      _setInt(sheet, c0 + k, row, athletes.where((a) => e.includes(a.id)).length, total);
    }
    for (var c = firstSummary; c <= lastCol; c++) {
      _set(sheet, c, row, '', total);
    }
    row += 2;
    _footer(sheet, row, lastCol < 8 ? 8 : lastCol, info);

    sheet.setColumnWidth(0, 28);
    for (var k = 0; k < events.length; k++) {
      sheet.setColumnWidth(c0 + k, 12);
    }
    for (var c = firstSummary; c <= lastCol; c++) {
      sheet.setColumnWidth(c, 12);
    }
  }

  // ══════════════════════════════════════════════════════════════════
  // HELPERS
  // ══════════════════════════════════════════════════════════════════

  static String _typeLetter(EventType t) => switch (t) {
        EventType.competencia => 'C',
        EventType.concentracion => 'Co',
        EventType.campus => 'Ca',
        EventType.evaluacion => 'E',
        EventType.descanso => 'D',
        EventType.controlTecnico => 'CT',
        EventType.intercambio => 'I',
        EventType.otro => 'O',
      };

  static Border _border([String hex = _line]) => Border(borderStyle: BorderStyle.Thin, borderColorHex: _c(hex));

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

  static String _hf(String s) => s.replaceAll('&', '&&');

  static const _monthNames = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _range(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day ? _date(a) : '${_date(a)} – ${_date(b)}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}

class _Info {
  final String name;
  final String team;
  final String coach;
  final String period;
  final String counts;
  final String generated;

  _Info(TeamMacrocycle m, int athletes, {String? teamName, String? coachName})
      : name = m.name,
        team = (teamName ?? '').isEmpty ? '—' : teamName!,
        coach = (coachName ?? '').isEmpty ? '—' : coachName!,
        period = '${TeamMacrocycleExcelExport._date(m.startDate)} – ${TeamMacrocycleExcelExport._date(m.endDate)} '
            '(${(m.endDate.difference(m.startDate).inDays / 7).ceil()} semanas)',
        counts = '$athletes atletas · ${m.events.length} eventos',
        generated = TeamMacrocycleExcelExport._date(DateTime.now());
}

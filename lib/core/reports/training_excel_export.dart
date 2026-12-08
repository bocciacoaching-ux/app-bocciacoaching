import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../../data/models/achievement.dart';
import '../../data/models/team_member.dart';
import '../../data/models/training_indicators.dart';
import 'athlete_career.dart';
import 'report_file_saver.dart';
import 'stats_report_models.dart';

/// Indicadores de entrenamiento a Excel (.xlsx) con el membrete de la marca:
/// hojas Resumen, Componentes, Ejercicios, Atletas y Semanas.
class TrainingExcelExport {
  static const xlsxMimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static const _navy = '#2F536A';
  static const _blue = '#477D9E';
  static const _cream = '#F2F7ED';
  static const _ink = '#2C3A4B';
  static const _line = '#DADEE3';
  static const _zebra = '#F4F6F9';

  static ExcelColor _c(String hex) => ExcelColor.fromHexString(hex);

  /// Genera y guarda el archivo. Devuelve (nombre, ruta) — ruta null en web.
  static Future<(String, String?)> export(TrainingIndicators d, {required String teamName}) async {
    final bytes = buildBytes(d, teamName: teamName);
    final who = (d.athleteName ?? teamName).trim().replaceAll(RegExp(r'[^\wÁÉÍÓÚáéíóúÑñÜü\s-]'), '').replaceAll(RegExp(r'\s+'), '_');
    final fileName = 'Indicadores_entrenamiento_${who}_${_stamp(d.to)}.xlsx';
    final path = await saveReportFile(Uint8List.fromList(bytes), fileName, mimeType: xlsxMimeType);
    return (fileName, path);
  }

  static String _stamp(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  static List<int> buildBytes(TrainingIndicators d, {required String teamName}) {
    final excel = Excel.createExcel();
    final def = excel.getDefaultSheet() ?? 'Sheet1';
    final summary = excel['Resumen'];
    if (def != 'Resumen' && excel.sheets.containsKey(def)) excel.delete(def);
    excel.setDefaultSheet('Resumen');

    final who = d.athleteName ?? teamName;
    final period = '${formatShortDate(d.from)} – ${formatShortDate(d.to)}';

    // ── Resumen ──
    var r = _letterhead(summary, 5, 'Indicadores de entrenamiento · $who', period);
    r = _header(summary, r, ['Indicador', 'Valor']);
    final kv = <(String, Object?)>[
      ('Equipo', teamName),
      if (d.athleteName != null) ('Atleta', d.athleteName),
      ('Atletas', d.athletes),
      ('Sesiones hechas', d.sessionsDone),
      ('Sesiones programadas', d.sessions),
      ('Lanzamientos planificados', d.total.planned),
      ('Lanzamientos hechos', d.total.done),
      ('Aciertos', d.total.hits),
      ('Lanzamientos con aciertos registrados', d.total.scored),
      ('Cumplimiento (%)', d.total.compliance),
      ('Efectividad (%)', d.total.effectiveness),
      ('Esfuerzo promedio (RPE)', d.avgRpe),
    ];
    for (var i = 0; i < kv.length; i++) {
      _row(summary, r++, [kv[i].$1, kv[i].$2], zebra: i.isOdd);
    }
    summary.setColumnWidth(0, 38);
    summary.setColumnWidth(1, 18);

    // ── Componentes ──
    final comps = excel['Componentes'];
    r = _letterhead(comps, 7, 'Por componente técnico · $who', period);
    r = _header(comps, r, ['Componente', 'Planificados', 'Hechos', 'Aciertos', 'Con aciertos', 'Cumplimiento (%)', 'Efectividad (%)']);
    for (var i = 0; i < d.components.length; i++) {
      final c = d.components[i];
      _row(comps, r++, [c.name, c.v.planned, c.v.done, c.v.hits, c.v.scored, c.v.compliance, c.v.effectiveness],
          zebra: i.isOdd);
    }
    _widths(comps, [28, 14, 12, 12, 14, 18, 16]);

    // ── Ejercicios ──
    final ex = excel['Ejercicios'];
    r = _letterhead(ex, 8, 'Por ejercicio · $who', period);
    r = _header(ex, r, ['Componente', 'Código', 'Ejercicio', 'Planificados', 'Hechos', 'Aciertos', 'Cumplimiento (%)', 'Efectividad (%)']);
    var z = 0;
    for (final c in d.components) {
      for (final e in c.exercises) {
        _row(ex, r++, [c.name, e.code, e.name, e.v.planned, e.v.done, e.v.hits, e.v.compliance, e.v.effectiveness],
            zebra: (z++).isOdd);
      }
    }
    _widths(ex, [22, 10, 34, 13, 11, 11, 17, 15]);

    // ── Atletas ──
    if (d.athleteRows.isNotEmpty) {
      final at = excel['Atletas'];
      final keys = d.components.map((c) => c.key).toList();
      final heads = [
        'Atleta',
        'Sesiones hechas',
        'Sesiones',
        'Lanz. hechos',
        'Cumplimiento (%)',
        'Efectividad (%)',
        'RPE',
        for (final c in d.components) 'Efect. ${c.name} (%)',
      ];
      r = _letterhead(at, heads.length, 'Por atleta · $who', period);
      r = _header(at, r, heads);
      for (var i = 0; i < d.athleteRows.length; i++) {
        final a = d.athleteRows[i];
        _row(at, r++, [
          a.name,
          a.sessionsDone,
          a.sessions,
          a.v.done,
          a.v.compliance,
          a.v.effectiveness,
          a.avgRpe,
          for (final k in keys) a.effectivenessByComponent[k],
        ], zebra: i.isOdd);
      }
      _widths(at, [28, 15, 10, 13, 17, 15, 8, for (final _ in keys) 20]);
    }

    // ── Semanas ──
    if (d.weeks.isNotEmpty) {
      final wk = excel['Semanas'];
      final heads = [
        'Semana (lunes)',
        'Planificados',
        'Hechos',
        'Cumplimiento (%)',
        'Efectividad (%)',
        for (final c in d.components) 'Efect. ${c.name} (%)',
      ];
      r = _letterhead(wk, heads.length, 'Evolución semanal · $who', period);
      r = _header(wk, r, heads);
      for (var i = 0; i < d.weeks.length; i++) {
        final w = d.weeks[i];
        _row(wk, r++, [
          formatShortDate(w.weekStart),
          w.v.planned,
          w.v.done,
          w.v.compliance,
          w.v.effectiveness,
          for (final c in d.components) w.effectivenessByComponent[c.key],
        ], zebra: i.isOdd);
      }
      _widths(wk, [16, 13, 11, 17, 15, for (final _ in d.components) 20]);
    }

    return excel.encode() ?? <int>[];
  }

  // ── Helpers ─────────────────────────────────────────────────────────

  static Border _border() => Border(borderStyle: BorderStyle.Thin, borderColorHex: _c(_line));

  static CellIndex _at(int c, int r) => CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r);

  static int _letterhead(Sheet s, int cols, String title, String subtitle) {
    final last = cols - 1 < 1 ? 1 : cols - 1;
    s.merge(_at(0, 0), _at(last, 0));
    s.cell(_at(0, 0))
      ..value = TextCellValue('BOCCIA COACHING')
      ..cellStyle = CellStyle(bold: true, fontSize: 18, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(_navy));
    s.setRowHeight(0, 30);
    s.merge(_at(0, 1), _at(last, 1));
    s.cell(_at(0, 1))
      ..value = TextCellValue(title)
      ..cellStyle = CellStyle(bold: true, fontSize: 11, fontColorHex: _c('#FFFFFF'), backgroundColorHex: _c(_blue));
    s.merge(_at(0, 2), _at(last, 2));
    s.cell(_at(0, 2))
      ..value = TextCellValue('Periodo: $subtitle')
      ..cellStyle = CellStyle(italic: true, fontSize: 10, fontColorHex: _c(_navy), backgroundColorHex: _c(_cream));
    return 4;
  }

  static int _header(Sheet s, int r, List<String> heads) {
    for (var c = 0; c < heads.length; c++) {
      s.cell(_at(c, r))
        ..value = TextCellValue(heads[c])
        ..cellStyle = CellStyle(
          bold: true,
          fontSize: 10,
          fontColorHex: _c('#FFFFFF'),
          backgroundColorHex: _c(_navy),
          textWrapping: TextWrapping.WrapText,
          bottomBorder: _border(),
        );
    }
    s.setRowHeight(r, 30);
    return r + 1;
  }

  static void _row(Sheet s, int r, List<Object?> values, {bool zebra = false}) {
    for (var c = 0; c < values.length; c++) {
      final v = values[c];
      final cell = s.cell(_at(c, r));
      cell.value = switch (v) {
        null => TextCellValue('–'),
        int i => IntCellValue(i),
        double d => DoubleCellValue(d),
        _ => TextCellValue(v.toString()),
      };
      cell.cellStyle = CellStyle(
        fontSize: 10,
        fontColorHex: _c(_ink),
        backgroundColorHex: zebra ? _c(_zebra) : ExcelColor.none,
        bottomBorder: _border(),
        bold: c == 0,
      );
    }
  }

  static void _widths(Sheet s, List<double> w) {
    for (var c = 0; c < w.length; c++) {
      s.setColumnWidth(c, w[c]);
    }
  }
}

/// Hoja de vida deportiva a Excel (.xlsx) con el membrete de la marca:
/// hojas Perfil, Participaciones y Temporadas.
class AthleteCareerExcelExport {
  /// Genera y guarda el archivo. Devuelve (nombre, ruta) — ruta null en web.
  static Future<(String, String?)> export(AthleteCareerProfile p, AthleteCareerStats s) async {
    final bytes = buildBytes(p, s);
    final fileName = '${careerFileStem(p.name)}.xlsx';
    final path = await saveReportFile(Uint8List.fromList(bytes), fileName,
        mimeType: TrainingExcelExport.xlsxMimeType);
    return (fileName, path);
  }

  static List<int> buildBytes(AthleteCareerProfile p, AthleteCareerStats s) {
    final excel = Excel.createExcel();
    final def = excel.getDefaultSheet() ?? 'Sheet1';
    final profile = excel['Perfil'];
    if (def != 'Perfil' && excel.sheets.containsKey(def)) excel.delete(def);
    excel.setDefaultSheet('Perfil');

    final period = s.first == null ? 'Sin participaciones' : '${s.first!.year} - ${s.last!.year}';
    String years(int? v) => v == null ? '-' : '$v';

    // ── Perfil y palmarés ──
    var r = TrainingExcelExport._letterhead(profile, 2, 'Hoja de vida deportiva · ${p.name}', period);
    r = TrainingExcelExport._header(profile, r, ['Dato', 'Valor']);
    final best = s.best;
    final kv = <(String, Object?)>[
      ('Deportista', p.name),
      ('Equipo', p.teamName),
      ('Clasificación', p.category),
      ('Club', p.club),
      ('País', p.country),
      ('Documento', p.document),
      ('Fecha de nacimiento', p.birthDate == null ? null : careerDate(p.birthDate)),
      ('Edad', p.age),
      ('Género', p.genderLabel),
      ('Mano dominante', p.handLabel),
      ('Inicio en la boccia', p.sportStart == null ? null : careerDate(p.sportStart)),
      ('Años en la boccia', years(p.yearsInSport)),
      ('Estado', p.active ? 'Activo' : 'Inactivo'),
      ('Torneos', s.tournaments),
      ('Medallas de oro', s.gold),
      ('Medallas de plata', s.silver),
      ('Medallas de bronce', s.bronze),
      ('Podios (%)', double.parse(s.podiumRate.toStringAsFixed(1))),
      ('Temporadas compitiendo', s.seasons),
      ('Primer torneo', s.first == null ? null : careerDate(s.first)),
      ('Último torneo', s.last == null ? null : careerDate(s.last)),
      for (final l in AchievementLevel.values.reversed) ('Torneos ${l.label.toLowerCase()}es', s.byLevel[l] ?? 0),
      ('Mejor resultado', best == null ? null : '${careerResult(best)} · ${best.tournament} (${best.eventDate.year})'),
    ];
    for (var i = 0; i < kv.length; i++) {
      TrainingExcelExport._row(profile, r++, [kv[i].$1, kv[i].$2], zebra: i.isOdd);
    }
    TrainingExcelExport._widths(profile, [28, 60]);

    // ── Participaciones ──
    final parts = excel['Participaciones'];
    const heads = ['Fecha', 'Torneo', 'Nivel', 'Lugar', 'Equipo o club', 'Categoría', 'Modalidad', 'Resultado', 'Puesto', 'Entrenador', 'Notas'];
    r = TrainingExcelExport._letterhead(parts, heads.length, 'Historial de participaciones · ${p.name}', period);
    r = TrainingExcelExport._header(parts, r, heads);
    for (var i = 0; i < s.items.length; i++) {
      final a = s.items[i];
      TrainingExcelExport._row(parts, r++, [
        careerDate(a.eventDate),
        a.tournament,
        a.level.label,
        careerPlace(a),
        (a.teamName ?? '').trim().isEmpty ? null : a.teamName!.trim(),
        a.category,
        kAchievementModalities[a.modality ?? ''],
        a.medal.label,
        a.position,
        (a.coachName ?? '').trim().isEmpty ? null : a.coachName!.trim(),
        (a.notes ?? '').trim().isEmpty ? null : a.notes!.trim(),
      ], zebra: i.isOdd);
    }
    TrainingExcelExport._widths(parts, [12, 36, 14, 26, 28, 11, 13, 14, 9, 26, 40]);

    // ── Por equipo o club ──
    if (s.byTeam.isNotEmpty) {
      final teams = excel['Por equipo'];
      const th = ['Equipo o club', 'Actual', 'Torneos', 'Oro', 'Plata', 'Bronce'];
      r = TrainingExcelExport._letterhead(teams, th.length, 'Logros por equipo o club · ${p.name}', period);
      r = TrainingExcelExport._header(teams, r, th);
      for (var i = 0; i < s.byTeam.length; i++) {
        final t = s.byTeam[i];
        TrainingExcelExport._row(teams, r++, [t.name, t.current ? 'Sí' : 'No', t.tournaments, t.gold, t.silver, t.bronze],
            zebra: i.isOdd);
      }
      TrainingExcelExport._widths(teams, [36, 10, 10, 8, 8, 8]);
    }

    // ── Temporadas ──
    final seasons = excel['Temporadas'];
    const sh = ['Temporada', 'Torneos', 'Oro', 'Plata', 'Bronce', 'Podios', 'Mejor resultado'];
    r = TrainingExcelExport._letterhead(seasons, sh.length, 'Trayectoria por temporada · ${p.name}', period);
    r = TrainingExcelExport._header(seasons, r, sh);
    for (var i = 0; i < s.years.length; i++) {
      final y = s.years[i];
      TrainingExcelExport._row(seasons, r++, [
        '${y.year}',
        y.tournaments,
        y.gold,
        y.silver,
        y.bronze,
        y.podiums,
        y.best == null ? null : '${careerResult(y.best!)} · ${y.best!.tournament}',
      ], zebra: i.isOdd);
    }
    TrainingExcelExport._widths(seasons, [12, 10, 8, 8, 8, 9, 50]);

    return excel.encode() ?? <int>[];
  }
}

/// Tallas y medidas del equipo a Excel (.xlsx), para pedir uniformes e
/// implementación deportiva: una hoja por deportista y un resumen de cuántas
/// prendas de cada talla se necesitan.
class TeamSizesExcelExport {
  static Future<(String, String?)> export(List<TeamMember> members, {required String teamName}) async {
    final bytes = buildBytes(members, teamName: teamName);
    final team = teamName.trim().replaceAll(RegExp(r'[^\wÁÉÍÓÚáéíóúÑñÜü\s-]'), '').replaceAll(RegExp(r'\s+'), '_');
    final now = DateTime.now();
    final fileName =
        'Tallas_${team}_${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.xlsx';
    final path = await saveReportFile(Uint8List.fromList(bytes), fileName, mimeType: TrainingExcelExport.xlsxMimeType);
    return (fileName, path);
  }

  static List<int> buildBytes(List<TeamMember> members, {required String teamName}) {
    final excel = Excel.createExcel();
    final def = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel['Tallas'];
    if (def != 'Tallas' && excel.sheets.containsKey(def)) excel.delete(def);
    excel.setDefaultSheet('Tallas');

    final list = [...members]..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
    final date = formatShortDate(DateTime.now());
    const heads = [
      'Deportista', 'Documento', 'Clasificación', 'Camiseta', 'Chaqueta', 'Pantalón', 'Calzado',
      'Estatura (cm)', 'Peso (kg)', 'Observaciones',
    ];
    var r = TrainingExcelExport._letterhead(sheet, heads.length, 'Tallas y medidas · $teamName', date);
    r = TrainingExcelExport._header(sheet, r, heads);
    for (var i = 0; i < list.length; i++) {
      final m = list[i];
      final z = m.sizes;
      TrainingExcelExport._row(sheet, r++, [
        m.fullName.trim(),
        m.dni.trim().isEmpty ? null : m.dni.trim(),
        m.category,
        z.shirtSize,
        z.jacketSize,
        z.pantsSize,
        z.shoeSize,
        z.heightCm,
        z.weightKg,
        z.notes,
      ], zebra: i.isOdd);
    }
    TrainingExcelExport._widths(sheet, [30, 16, 13, 11, 11, 11, 10, 13, 11, 40]);

    // ── Resumen para el pedido ──
    final summary = excel['Pedido'];
    r = TrainingExcelExport._letterhead(summary, 3, 'Cantidades por talla · $teamName', date);
    r = TrainingExcelExport._header(summary, r, ['Prenda', 'Talla', 'Cantidad']);
    var z = 0;
    for (final (label, pick) in <(String, String? Function(TeamMember))>[
      ('Camiseta', (m) => m.sizes.shirtSize),
      ('Chaqueta', (m) => m.sizes.jacketSize),
      ('Pantalón', (m) => m.sizes.pantsSize),
      ('Calzado', (m) => m.sizes.shoeSize),
    ]) {
      final counts = <String, int>{};
      var missing = 0;
      for (final m in list) {
        final v = pick(m);
        if (v == null || v.trim().isEmpty) {
          missing++;
        } else {
          counts[v] = (counts[v] ?? 0) + 1;
        }
      }
      final keys = counts.keys.toList()..sort(_sizeOrder);
      for (final k in keys) {
        TrainingExcelExport._row(summary, r++, [label, k, counts[k]], zebra: (z++).isOdd);
      }
      if (missing > 0) TrainingExcelExport._row(summary, r++, [label, 'Sin registrar', missing], zebra: (z++).isOdd);
    }
    TrainingExcelExport._widths(summary, [16, 16, 12]);

    return excel.encode() ?? <int>[];
  }

  /// XS < S < M < L < XL < XXL < XXXL; números (infantiles y calzado) en orden numérico.
  static int _sizeOrder(String a, String b) {
    const order = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'XXXL'];
    final na = double.tryParse(a), nb = double.tryParse(b);
    if (na != null && nb != null) return na.compareTo(nb);
    if (na != null) return -1;
    if (nb != null) return 1;
    final ia = order.indexOf(a), ib = order.indexOf(b);
    if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
    return a.compareTo(b);
  }
}

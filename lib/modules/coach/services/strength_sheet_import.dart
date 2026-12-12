import 'dart:typed_data';

import 'package:excel/excel.dart';

/// Un lanzamiento de la planilla "CONTROL FUERZA".
class SheetThrow {
  final int order;
  final int box;
  final double distance;
  final int score;

  /// Desviación lateral -5..5 (negativo izquierda, positivo derecha); null si no se midió.
  final int? deviation;

  const SheetThrow({
    required this.order,
    required this.box,
    required this.distance,
    required this.score,
    this.deviation,
  });

  bool get isHit => score >= StrengthSheet.effectiveScore;

  Map<String, dynamic> toJson() => {
        'throwOrder': order,
        'boxNumber': box,
        'targetDistance': distance,
        'scoreObtained': score,
        if (deviation != null) 'deviation': deviation,
      };
}

/// Evaluación de fuerza leída de un Excel hecho a mano.
class StrengthSheet {
  static const int totalThrows = 36;
  static const int maxScore = 5;
  static const int effectiveScore = 3;
  static const int maxDeviation = 5;
  static const int maxBox = 18;

  final List<SheetThrow> throws;

  /// Fecha propuesta a partir del nombre del archivo (p. ej. 1._W_31_07_26 → 31/07/2026).
  final DateTime? dateFromName;

  const StrengthSheet({required this.throws, this.dateFromName});

  int get hits => throws.where((t) => t.isHit).length;
  int get points => throws.fold(0, (s, t) => s + t.score);

  /// Lanzamientos efectivos (calificación ≥ 3) sobre 36, en %; igual que la app.
  double get accuracy => hits * 100 / totalThrows;

  /// Puntos sobre el máximo (36 × 5), en %; igual que la app.
  double get effectiveness => points * 100 / (totalThrows * maxScore);

  bool get hasDeviation => throws.any((t) => t.deviation != null);

  /// Huella para detectar el mismo archivo subido dos veces.
  String get fingerprint => throws.map((t) => t.score).join(',');
}

/// Error de lectura con un mensaje para mostrar tal cual.
class StrengthSheetException implements Exception {
  final String message;
  const StrengthSheetException(this.message);
  @override
  String toString() => message;
}

/// Lee la hoja "CONTROL FUERZA" de las planillas de evaluación hechas a mano.
///
/// Busca las filas por su rótulo en la columna C ("Número de Cajón", "Distancia",
/// "Calificación (0-5)") y toma los 36 lanzamientos desde la columna D. La fila
/// siguiente a la calificación es la desviación lateral (en la planilla se rotula
/// "Mano Izquierda", pero son valores de -5 a 5).
abstract final class StrengthSheetParser {
  static const String sheetName = 'CONTROL FUERZA';
  static const int _labelCol = 2; // C
  static const int _firstCol = 3; // D

  static StrengthSheet parse(Uint8List bytes, {String? fileName}) {
    final Excel book;
    try {
      book = Excel.decodeBytes(bytes);
    } catch (_) {
      throw const StrengthSheetException(
          'No se pudo abrir el archivo. Debe ser un Excel (.xlsx).');
    }

    Sheet? sheet;
    for (final entry in book.tables.entries) {
      if (_norm(entry.key) == _norm(sheetName)) sheet = entry.value;
    }
    if (sheet == null) {
      throw const StrengthSheetException(
          'El archivo no tiene la hoja "CONTROL FUERZA".');
    }
    final rows = sheet.rows;

    int? find(String prefix) {
      for (var r = 0; r < rows.length; r++) {
        if (_norm(_text(_at(rows[r], _labelCol))).startsWith(prefix)) return r;
      }
      return null;
    }

    final boxRow = find('numero de cajon');
    final distRow = find('distancia');
    final scoreRow = find('calificacion');
    if (boxRow == null || distRow == null || scoreRow == null) {
      throw const StrengthSheetException(
          'No se encontraron las filas "Número de Cajón", "Distancia" y '
          '"Calificación" en la hoja CONTROL FUERZA.');
    }
    final devRow = scoreRow + 1 < rows.length &&
            !_norm(_text(_at(rows[scoreRow + 1], _labelCol))).startsWith('acierto')
        ? scoreRow + 1
        : null;

    final throws = <SheetThrow>[];
    for (var i = 0; i < StrengthSheet.totalThrows; i++) {
      final n = i + 1;
      final col = _firstCol + i;
      final box = _num(_at(rows[boxRow], col));
      final dist = _num(_at(rows[distRow], col));
      final score = _num(_at(rows[scoreRow], col));
      final dev = devRow == null ? null : _num(_at(rows[devRow], col));

      if (box == null || box != box.roundToDouble() || box < 1 || box > StrengthSheet.maxBox) {
        throw StrengthSheetException('Lanzamiento $n: falta el cajón o no está entre 1 y 18.');
      }
      if (dist == null || dist < 1.5 || dist > 10) {
        throw StrengthSheetException('Lanzamiento $n: falta la distancia o no está entre 1,5 y 10 m.');
      }
      if (score == null) {
        throw StrengthSheetException('Lanzamiento $n: falta la calificación.');
      }
      if (score != score.roundToDouble() || score < 0 || score > StrengthSheet.maxScore) {
        throw StrengthSheetException('Lanzamiento $n: la calificación debe ser un entero de 0 a 5.');
      }
      if (dev != null &&
          (dev != dev.roundToDouble() || dev.abs() > StrengthSheet.maxDeviation)) {
        throw StrengthSheetException('Lanzamiento $n: la desviación debe ser un entero de -5 a 5.');
      }
      throws.add(SheetThrow(
        order: n,
        box: box.toInt(),
        distance: dist,
        score: score.toInt(),
        deviation: dev?.toInt(),
      ));
    }
    return StrengthSheet(throws: throws, dateFromName: dateFromFileName(fileName));
  }

  /// "1._W_31_07_26.xlsx" → 31/07/2026; "6._W_08_12_2026" → 08/12/2026.
  static DateTime? dateFromFileName(String? name) {
    if (name == null) return null;
    final m = RegExp(r'(\d{1,2})[_\-. ](\d{1,2})[_\-. ](\d{4}|\d{2})(?!\d)').firstMatch(name);
    if (m == null) return null;
    final d = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    var y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    final date = DateTime(y, mo, d);
    if (date.month != mo || date.day != d) return null; // 31/02 y similares
    return date.isAfter(DateTime.now()) ? null : date;
  }

  static Data? _at(List<Data?> row, int col) => col < row.length ? row[col] : null;

  static String _text(Data? d) {
    final v = d?.value;
    if (v == null) return '';
    return v.toString();
  }

  static double? _num(Data? d) {
    final v = d?.value;
    return switch (v) {
      null => null,
      IntCellValue(:final value) => value.toDouble(),
      DoubleCellValue(:final value) => value,
      TextCellValue() => double.tryParse(v.toString().trim().replaceAll(',', '.')),
      _ => null,
    };
  }

  static String _norm(String s) {
    const from = 'áéíóúüñÁÉÍÓÚÜÑ';
    const to = 'aeiouunAEIOUUN';
    final b = StringBuffer();
    for (final ch in s.trim().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }
}

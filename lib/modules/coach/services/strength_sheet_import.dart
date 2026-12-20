import 'dart:typed_data';

import 'package:excel/excel.dart';

/// Un lanzamiento de la planilla "CONTROL FUERZA".
class SheetThrow {
  final int order;

  /// Cajón 1-18; null en el formato anterior, que no lo registraba.
  final int? box;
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
        'boxNumber': box ?? 0, // 0 = cajón no registrado
        'targetDistance': distance,
        'scoreObtained': score,
        if (deviation != null) 'deviation': deviation,
      };
}

/// Evaluación de fuerza leída de un Excel hecho a mano.
class StrengthSheet {
  /// Prueba actual: 36 lanzamientos con cajón y desviación.
  static const int totalThrows = 36;

  /// Versión anterior de la prueba: 34 lanzamientos, sin cajón ni desviación.
  static const int previousThrows = 34;
  static const List<int> allowedThrows = [previousThrows, totalThrows];
  static const int maxScore = 5;
  static const int effectiveScore = 3;
  static const int maxDeviation = 5;
  static const int maxBox = 18;

  final List<SheetThrow> throws;

  /// Fecha propuesta: la del nombre del archivo (1._W_31_07_26 → 31/07/2026) o,
  /// si el nombre no la trae, la de la hoja DATOS.
  final DateTime? proposedDate;

  /// De dónde salió [proposedDate]: 'nombre', 'datos' o null.
  final String? dateSource;

  /// Nombre del atleta escrito en la hoja DATOS, si lo tiene.
  final String? athleteName;

  const StrengthSheet({
    required this.throws,
    this.proposedDate,
    this.dateSource,
    this.athleteName,
  });

  int get count => throws.length;
  bool get isPreviousFormat => count == previousThrows;
  int get hits => throws.where((t) => t.isHit).length;
  int get points => throws.fold(0, (s, t) => s + t.score);
  int get maxPoints => count * maxScore;

  /// Lanzamientos efectivos (calificación ≥ 3) sobre el total, en %; igual que la app.
  double get accuracy => count == 0 ? 0 : hits * 100 / count;

  /// Puntos sobre el máximo (lanzamientos × 5), en %; igual que la app.
  double get effectiveness => maxPoints == 0 ? 0 : points * 100 / maxPoints;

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

/// Lee la hoja "CONTROL FUERZA" de las planillas de evaluación hechas a mano, en sus
/// dos versiones: la actual (36 lanzamientos, con cajón y desviación lateral) y la
/// anterior (34 lanzamientos, solo distancia y calificación). Los lanzamientos van
/// desde la columna D; la columna C tiene los rótulos.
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
    Sheet? datos;
    for (final entry in book.tables.entries) {
      if (_norm(entry.key) == _norm(sheetName)) sheet = entry.value;
      if (_norm(entry.key) == 'datos') datos = entry.value;
    }
    if (sheet == null) {
      throw const StrengthSheetException(
          'El archivo no tiene la hoja "CONTROL FUERZA".');
    }
    final rows = sheet.rows;

    // Fila que numera los lanzamientos: 1, 2, 3… desde la columna D.
    int? seqRow;
    var count = 0;
    for (var r = 0; r < rows.length && seqRow == null; r++) {
      var n = 0;
      while (_num(_at(rows[r], _firstCol + n)) == n + 1) {
        n++;
      }
      if (n >= 30) {
        seqRow = r;
        count = n;
      }
    }
    if (seqRow == null) {
      throw const StrengthSheetException(
          'No se encontró la fila con la numeración de los lanzamientos (1, 2, 3…).');
    }
    if (!StrengthSheet.allowedThrows.contains(count)) {
      throw StrengthSheetException(
          'La prueba trae $count lanzamientos; se aceptan de 36 (formato actual) o de 34 (formato anterior).');
    }

    int? find(String prefix) {
      for (var r = 0; r < rows.length; r++) {
        if (_norm(_text(_at(rows[r], _labelCol))).startsWith(prefix)) return r;
      }
      return null;
    }

    // Formato actual: filas rotuladas "Número de Cajón", "Distancia", "Calificación (0-5)"
    // y debajo la desviación (rotulada "Mano Izquierda", con valores de -5 a 5).
    // Formato anterior: sin rótulos; debajo de la numeración vienen la distancia y la
    // calificación 0-5 (su fila "calificacion" es el acierto 0/1, no la nota).
    final boxRow = find('numero de cajon');
    final int distRow;
    final int scoreRow;
    int? devRow;
    if (boxRow != null) {
      final d = find('distancia');
      final c = find('calificacion');
      if (d == null || c == null) {
        throw const StrengthSheetException(
            'No se encontraron las filas "Distancia" y "Calificación" en la hoja CONTROL FUERZA.');
      }
      distRow = d;
      scoreRow = c;
      devRow = scoreRow + 1 < rows.length &&
              !_norm(_text(_at(rows[scoreRow + 1], _labelCol))).startsWith('acierto')
          ? scoreRow + 1
          : null;
    } else {
      distRow = seqRow + 1;
      scoreRow = seqRow + 2;
      if (scoreRow >= rows.length) {
        throw const StrengthSheetException('Faltan las filas de distancia y calificación.');
      }
    }

    final throws = <SheetThrow>[];
    for (var i = 0; i < count; i++) {
      final n = i + 1;
      final col = _firstCol + i;
      final box = boxRow == null ? null : _num(_at(rows[boxRow], col));
      final dist = _num(_at(rows[distRow], col));
      final score = _num(_at(rows[scoreRow], col));
      final dev = devRow == null ? null : _num(_at(rows[devRow], col));

      if (boxRow != null &&
          (box == null || box != box.roundToDouble() || box < 1 || box > StrengthSheet.maxBox)) {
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
        box: box?.toInt(),
        distance: dist,
        score: score.toInt(),
        deviation: dev?.toInt(),
      ));
    }

    final fromName = dateFromFileName(fileName);
    final fromDatos = fromName == null && datos != null ? _datosDate(datos.rows) : null;
    return StrengthSheet(
      throws: throws,
      proposedDate: fromName ?? fromDatos,
      dateSource: fromName != null ? 'nombre' : fromDatos != null ? 'datos' : null,
      athleteName: datos == null ? null : _datosValue(datos.rows, 'nombre'),
    );
  }

  /// Valor escrito a la derecha del rótulo (p. ej. "Nombre:") en la hoja DATOS.
  static String? _datosValue(List<List<Data?>> rows, String label) {
    for (final row in rows) {
      for (var c = 0; c < row.length; c++) {
        if (!_norm(_text(row[c])).startsWith(label)) continue;
        for (var k = c + 1; k < row.length; k++) {
          final t = _text(row[k]).trim();
          if (t.isNotEmpty) return t;
        }
        return null;
      }
    }
    return null;
  }

  /// Fecha de la hoja DATOS (rótulo "Fecha:"), si es válida y no es futura.
  static DateTime? _datosDate(List<List<Data?>> rows) {
    for (final row in rows) {
      for (var c = 0; c < row.length; c++) {
        if (!_norm(_text(row[c])).startsWith('fecha')) continue;
        for (var k = c + 1; k < row.length; k++) {
          final d = _date(row[k]);
          if (d != null) return d.isAfter(DateTime.now()) || d.year < 2000 ? null : d;
        }
        return null;
      }
    }
    return null;
  }

  static DateTime? _date(Data? d) {
    final v = d?.value;
    return switch (v) {
      DateCellValue(:final year, :final month, :final day) => DateTime(year, month, day),
      DateTimeCellValue(:final year, :final month, :final day) => DateTime(year, month, day),
      // Número de serie de Excel (días desde 30/12/1899) si la celda no trae formato de fecha.
      DoubleCellValue(:final value) when value > 30000 && value < 80000 =>
        DateTime(1899, 12, 30).add(Duration(days: value.floor())),
      IntCellValue(:final value) when value > 30000 && value < 80000 =>
        DateTime(1899, 12, 30).add(Duration(days: value)),
      _ => null,
    };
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

import 'dart:typed_data';

import 'package:boccia_coaching_app/modules/coach/services/strength_sheet_import.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

// Datos reales de 1._W_31_07_26.xlsx (hoja CONTROL FUERZA).
const _boxes = [8, 3, 16, 11, 4, 15, 12, 1, 18, 7, 2, 13, 10, 5, 14, 9, 6, 17, 12, 5, 18, 11, 2, 17, 8, 1, 14, 7, 4, 15, 10, 3, 16, 9, 6, 13];
const _dist = ['5.0', '2.5', '9.0', '6.5', '3.0', '8.5', '7.0', '1.5', '10.0', '4.5', '2.0', '7.5', '6.0', '3.5', '8.0', '5.5', '4.0', '9.5', '7.0', '3.5', '10.0', '6.5', '2.0', '9.5', '5.0', '1.5', '8.0', '4.5', '3.0', '8.5', '6.0', '2.5', '9.0', '5.5', '4.0', '7.5'];
const _scores = [0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 4, 2, 0, 0, 2, 3, 1, 0, 0, 0, 0, 5, 0, 0, 5, 0, 2, 3, 0, 0, 4, 0, 0, 2, 3];
const _dev = [3, 1, 0, 0, 0, 1, 0, 3, 0, 2, 5, 0, 0, 3, 0, 0, 0, 2, 0, 0, 0, 0, 4, 0, 1, 5, 0, 0, 0, 0, 0, 0, 0, 0, 3, -1];

Uint8List _book({List<num?>? scores, String sheet = 'CONTROL FUERZA'}) {
  final book = Excel.createExcel();
  final sh = book[sheet];
  void put(int col, int row, CellValue v) =>
      sh.updateCell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row), v);
  put(2, 0, TextCellValue('Número de lanzamiento'));
  put(2, 1, TextCellValue('Número de Cajón '));
  put(2, 2, TextCellValue('Distancia'));
  put(2, 3, TextCellValue('Calificación (0-5)'));
  put(2, 4, TextCellValue('Mano Izquierda'));
  put(2, 5, TextCellValue('Aciertos '));
  final sc = scores ?? _scores;
  for (var i = 0; i < 36; i++) {
    put(3 + i, 0, DoubleCellValue(i + 1.0));
    put(3 + i, 1, DoubleCellValue(_boxes[i].toDouble()));
    put(3 + i, 2, TextCellValue(_dist[i])); // en la planilla la distancia es texto
    if (i < sc.length && sc[i] != null) put(3 + i, 3, DoubleCellValue(sc[i]!.toDouble()));
    put(3 + i, 4, IntCellValue(_dev[i]));
  }
  return Uint8List.fromList(book.encode()!);
}

void main() {
  test('lee la planilla y da las mismas cifras que el Excel', () {
    final s = StrengthSheetParser.parse(_book(), fileName: '1._W_31_07_26.xlsx');
    expect(s.throws, hasLength(36));
    expect(s.throws.first.box, 8);
    expect(s.throws.first.distance, 5.0);
    expect(s.throws[7].score, 2);
    expect(s.throws.last.deviation, -1);
    expect(s.hits, 7);
    expect(s.points, 38);
    expect(s.accuracy.toStringAsFixed(2), '19.44');
    expect(s.effectiveness.toStringAsFixed(2), '21.11');
    expect(s.dateFromName, DateTime(2026, 7, 31));
  });

  test('avisa si falta la hoja o una calificación', () {
    expect(() => StrengthSheetParser.parse(_book(sheet: 'OTRA')),
        throwsA(isA<StrengthSheetException>()));
    final faltante = List<num?>.from(_scores)..[10] = null;
    expect(
        () => StrengthSheetParser.parse(_book(scores: faltante)),
        throwsA(predicate((e) => e is StrengthSheetException && e.message.contains('Lanzamiento 11'))));
    final fuera = List<num?>.from(_scores)..[0] = 7;
    expect(() => StrengthSheetParser.parse(_book(scores: fuera)),
        throwsA(isA<StrengthSheetException>()));
  });

  test('fecha a partir del nombre del archivo', () {
    expect(StrengthSheetParser.dateFromFileName('2._W_31_07_26.xlsx'), DateTime(2026, 7, 31));
    expect(StrengthSheetParser.dateFromFileName('6._W_08_12_2026.xlsx'), DateTime(2026, 12, 8));
    expect(StrengthSheetParser.dateFromFileName('prueba.xlsx'), isNull);
    expect(StrengthSheetParser.dateFromFileName('x_31_02_2026.xlsx'), isNull);
  });
}

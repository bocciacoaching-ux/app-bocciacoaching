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
    expect(s.proposedDate, DateTime(2026, 7, 31));
    expect(s.dateSource, 'nombre');
    expect(s.isPreviousFormat, isFalse);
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

  test('lee el formato anterior de 34 lanzamientos (sin cajón ni desviación)', () {
    // Datos reales de Sep_23_BC4_EUCLIDES_GRISALES.xlsx.
    const dist = ['7.0', '3.0', '5.0', '1.5', '9.5', '4.0', '8.0', '2.0', '6.0', '7.5', '3.5', '6.5', '9.0', '4.5', '2.5', '7.0', '1.5', '5.5', '8.5', '3.5', '5.0', '8.0', '2.0', '5.5', '9.5', '3.0', '4.5', '7.5', '2.5', '6.0', '9.0', '4.0', '8.5', '6.5'];
    const notas = [0, 1, 3, 4, 0, 5, 2, 4, 0, 0, 5, 0, 1, 4, 2, 2, 5, 4, 0, 4, 4, 0, 5, 4, 0, 3, 4, 0, 4, 2, 1, 4, 4, 3];
    final book = Excel.createExcel();
    final sh = book['CONTROL FUERZA'];
    void put(Sheet t, int col, int row, CellValue v) =>
        t.updateCell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row), v);
    put(sh, 2, 0, TextCellValue('BOCCIA'));
    put(sh, 2, 3, TextCellValue('calificacion')); // en este formato es el acierto 0/1
    for (var i = 0; i < 34; i++) {
      put(sh, 3 + i, 0, DoubleCellValue(i + 1.0));
      put(sh, 3 + i, 1, TextCellValue(dist[i]));
      put(sh, 3 + i, 2, DoubleCellValue(notas[i].toDouble()));
      put(sh, 3 + i, 3, IntCellValue(notas[i] >= 3 ? 1 : 0));
    }
    final datos = book['DATOS'];
    put(datos, 1, 2, TextCellValue('Nombre:'));
    put(datos, 2, 2, TextCellValue('EUCLIDES GRISALES'));
    put(datos, 1, 10, TextCellValue('Fecha:'));
    put(datos, 2, 10, DateCellValue(year: 2023, month: 10, day: 4));

    final s = StrengthSheetParser.parse(Uint8List.fromList(book.encode()!),
        fileName: 'Sep_23_BC4_EUCLIDES_GRISALES.xlsx');
    expect(s.count, 34);
    expect(s.isPreviousFormat, isTrue);
    expect(s.throws.first.box, isNull);
    expect(s.throws.first.toJson()['boxNumber'], 0);
    expect(s.hasDeviation, isFalse);
    expect(s.throws[2].score, 3); // la nota, no el acierto
    // Igual que el Excel: 18 aciertos (52,9 %) y 84 de 170 puntos (49,4 %).
    expect(s.hits, 18);
    expect(s.points, 84);
    expect(s.maxPoints, 170);
    expect(s.accuracy.toStringAsFixed(2), '52.94');
    expect(s.effectiveness.toStringAsFixed(2), '49.41');
    expect(s.athleteName, 'EUCLIDES GRISALES');
    expect(s.proposedDate, DateTime(2023, 10, 4));
    expect(s.dateSource, 'datos');
  });

  test('fecha a partir del nombre del archivo', () {
    expect(StrengthSheetParser.dateFromFileName('2._W_31_07_26.xlsx'), DateTime(2026, 7, 31));
    expect(StrengthSheetParser.dateFromFileName('6._W_08_12_2026.xlsx'), DateTime(2026, 12, 8));
    expect(StrengthSheetParser.dateFromFileName('prueba.xlsx'), isNull);
    expect(StrengthSheetParser.dateFromFileName('x_31_02_2026.xlsx'), isNull);
  });
}

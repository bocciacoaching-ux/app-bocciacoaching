import 'package:boccia_coaching_app/core/services/session_schedule_service.dart';
import 'package:boccia_coaching_app/modules/coach/widgets/session_schedule_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final o = SessionScheduleOptions.fromJson({
    'trainingSessionId': 's1',
    'date': '2026-12-09T00:00:00',
    'scheduledTime': '08:00',
    'athleteId': 'a',
    'athleteName': 'Ana Z',
    'canMove': true,
    'today': '2026-12-08T00:00:00',
    'athletes': [
      {'athleteId': 'a', 'name': 'Ana Z', 'from': '2026-12-08', 'to': '2026-12-20'},
      {'athleteId': 'b', 'name': 'Beto Z', 'from': '2026-12-08', 'to': '2027-01-10'},
    ],
  });

  test('lee las opciones y el rango de cada atleta', () {
    expect(o.date, DateTime(2026, 12, 9));
    expect(o.scheduledTime, '08:00');
    expect(o.canMove, isTrue);
    expect(o.athletes.first.covers(DateTime(2026, 12, 20)), isTrue);
    expect(o.athletes.first.covers(DateTime(2026, 12, 21)), isFalse);
  });

  test('el último día elegible depende de los atletas marcados', () {
    expect(o.lastDay({'a'}), DateTime(2026, 12, 20));
    expect(o.lastDay(), DateTime(2027, 1, 10));
  });

  test('fecha del día en formato de la API y en texto', () {
    expect(SessionScheduleService.day(DateTime(2026, 1, 5)), '2026-01-05');
    expect(scheduleDateLabel(DateTime(2026, 12, 16)), 'miércoles 16 dic 2026');
  });

  test('sin hora programada', () {
    final x = SessionScheduleOptions.fromJson({'date': '2026-12-09', 'scheduledTime': ' '});
    expect(x.scheduledTime, isNull);
    expect(x.athletes, isEmpty);
  });
}

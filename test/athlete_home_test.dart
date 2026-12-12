import 'package:boccia_coaching_app/core/reports/athlete_home.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee "mi resumen" del atleta', () {
    final s = AthleteHomeSummary.fromJson({
      'today': '2026-12-12T00:00:00',
      'todaySessions': [
        {'trainingSessionId': 'a', 'microcycleNumber': 14, 'duration': 48, 'status': 'programada', 'parts': 3, 'throws': 120},
      ],
      'week': [
        {'date': '2026-12-07', 'status': 'done', 'sessions': 1, 'done': 1},
        {'date': '2026-12-09', 'status': 'missed', 'sessions': 1, 'done': 0},
      ],
      'weekLoad': 720,
      'monthDone': 2,
      'monthDue': 3,
      'monthCompliance': 66.7,
      'wellness': [
        {'date': '2026-12-12', 'score': 4.2, 'level': 'Green'},
      ],
      'wellnessAverage': 4.2,
      'tests': [
        {
          'key': 'fuerza', 'label': 'Fuerza', 'last': 30.6, 'previous': 38.9, 'lastDate': '2026-12-08',
          'points': [
            {'date': '2026-11-09', 'value': 38.9},
            {'date': '2026-12-08', 'value': 30.6},
          ],
        },
      ],
      'nextEvent': {'name': 'Campeonato Nacional', 'startDate': '2027-01-04', 'daysLeft': 23},
    });

    expect(s.todaySessions.single.isDone, isFalse);
    expect(s.todaySessions.single.throws, 120);
    expect(s.week.map((d) => d.status), ['done', 'missed']);
    expect(s.wellnessToday?.level, 'Green');
    expect(s.test('fuerza')!.delta!.toStringAsFixed(1), '-8.3');
    expect(s.test('fuerza')!.points, hasLength(2));
    expect(s.test('direccion'), isNull);
    expect(s.nextEvent!.daysLeft, 23);
  });
}

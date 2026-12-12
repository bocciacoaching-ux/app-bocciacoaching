import 'package:boccia_coaching_app/core/reports/athlete_home.dart';
import 'package:boccia_coaching_app/core/reports/team_wellness.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> rec(String id, String date, double avg, String level, {int dim = 4, int sleep = 4}) => {
      'athleteId': id,
      'date': '${date}T00:00:00',
      'sleep': sleep,
      'fatigue': dim,
      'musclePain': dim,
      'stress': dim,
      'mood': dim,
      'totalScore': (avg * 5).round(),
      'averageScore': avg,
      'readinessLevel': level,
    };

void main() {
  final history = TeamWellnessHistory.fromJson({
    'from': '2026-11-13',
    'to': '2026-12-12',
    'athletes': [
      {'athleteId': 'a', 'athleteName': 'Ana'},
      {'athleteId': 'b', 'athleteName': 'Beto'},
      {'athleteId': 'c', 'athleteName': 'Caro'},
      {'athleteId': 'd', 'athleteName': 'Dani'},
    ],
    'records': [
      // Ana: estable en 4,4 y hoy cae a 3,0 (sueño 1, fatiga 2).
      for (final d in ['2026-12-07', '2026-12-08', '2026-12-09', '2026-12-10', '2026-12-11'])
        rec('a', d, 4.4, 'Green'),
      rec('a', '2026-12-12', 3.0, 'Yellow', dim: 4, sleep: 1),
      // Beto: dos rojos en la semana.
      rec('b', '2026-12-06', 2.4, 'Red'),
      rec('b', '2026-12-10', 2.8, 'Red'),
      rec('b', '2026-12-12', 4.0, 'Green'),
      // Caro: respondió hace 3 días y no más.
      rec('c', '2026-12-09', 4.6, 'Green'),
      // Dani: nunca respondió.
      // Registro duplicado del mismo día: queda el último.
      rec('c', '2026-12-09', 4.2, 'Green'),
    ],
  });
  final today = DateTime(2026, 12, 12);
  final a = TeamWellnessAnalytics(history, today);

  test('un registro por atleta y día', () {
    expect(history.byAthlete['c']!.length, 1);
    expect(history.byAthlete['c']!.single.score, 4.2);
  });

  test('mapa de 14 días con promedio por atleta', () {
    final rows = a.heatmap(14);
    expect(rows.length, 4);
    expect(rows.first.cells.length, 14);
    expect(rows.first.cells.last!.score, 3.0);
    expect(rows.first.average, closeTo((4.4 * 5 + 3.0) / 6, 1e-9));
    expect(rows[3].average, isNull);
  });

  test('tendencia: promedio y % de respuesta del día', () {
    final t = a.trend(30);
    expect(t.length, 30);
    expect(t.last.date, today);
    expect(t.last.average, closeTo(3.5, 1e-9)); // Ana 3,0 y Beto 4,0
    expect(t.last.responseRate, 50);
    expect(t.first.average, isNull);
  });

  test('promedio del día y de los 7 días anteriores', () {
    expect(a.average, closeTo(3.5, 1e-9));
    // 5-11 dic: Ana 4,4 x5, Beto 2,4 y 2,8, Caro 4,2
    expect(a.averagePrevious7, closeTo((4.4 * 5 + 2.4 + 2.8 + 4.2) / 8, 1e-9));
  });

  test('dimensiones frente a la semana anterior', () {
    final sleep = a.dimensions.firstWhere((d) => d.dimension == WellnessDimension.sleep);
    expect(sleep.value, closeTo(2.5, 1e-9)); // Ana 1, Beto 4
    expect(sleep.previous, 4);
    expect(sleep.diff, closeTo(-1.5, 1e-9));
  });

  test('alertas: riesgo primero, una por atleta y sin quien nunca respondió', () {
    final alerts = a.alerts;
    expect(alerts.map((x) => x.athlete.id).toList(), ['b', 'a', 'c']);
    expect(alerts[0].severity, 2);
    expect(alerts[0].text, contains('2 de los últimos 7'));
    expect(alerts[1].text, contains('bajó 1,4'));
    expect(alerts[1].text, contains('sueño'));
    expect(alerts[2].text, contains('3 días sin responder'));
  });
}

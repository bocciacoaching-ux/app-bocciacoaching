import 'dart:convert';

import 'package:boccia_coaching_app/core/reports/coach_dashboard.dart';
import 'package:boccia_coaching_app/core/reports/team_overview.dart';
import 'package:boccia_coaching_app/core/reports/team_wellness.dart';
import 'package:boccia_coaching_app/data/models/team_home.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> json(Map<String, dynamic> m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

void main() {
  final home = TeamHome.fromJson(json({
    'teamId': 't',
    'today': '2026-12-12',
    'performance': {
      'athletes': [
        {'athleteId': 'a', 'athleteName': 'Ana', 'category': 'BC1', 'strength': 70, 'strengthTrend': 3.2},
        {'athleteId': 'z', 'athleteName': 'Zoe', 'category': 'BC4', 'direction': 80},
      ],
    },
    'planning': {
      'upcomingEvents': [
        {'name': 'Concentración', 'type': 'concentracion', 'daysLeft': 3},
        {'name': 'Nacional', 'type': 'Competencia', 'daysLeft': 12},
        {'name': 'Copa', 'type': 'Competencia', 'daysLeft': 40},
      ],
    },
    'sessions': {
      'today': [
        {'trainingSessionId': 's1', 'athleteId': 'b', 'athleteName': 'Beto', 'status': 'Programada'},
      ],
    },
  }));

  final overview = TeamOverview.fromJson(json({
    'athletes': [
      {'athleteId': 'a', 'name': 'Ana', 'compliance': 92, 'acwr': 1.1, 'strength': 74},
      {'athleteId': 'b', 'name': 'Beto', 'compliance': 55, 'acwr': 1.7},
    ],
    'alerts': [
      {'level': 'green', 'athleteId': 'a', 'athleteName': 'Ana', 'message': 'mejoró 6 pts en fuerza en el período.'},
      {'level': 'red', 'athleteId': 'b', 'athleteName': 'Beto', 'message': 'marcó riesgo en bienestar 2 de los últimos 7 días.'},
      {'level': 'yellow', 'athleteId': 'b', 'athleteName': 'Beto', 'message': 'cumplió el 55 % de sus sesiones del período.'},
    ],
  }));

  final history = TeamWellnessHistory.fromJson(json({
    'athletes': [
      {'athleteId': 'a', 'athleteName': 'Ana'},
      {'athleteId': 'b', 'athleteName': 'Beto'},
    ],
    'records': [
      {'athleteId': 'b', 'date': '2026-12-08', 'averageScore': 2.4, 'readinessLevel': 'Red'},
      {'athleteId': 'b', 'date': '2026-12-11', 'averageScore': 2.8, 'readinessLevel': 'Red'},
      {'athleteId': 'b', 'date': '2026-12-12', 'averageScore': 4.2, 'readinessLevel': 'Green'},
      {'athleteId': 'a', 'date': '2026-12-09', 'averageScore': 4.6, 'readinessLevel': 'Green'},
    ],
  }));

  final dash = CoachDashboard(
    home,
    overview: overview,
    wellness: TeamWellnessAnalytics(history, DateTime(2026, 12, 12)),
  );

  test('la cuenta regresiva elige la competencia más cercana', () {
    expect(dash.nextCompetition!.name, 'Nacional');
    expect(CoachDashboard(TeamHome.fromJson({'teamId': 't'})).nextCompetition, isNull);
  });

  test('semáforo de hoy por id del deportista', () {
    expect(dash.todayOf('b')!.level, 'Green');
    expect(dash.todayOf('a'), isNull);
    expect(dash.todayOf(''), isNull);
  });

  test('avisos: riesgo, luego precaución y al final buenas noticias, sin repetir el riesgo de bienestar', () {
    final items = dash.attention;
    expect(items.map((a) => a.level).toList(), [2, 1, 1, 0]);
    expect(items.where((a) => a.athleteId == 'b' && a.text.startsWith('en riesgo')), isEmpty);
    // Ana respondió hace 3 días: aviso de bienestar.
    expect(items[2].athleteId, 'a');
    expect(items[2].text, contains('3 días sin responder'));
    expect(items.last.text, startsWith('mejoró'));
  });

  test('tabla de deportistas: une las tres fuentes y ordena por nombre', () {
    final rows = dash.roster;
    expect(rows.map((r) => r.name).toList(), ['Ana', 'Beto', 'Zoe']);
    final ana = rows[0];
    expect(ana.category, 'BC1');
    expect(ana.strength, 74); // el resumen de Estadísticas manda sobre el inicio
    expect(ana.strengthTrend, 3.2);
    expect(ana.week.length, 7);
    expect(ana.today, isNull);
    final beto = rows[1];
    expect(beto.acwr, 1.7);
    expect(beto.today!.level, 'Green');
    expect(beto.week.where((w) => w?.level == 'Red').length, 2);
    final zoe = rows[2];
    expect(zoe.direction, 80);
    expect(zoe.week, isEmpty);
  });
}

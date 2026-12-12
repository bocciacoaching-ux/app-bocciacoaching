import 'package:boccia_coaching_app/data/models/training_indicators.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _g(String key, String label, int scored, int hits, {int sessions = 0}) => {
      'key': key,
      'label': label,
      'planned': scored,
      'done': scored,
      'scored': scored,
      'hits': hits,
      'effectiveness': scored == 0 ? null : hits * 100 / scored,
      'sessions': sessions,
    };

void main() {
  final a = TrainingAnalysis.fromJson({
    'minutes': 600,
    'weeklyLoad': 1840,
    'avgPlannedRpe': 6.1,
    'byRange': [_g('corta', 'Corta', 100, 74), _g('media', 'Media', 100, 57), _g('larga', 'Larga', 100, 38)],
    'byHand': [_g('derecha', 'Derecha', 100, 64), _g('izquierda', 'Izquierda', 100, 47)],
    'byBox': [_g('3', 'Cajón 3', 100, 63), _g('4', 'Cajón 4', 100, 60), _g('5', 'Cajón 5', 100, 44)],
    'bySessionMoment': [_g('inicio', 'Inicio', 100, 62), _g('mitad', 'Mitad', 100, 59), _g('final', 'Final', 100, 53)],
    'byDiagonal': [_g('propia', 'Propia', 100, 61), _g('contraria', 'Contraria', 100, 52)],
    'byWeekday': [_g('lun', 'Lun', 50, 30, sessions: 4)],
    'goalsReached': 16,
    'goalsMinimum': 5,
    'goalsMissed': 4,
    'validatedSets': 12,
    'validatedThrows': 120,
    'validatedAthleteHits': 77,
    'validatedCoachHits': 69,
    'rpeWeeks': [
      {'weekStart': '2026-12-07', 'plannedRpe': 6, 'reportedRpe': 7, 'startFatigue': 3, 'endFatigue': 6},
    ],
  });

  test('lee el análisis de entrenamiento', () {
    expect(a.byRange.map((g) => g.key), ['corta', 'media', 'larga']);
    expect(a.byWeekday.single.sessions, 4);
    expect(a.goals, 25);
    expect(a.validationGap!.toStringAsFixed(2), '6.67');
    expect(a.rpeWeeks.single.endFatigue, 6);
  });

  test('hallazgos', () {
    final ins = a.insights();
    expect(ins.any((s) => s.contains('larga distancia') && s.contains('38 %')), isTrue);
    expect(ins.any((s) => s.contains('mano izquierda') && s.contains('17 pts menos')), isTrue);
    expect(ins.any((s) => s.contains('cajón 5')), isTrue);
    expect(ins.any((s) => s.contains('última parte') && s.contains('9 pts')), isTrue);
    expect(ins.any((s) => s.contains('6,7 pts más')), isTrue);
    expect(ins.any((s) => s.contains('diagonal contraria')), isTrue);
  });

  test('sin datos suficientes no inventa hallazgos', () {
    final poco = TrainingAnalysis.fromJson({
      'byRange': [_g('corta', 'Corta', 5, 5), _g('larga', 'Larga', 5, 0)],
    });
    expect(poco.insights(), isEmpty);
  });
}

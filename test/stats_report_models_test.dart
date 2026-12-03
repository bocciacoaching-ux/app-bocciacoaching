import 'package:boccia_coaching_app/core/reports/stats_report_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TeamStrengthStats.fromJson', () {
    test('ordena atletas por efectividad y lee promedios', () {
      final stats = TeamStrengthStats.fromJson({
        'teamName': 'Córdoba',
        'athletes': [
          {'athleteId': 'a', 'athleteName': 'Ana', 'effectivenessPercentage': 40, 'accuracyPercentage': '55.5', 'effectiveThrow': 4, 'failedThrow': 6},
          {'athleteId': 'b', 'athleteName': 'Beto', 'effectivenessPercentage': 80.5, 'accuracyPercentage': null, 'shortEffectivenessPercentage': 90},
        ],
        'teamAverages': {'averageEffectivenessPercentage': 60.25, 'totalAthletes': 2},
      });
      expect(stats.athletes.first.athleteName, 'Beto');
      expect(stats.athletes.last.accuracy, 55.5);
      expect(stats.athletes.last.totalThrows, 10);
      expect(stats.athletes.first.effectivenessByDistance.short, 90);
      expect(stats.averages.effectiveness, 60.25);
    });

    test('calcula promedios si la API no los trae', () {
      final avg = TeamStrengthAverages.compute([
        const AthleteStrength(athleteId: 'a', athleteName: 'A', effectiveness: 50),
        const AthleteStrength(athleteId: 'b', athleteName: 'B', effectiveness: 70),
      ]);
      expect(avg.effectiveness, 60);
      expect(avg.totalAthletes, 2);
    });
  });

  test('EvaluationSummary reconoce estados y ids de las tres pruebas', () {
    expect(EvaluationSummary.fromJson({'assessDirectionId': 'd1', 'state': 'T'}).isCompleted, isTrue);
    expect(EvaluationSummary.fromJson({'saremasEvaluationId': 's1', 'state': 'Active'}).isActive, isTrue);
    expect(EvaluationSummary.fromJson({'assessStrengthId': 'f1', 'state': 'C'}).stateLabel, 'Cancelada');
    expect(EvaluationSummary.fromJson({'assessStrengthId': 'f1'}).id, 'f1');
  });

  test('SaremasEvaluationStats lee buckets y ordena causas de fallo', () {
    final s = SaremasEvaluationStats.fromJson(
      const EvaluationSummary(id: 'x'),
      {
        'totalScore': 70,
        'maxPossibleScore': 140,
        'scoreByDiagonal': {'D1': {'total': 10, 'average': 2.5, 'count': 4}},
        'failureTagFrequency': {'corta': 1, 'larga': 5},
        'salidaMetrics': {'averageDistance': 1.25},
      },
    );
    expect(s.scorePct, 50);
    expect(s.byDiagonal.single.average, 2.5);
    expect(s.failureTags.first.key, 'larga');
    expect(s.averageDistance, 1.25);
  });

  test('formatShortDate y pct', () {
    expect(formatShortDate(DateTime(2026, 3, 7)), '07/03/2026');
    expect(formatShortDate(null), '-');
    expect(pct(12.345), '12.3%');
    expect(pct(null), '-');
  });
}

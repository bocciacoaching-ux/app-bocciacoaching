import 'package:boccia_coaching_app/core/services/competition_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Competition parsea la respuesta del servidor', () {
    final c = Competition.fromJson({
      'competitionId': 'c1',
      'name': 'Nacional de Boccia',
      'level': 'nacional',
      'category': 'BC3',
      'location': 'Bogotá',
      'startDate': '2026-12-28T00:00:00Z',
      'status': 'scheduled',
      'organizationId': null,
      'athletes': [
        {'athleteId': 'a1', 'name': 'Nicol', 'medal': 'oro', 'position': 1},
        {'athleteId': 'a2', 'name': 'Juan', 'medal': null, 'position': null},
      ],
    });
    expect(c.id, 'c1');
    expect(c.level, 'nacional');
    expect(c.athletes.length, 2);
    expect(c.athletes.first.medal, 'oro');
    expect(c.startDate, isNotNull);
  });

  test('MyCompetition parsea y las etiquetas salen en español', () {
    final m = MyCompetition.fromJson({
      'competitionId': 'c1',
      'name': 'Regional Córdoba',
      'level': 'regional',
      'status': 'done',
      'byName': 'Liga Córdoba',
      'medal': 'participacion',
      'position': 4,
    });
    expect(m.byName, 'Liga Córdoba');
    expect(competitionMedalLabel(m.medal, m.position), 'Puesto 4');
    expect(competitionMedalLabel('oro', 1), 'Oro');
    expect(competitionMedalLabel(null, null), 'Sin resultado');
    expect(competitionLevelLabel('internacional'), 'Internacional');
    expect(competitionStatusLabel('cancelled'), 'Cancelada');
  });
}

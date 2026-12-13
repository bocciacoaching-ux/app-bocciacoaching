import 'package:boccia_coaching_app/data/models/achievement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('varios entrenadores: se leen, se envían y se muestran por nombre', () {
    final a = Achievement.fromJson({
      'achievementId': '1',
      'tournament': 'Copa Andina',
      'eventDate': '2026-12-10',
      'level': 'internacional',
      'medal': 'oro',
      'coachId': 'l',
      'coachName': 'Laura',
      'coaches': [
        {'coachId': 'l', 'name': 'Laura', 'teamName': 'Selección Colombia'},
        {'coachId': null, 'name': 'Pedro Ruiz'},
      ],
    });
    expect(a.coachNames, ['Laura', 'Pedro Ruiz']);
    expect(a.coaches.last.id, isNull);
    final json = a.toJson();
    expect((json['coaches'] as List).length, 2);
    expect((json['coaches'] as List).first, {'coachId': 'l', 'name': 'Laura', 'teamName': 'Selección Colombia'});
  });

  test('un logro antiguo con un solo entrenador sigue mostrándolo', () {
    final a = Achievement.fromJson({
      'tournament': 'Nacional',
      'eventDate': '2025-11-01',
      'level': 'nacional',
      'coachName': 'Juan',
    });
    expect(a.coachNames, ['Juan']);
    expect(a.coaches, isEmpty);
  });
}

import 'package:boccia_coaching_app/core/services/team_membership_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el historial se agrupa por equipo y marca los anteriores', () {
    final list = [
      {'kind': 'strength', 'id': '1', 'teamId': 'sel', 'teamName': 'Selección', 'date': '2026-12-15T00:00:00', 'throws': 36, 'points': 148, 'percent': 82.2},
      {'kind': 'direction', 'id': '2', 'teamId': 'club', 'teamName': 'Club', 'date': '2026-10-01T00:00:00', 'fromOtherTeam': true},
      {'kind': 'saremas', 'id': '3', 'teamId': 'club', 'teamName': 'Club', 'date': '2026-09-12T00:00:00', 'fromOtherTeam': true},
    ].map(HistoryEvaluation.fromJson).toList();
    final groups = HistoryGroup.of(list);
    expect(groups.map((g) => g.teamName), ['Selección', 'Club']);
    expect(groups.last.fromOtherTeam, isTrue);
    expect(groups.last.items.map((e) => e.kindLabel), ['Dirección', 'SAREMAS+']);
    expect(groups.first.items.single.percent, closeTo(82.2, 0.01));
  });

  test('mis equipos', () {
    final t = MyTeam.fromJson({'teamId': 't', 'name': 'Club Montería', 'image': '', 'coachName': 'Oscar Ballesta', 'since': '2025-03-02T00:00:00Z'});
    expect(t.image, isNull);
    expect(t.since?.year, 2025);
  });
}

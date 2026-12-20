import 'package:boccia_coaching_app/core/services/team_invitation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('entrenadores del equipo: responsable primero y permisos', () {
    final t = TeamCoaches.fromJson({
      'teamId': 't1',
      'teamName': 'Histórico BC4',
      'athleteCount': 12,
      'canManage': true,
      'coaches': [
        {'userId': 'o', 'name': 'Oscar Ballesta', 'isOwner': true},
        {'userId': 'c', 'name': 'Camilo Ortega', 'since': '2026-12-02T15:00:00Z'},
      ],
    });
    expect(t.canManage, isTrue);
    expect(t.coaches.first.isOwner, isTrue);
    expect(t.coaches.last.since, isNotNull);
    expect(t.coaches.last.isOwner, isFalse);
  });

  test('invitaciones con rol', () {
    final p = PendingTeamInvitation.fromJson({
      'invitationId': 'i',
      'email': 'preparador@club.co',
      'hasAccount': false,
      'sentAt': '2026-12-19T10:00:00Z',
      'role': 'coach',
    });
    expect(p.asCoach, isTrue);
    final old = PendingTeamInvitation.fromJson({'invitationId': 'j', 'email': 'a@b.co', 'sentAt': '2026-12-19T10:00:00Z'});
    expect(old.asCoach, isFalse);

    final info = TeamInviteInfo.fromJson({'email': 'x@y.co', 'teamName': 'BC4', 'coachName': 'Oscar', 'status': 'pending', 'role': 'coach'});
    expect(info.asCoach, isTrue);
    expect(info.isPending, isTrue);
  });
}

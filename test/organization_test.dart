import 'package:boccia_coaching_app/core/services/organization_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee el inicio de la entidad con cupos e indicadores', () {
    final h = OrgHome.fromJson({
      'organization': {
        'organizationId': 'o1',
        'name': 'Liga de Córdoba',
        'kind': 'liga',
        'coachSeats': 2,
        'athleteSeats': 10,
        'coachesUsed': 1,
        'athletesUsed': 7,
        'isCurrent': true,
      },
      'kpis': {'days': 30, 'evaluations': 18, 'averageEffectiveness': 63.4, 'inactiveAthletes': 2},
      'teams': [
        {'teamId': 't1', 'name': 'Selección BC3', 'categories': ['BC3'], 'coachName': 'Carlos', 'athletes': 4},
      ],
      'athletesWithoutTeam': 1,
    });
    expect(h.organization.athletesLeft, 3);
    expect(h.organization.coachesLeft, 1);
    expect(h.kpis.averageEffectiveness, 63.4);
    expect(h.teams.single.athleteCount, 4);
    expect(orgKindLabel(h.organization.kind), 'Liga');
  });

  test('lee equipos con sus atletas y el rendimiento', () {
    final t = OrgTeam.fromJson({
      'teamId': 't1',
      'name': 'Desarrollo BC2',
      'athletes': [
        {'userId': 'a1', 'name': 'Juan', 'category': 'BC2'},
      ],
    });
    expect(t.athleteCount, 1);
    expect(t.coachName, isNull);

    final p = OrgPerformance.fromJson({
      'kpis': {'evaluations': 3},
      'athletes': [
        {'userId': 'a1', 'name': 'Juan', 'trend': [50, 55.5, 58], 'lastEffectiveness': 58, 'sessionsDone': 6, 'sessionsPlanned': 9},
      ],
    });
    expect(p.athletes.single.trend, [50, 55.5, 58]);
    expect(p.athletes.single.lastEffectiveness, 58);
  });

  test('separa invitaciones y membresías', () {
    final m = MyOrganizations.fromJson({
      'invitations': [
        {'memberId': 'm1', 'organizationId': 'o1', 'organizationName': 'Liga', 'kind': 'liga', 'role': 'athlete', 'status': 'invited'},
      ],
      'memberships': const [],
    });
    expect(m.invitations.single.role, 'athlete');
    expect(m.memberships, isEmpty);
    expect(orgRoleLabel('coach'), 'Entrenador');
  });
}

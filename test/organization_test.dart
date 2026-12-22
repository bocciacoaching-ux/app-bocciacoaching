import 'package:boccia_coaching_app/core/services/organization_service.dart';
import 'package:boccia_coaching_app/data/models/team.dart';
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

  test('lee el perfil de la entidad y sugiere el identificador fiscal del país', () {
    final p = OrgProfile.fromJson({
      'organizationId': 'o1',
      'name': 'Liga de Córdoba',
      'kind': 'liga',
      'countryCode': 'CO',
      'countryName': 'Colombia',
      'municipalityName': 'Montería',
      'taxIdType': 'NIT',
      'taxId': '900.123.456-7',
      'foundedOn': '2015-03-12T00:00:00Z',
      'affiliations': [
        {'name': 'Fecolboccia', 'kind': 'Federación nacional', 'code': 'LBC-23'},
      ],
      'legalComplete': true,
    });
    expect(p.location.countryCode, 'CO');
    expect(p.location.municipalityName, 'Montería');
    expect(p.foundedOn, DateTime(2015, 3, 12));
    expect(p.affiliations.single.code, 'LBC-23');
    expect(taxIdTypesFor('co'), ['NIT']);
    expect(taxIdTypesFor('MX'), ['RFC']);
    expect(taxIdTypesFor('JP'), contains('VAT'));
  });

  test('un equipo de entidad se reconoce para ocultar las invitaciones del entrenador', () {
    final own = Team.fromJson({'teamId': 't1', 'nameTeam': 'Mi club'});
    final org = Team.fromJson({'teamId': 't2', 'nameTeam': 'Selección', 'organizationId': 'o1', 'organizationName': 'Liga de Córdoba'});
    expect(own.isOrganizationTeam, isFalse);
    expect(org.isOrganizationTeam, isTrue);
    expect(org.organizationName, 'Liga de Córdoba');
  });

  test('un antiguo atleta trae la fecha de salida', () {
    final m = OrgMember.fromJson({
      'memberId': 'm1',
      'userId': 'u1',
      'name': 'Nicol',
      'role': 'athlete',
      'status': 'removed',
      'endedAt': '2026-12-20T15:00:00Z',
    });
    expect(m.isFormer, isTrue);
    expect(m.isPending, isFalse);
    expect(m.endedAt!.toUtc(), DateTime.utc(2026, 12, 20, 15));
  });
}

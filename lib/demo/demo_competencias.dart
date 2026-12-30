// MODO DEMO — competencias y pago manual del plan (pantallas nuevas de main).
// No se versiona.
part of 'mock_api.dart';

final _demoCompetitions = <Map<String, dynamic>>[];

extension _DemoCompetencias on _DemoStore {
  List<Map<String, dynamic>> _comps() {
    if (_demoCompetitions.isNotEmpty) return _demoCompetitions;
    Map<String, dynamic> ath(_DemoAthlete a, {String? medal, int? position}) =>
        {'athleteId': a.id, 'name': '${a.firstName} ${a.lastName}', 'medal': medal, 'position': position};
    _demoCompetitions.addAll([
      {
        'competitionId': 'comp-1',
        'name': 'Campeonato Nacional de Boccia',
        'level': 'nacional',
        'category': 'BC1-BC4',
        'modality': 'individual',
        'location': 'Bogotá',
        'startDate': _iso(_now.add(const Duration(days: 12))),
        'endDate': _iso(_now.add(const Duration(days: 15))),
        'status': 'scheduled',
        'athletes': [ath(athletes[0]), ath(athletes[1]), ath(athletes[2])],
      },
      {
        'competitionId': 'comp-2',
        'name': 'Válida departamental de Antioquia',
        'level': 'regional',
        'category': 'BC2',
        'modality': 'individual',
        'location': 'Medellín',
        'startDate': _iso(_now.add(const Duration(days: 40))),
        'endDate': _iso(_now.add(const Duration(days: 41))),
        'status': 'scheduled',
        'athletes': [ath(athletes[1]), ath(athletes[4])],
      },
      {
        'competitionId': 'comp-3',
        'name': 'Torneo Copa Ciudad',
        'level': 'local',
        'category': 'BC1-BC4',
        'modality': 'individual',
        'location': 'Envigado',
        'startDate': _iso(_now.subtract(const Duration(days: 30))),
        'endDate': _iso(_now.subtract(const Duration(days: 29))),
        'status': 'done',
        'athletes': [ath(athletes[0], medal: 'oro', position: 1), ath(athletes[3], medal: 'bronce', position: 3)],
      },
    ]);
    return _demoCompetitions;
  }

  Map<String, _Handler> competenciasRoutes() => {
        'GET /v1/competitions': (req, body, m) => _comps(),
        'GET /v1/me/competitions': (req, body, m) => [
              for (final c in _comps())
                for (final a in (c['athletes'] as List))
                  if ((a as Map)['athleteId'] == _me)
                    {
                      ...c,
                      'byName': nameOf(demoCoach.id),
                      'medal': a['medal'],
                      'position': a['position'],
                    }
            ],
        'GET /v1/me/plan-payments': (req, body, m) => {
              'currentPlanName': 'Gratis',
              'priceCurrency': 'USD',
              // Referencia en la moneda del país del usuario (tasa de ejemplo).
              'localCurrency': {'currency': 'COP', 'rate': 4000, 'updatedAt': _iso(_now.subtract(const Duration(hours: 6)))},
              'copRate': 4000,
              'plans': [
                {'subscriptionTypeId': 2, 'name': 'Pro', 'description': 'Equipos y estadísticas completas.', 'monthlyPriceInCents': 1500, 'annualPriceInCents': 15000},
                {'subscriptionTypeId': 3, 'name': 'Club', 'description': 'Varios equipos y entrenadores.', 'monthlyPriceInCents': 4000, 'annualPriceInCents': 40000},
              ],
              'methods': [
                {'key': 'transfer', 'name': 'Transferencia bancaria', 'details': 'Bancolombia · Ahorros 000-000000-00', 'currency': 'COP'},
                {'key': 'nequi', 'name': 'Nequi', 'details': '300 000 0000', 'currency': 'COP'},
              ],
            },
        // Ranking mundial y nacional (lista BC1 femenina y demás de ejemplo).
        'GET /v1/rankings/me': (req, body, m) => _me == demoAthlete.id
            ? {
                'countryCode': 'CO',
                'countryName': 'Colombia',
                'category': 'BC1',
                'event': 'bc1',
                'branch': 'masculina',
                'missing': <String>[],
                'world': {'position': 38, 'total': 112, 'movement': 3, 'rankingDate': _iso(_now.subtract(const Duration(days: 20)))},
                'country': {'position': 2, 'total': 14, 'movement': 1, 'rankingDate': _iso(_now.subtract(const Duration(days: 20)))},
                'hasRankings': true,
              }
            : {'hasRankings': true, 'missing': <String>[]},
        'GET /v1/rankings': (req, body, m) {
          final world = req.url.queryParameters['scope'] == 'world';
          const names = ['Laura Méndez', 'Andrés Atleta', 'Felipe Rojas', 'Juliana Pardo', 'Tomás Vega',
            'Daniela Cruz', 'Sergio Lara', 'Paula Niño', 'Óscar Duarte', 'Mariana Gil', 'Iván Soto', 'Lina Ortiz'];
          return {
            'countryName': world ? null : 'Colombia',
            'rankingDate': _iso(_now.subtract(const Duration(days: 20))),
            'source': world ? 'BISFed' : 'Federación Colombiana',
            'entries': [
              for (var i = 0; i < names.length; i++)
                {
                  'entryId': 'rk-$i',
                  'position': world ? 30 + i : i + 1,
                  'name': names[i],
                  'countryName': 'Colombia',
                  'points': 1200 - i * 45,
                  'movement': const [0, 1, -1, 2, 0, -2, 1, 0, 3, -1, 0, 1][i],
                  'mine': names[i] == 'Andrés Atleta' && _me == demoAthlete.id,
                  'myAthlete': names[i] == 'Andrés Atleta' && _me == demoCoach.id,
                },
            ],
          };
        },
        'GET /v1/rankings/my-athletes': (req, body, m) => [
              for (final (i, a) in [athletes[0], athletes[1], athletes[2]].indexed)
                {
                  'athleteId': a.id,
                  'name': '${a.firstName} ${a.lastName}',
                  'event': a.category.toLowerCase(),
                  'branch': i == 1 ? 'femenina' : 'masculina',
                  'spot': {'position': req.url.queryParameters['scope'] == 'world' ? 38 + i * 9 : 2 + i, 'total': 14, 'movement': i - 1},
                },
            ],
        // Resultados de una competencia (participantes y puestos por categoría).
        'GET /v1/competitions/([^/]+)/board': (req, body, m) {
          final c = _comps().firstWhere((x) => x['competitionId'] == m.group(1), orElse: () => _comps().first);
          Map<String, dynamic> member(_DemoAthlete a) =>
              {'userId': a.id, 'firstName': a.firstName, 'lastName': a.lastName, 'registered': true, 'mine': true};
          return {
            'competition': c,
            'canEdit': _me == demoCoach.id,
            'entries': [
              {'entryId': 'e1', 'event': 'bc1', 'branch': 'masculina', 'delegation': 'Antioquia', 'position': c['status'] == 'done' ? 1 : null, 'mine': true, 'members': [member(athletes[0])]},
              {'entryId': 'e2', 'event': 'bc1', 'branch': 'masculina', 'delegation': 'Valle', 'position': c['status'] == 'done' ? 2 : null, 'mine': false,
                'members': [{'firstName': 'Felipe', 'lastName': 'Rojas', 'registered': false}]},
              {'entryId': 'e3', 'event': 'bc4', 'branch': 'femenina', 'delegation': 'Antioquia', 'position': c['status'] == 'done' ? 3 : null, 'mine': true, 'members': [member(athletes[3])]},
            ],
          };
        },
        // Equipo biomédico: una restricción de ejemplo (Santiago Morales).
        'GET /v1/athletes/([^/]+)/health-restrictions': (req, body, m) => [
              if (m.group(1) == athletes[4].id)
                {
                  'athleteId': athletes[4].id,
                  'athleteName': '${athletes[4].firstName} ${athletes[4].lastName}',
                  'kind': 'injury',
                  'region': 'shoulder',
                  'side': 'right',
                  'availability': 'restricted',
                  'restriction': 'Sin lanzamientos largos; solo precisión corta.',
                  'startDate': _iso(_now.subtract(const Duration(days: 6))),
                  'expectedReturn': _iso(_now.add(const Duration(days: 10))),
                  'specialty': 'physio',
                },
            ],
        'GET /v1/me/reminders': (req, body, m) => {'sessionReminders': true, 'wellnessReminders': true, 'wellnessHour': 7},
      };
}

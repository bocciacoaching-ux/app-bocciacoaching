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
              'plans': [
                {'subscriptionTypeId': 2, 'name': 'Pro', 'description': 'Equipos y estadísticas completas.', 'monthlyPriceInCents': 1500, 'annualPriceInCents': 15000},
                {'subscriptionTypeId': 3, 'name': 'Club', 'description': 'Varios equipos y entrenadores.', 'monthlyPriceInCents': 4000, 'annualPriceInCents': 40000},
              ],
              'methods': [
                {'key': 'transfer', 'name': 'Transferencia bancaria', 'details': 'Bancolombia · Ahorros 000-000000-00', 'currency': 'COP'},
                {'key': 'nequi', 'name': 'Nequi', 'details': '300 000 0000', 'currency': 'COP'},
              ],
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

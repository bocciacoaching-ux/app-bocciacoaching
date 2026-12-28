// MODO DEMO — institución deportiva (entidad) y equipo biomédico.
// Usuarios entidad@demo.com y biomedico@demo.com. No se versiona.
part of 'mock_api.dart';

const _orgId = '22222222-2222-2222-2222-000000000001';
const _orgName = 'Liga de Boccia de Antioquia';

/// Profesionales y entrenadores de ejemplo de la liga (además de Carla).
const _orgCoachJorge = ('33333333-3333-3333-3333-000000000001', 'Jorge Pérez', 'jorge.perez@demo.com');
const _orgCoachMarta = ('33333333-3333-3333-3333-000000000002', 'Marta Díaz', 'marta.diaz@demo.com');
const _orgDoctor = ('33333333-3333-3333-3333-000000000003', 'Dr. Andrés Salazar', 'andres.salazar@demo.com');

final _orgAnnouncements = <Map<String, dynamic>>[];
final _orgRemoved = <String>{};
final _bioProblems = <String, List<Map<String, dynamic>>>{};
final _bioNotes = <String, List<Map<String, dynamic>>>{};
final _bioBackground = <String, Map<String, dynamic>>{};

extension _DemoEntidad on _DemoStore {
  String _athName(_DemoAthlete a) => '${a.firstName} ${a.lastName}';

  List<String> _teamsOf(String athleteId) => [
        for (final t in teams)
          if ((members[t['teamId']] ?? const []).contains(athleteId)) t['nameTeam'] as String,
      ];

  Map<String, dynamic> _orgSummary() => {
        'organizationId': _orgId,
        'name': _orgName,
        'shortName': 'Liga Antioquia',
        'kind': 'liga',
        'country': 'CO',
        'planName': 'Liga (demo)',
        'coachSeats': 5,
        'coachesUsed': 2,
        'athleteSeats': 30,
        'athletesUsed': athletes.length,
        'biomedSeats': 3,
        'biomedUsed': 2,
        'endsAt': _iso(_now.add(const Duration(days: 300))),
        'isCurrent': true,
        'logo': null,
      };

  Map<String, dynamic> _orgKpis(int days) => {
        'days': days,
        'evaluations': 42,
        'evaluationsPrevious': 35,
        'sessionsDone': 28,
        'sessionsPlanned': 32,
        'sessionsDonePrevious': 24,
        'averageEffectiveness': 64.5,
        'averageEffectivenessPrevious': 61.2,
        'inactiveAthletes': 1,
      };

  Map<String, dynamic> _orgTeam(Map<String, dynamic> t) => {
        'teamId': t['teamId'],
        'name': t['nameTeam'],
        'categories': [
          for (final c in ['bc1', 'bc2', 'bc3', 'bc4'])
            if (t[c] == true) c.toUpperCase(),
        ],
        'coachUserId': demoCoach.id,
        'coachName': '${demoCoach.firstName} ${demoCoach.lastName}',
        'athletes': [
          for (final a in athletes)
            if ((members[t['teamId']] ?? const []).contains(a.id))
              {'userId': a.id, 'name': _athName(a), 'category': a.category},
        ],
      };

  List<Map<String, dynamic>> _orgMembers() => [
        {
          'memberId': 'om-coach-carla',
          'userId': demoCoach.id,
          'name': '${demoCoach.firstName} ${demoCoach.lastName}',
          'email': demoCoach.email,
          'role': 'coach',
          'status': 'active',
          'teams': [for (final t in teams) t['nameTeam']],
        },
        {
          'memberId': 'om-coach-jorge',
          'userId': _orgCoachJorge.$1,
          'name': _orgCoachJorge.$2,
          'email': _orgCoachJorge.$3,
          'role': 'coach',
          'status': 'active',
          'teams': <String>[],
        },
        {
          'memberId': 'om-coach-marta',
          'userId': null,
          'name': _orgCoachMarta.$2,
          'email': _orgCoachMarta.$3,
          'role': 'coach',
          'status': 'invited',
          'invitedAt': _iso(_now.subtract(const Duration(days: 3))),
        },
        for (final a in athletes)
          {
            'memberId': 'om-${a.id}',
            'userId': a.id,
            'name': _athName(a),
            'email': a.email,
            'role': 'athlete',
            'status': 'active',
            'category': a.category,
            'teams': _teamsOf(a.id),
          },
        {
          'memberId': 'om-ath-tomas',
          'userId': null,
          'name': 'Tomás Vélez',
          'email': 'tomas.velez@demo.com',
          'role': 'athlete',
          'status': 'invited',
          'category': 'BC3',
          'invitedAt': _iso(_now.subtract(const Duration(days: 1))),
        },
        {
          'memberId': 'om-bio-paula',
          'userId': demoBiomed.id,
          'name': '${demoBiomed.firstName} ${demoBiomed.lastName}',
          'email': demoBiomed.email,
          'role': 'biomed',
          'status': 'active',
          'specialty': 'physio',
          'scopeAllAthletes': true,
          'athletesInScope': athletes.length,
          'athletesAuthorized': athletes.length - 1,
        },
        {
          'memberId': 'om-bio-andres',
          'userId': _orgDoctor.$1,
          'name': _orgDoctor.$2,
          'email': _orgDoctor.$3,
          'role': 'biomed',
          'status': 'active',
          'specialty': 'doctor',
          'scopeAllAthletes': true,
          'athletesInScope': athletes.length,
          'athletesAuthorized': athletes.length - 1,
        },
      ].where((m) => !_orgRemoved.contains(m['memberId'])).toList();

  List<Map<String, dynamic>> _orgPerformance() => [
        for (final (i, a) in athletes.indexed)
          {
            'userId': a.id,
            'name': _athName(a),
            'category': a.category,
            'teams': _teamsOf(a.id),
            'coaches': ['${demoCoach.firstName} ${demoCoach.lastName}'],
            // La última atleta no evalúa hace tiempo (cuenta como inactiva).
            'lastEvaluationDate': _iso(_now.subtract(Duration(days: i == athletes.length - 1 ? 34 : 2 + i * 3))),
            'lastEvaluationKind': ['strength', 'direction', 'saremas'][i % 3],
            'lastEffectiveness': (a.skill * 100).roundToDouble(),
            'trend': [for (var k = 0; k < 6; k++) ((a.skill - 0.08 + k * 0.016 + (k.isEven ? 0.01 : -0.01)) * 100).roundToDouble()],
            'evaluations': i == athletes.length - 1 ? 0 : 5 + (i * 2) % 5,
            'sessionsDone': 4 + i % 3,
            'sessionsPlanned': 6,
          },
      ];

  Map<String, dynamic> _orgProfile() => {
        'organizationId': _orgId,
        'name': _orgName,
        'kind': 'liga',
        'shortName': 'Liga Antioquia',
        'description': 'Liga departamental que reúne a los clubes de boccia de Antioquia y forma a los deportistas que llegan a la selección.',
        'website': 'https://ligaboccia.demo',
        'social': '@ligabocciaant',
        'countryCode': 'CO',
        'countryName': 'Colombia',
        'subdivisionCode': 'CO-ANT',
        'subdivisionName': 'Antioquia',
        'municipalityName': 'Medellín',
        'city': 'Medellín',
        'address': 'Unidad Deportiva Atanasio Girardot',
        'contactEmail': 'contacto@ligaboccia.demo',
        'phone': '+57 604 000 0000',
        'legalName': 'Liga de Boccia de Antioquia',
        'taxIdType': 'NIT',
        'taxId': '900.000.000-1',
        'registryNumber': 'RES-0001-2019',
        'registryIssuer': 'Indeportes Antioquia',
        'foundedOn': '2019-03-15',
        'repName': 'Laura Restrepo',
        'repTitle': 'Presidenta',
        'repDocType': 'CC',
        'repDocNumber': '43000000',
        'affiliations': [
          {'name': 'Federación Colombiana de Deportes para Personas con Parálisis Cerebral', 'kind': 'federation', 'code': 'FEDECPC'},
        ],
        'legalComplete': true,
      };

  List<Map<String, dynamic>> _announcements() {
    if (_orgAnnouncements.isEmpty) {
      _orgAnnouncements.addAll([
        {
          'announcementId': 'an-1',
          'title': 'Convocatoria a la válida departamental',
          'message': 'Los atletas BC2 confirmen asistencia con su entrenador antes del viernes.',
          'audience': 'athletes',
          'sentByName': 'Laura Restrepo',
          'recipients': athletes.length,
          'createdAt': _iso(_now.subtract(const Duration(days: 2))),
        },
        {
          'announcementId': 'an-2',
          'title': 'Reunión técnica de entrenadores',
          'message': 'El lunes a las 7:00 p. m. revisamos la planificación del semestre. Enlace en el correo.',
          'audience': 'coaches',
          'sentByName': 'Laura Restrepo',
          'recipients': 2,
          'createdAt': _iso(_now.subtract(const Duration(days: 9))),
        },
      ]);
    }
    return _orgAnnouncements;
  }

  // ── Biomédico ─────────────────────────────────────────────────────────

  Map<String, dynamic> _bioMembership() => {
        'memberId': 'om-bio-paula',
        'organizationId': _orgId,
        'organizationName': _orgName,
        'organizationLogo': null,
        'specialty': 'physio',
        'scopeTeams': <String>[],
      };

  /// Consentimiento de cada atleta: Camila todavía no respondió.
  String _consent(String athleteId) => athleteId == athletes.last.id ? 'pending' : 'granted';

  List<Map<String, dynamic>> _problemsOf(String athleteId) => _bioProblems.putIfAbsent(athleteId, () {
        final a = athletes.firstWhere((x) => x.id == athleteId);
        if (a.firstName == 'Santiago') {
          return [
            {
              'healthProblemId': 'hp-santiago-1',
              'kind': 'injury',
              'region': 'shoulder',
              'side': 'right',
              'tissue': 'tendon',
              'mechanism': 'overuse',
              'diagnosis': 'Tendinopatía del supraespinoso',
              'onset': 'gradual',
              'context': 'training',
              'adaptiveEquipment': false,
              'startDate': _iso(_now.subtract(const Duration(days: 6))),
              'expectedReturn': _iso(_now.add(const Duration(days: 10))),
              'availability': 'restricted',
              'restriction': 'Sin lanzamientos largos; solo precisión corta.',
              'status': 'active',
              'timeLossDays': 0,
              'severity': 'minimal',
              'day': 6,
              'specialty': 'physio',
              'createdByName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
              'notes': 2,
            },
          ];
        }
        if (a.firstName == 'Mateo') {
          return [
            {
              'healthProblemId': 'hp-mateo-1',
              'kind': 'illness',
              'region': null,
              'side': null,
              'diagnosis': 'Cuadro gripal',
              'onset': 'sudden',
              'context': 'other',
              'startDate': _iso(_now.subtract(const Duration(days: 2))),
              'expectedReturn': _iso(_now.add(const Duration(days: 2))),
              'availability': 'unavailable',
              'restriction': 'Reposo hasta el alta médica.',
              'status': 'active',
              'timeLossDays': 2,
              'severity': 'mild',
              'day': 2,
              'specialty': 'doctor',
              'createdByName': _orgDoctor.$2,
              'notes': 1,
            },
          ];
        }
        if (a.firstName == 'Valentina') {
          return [
            {
              'healthProblemId': 'hp-valentina-1',
              'kind': 'injury',
              'region': 'wrist',
              'side': 'left',
              'tissue': 'ligament',
              'mechanism': 'transfer',
              'diagnosis': 'Esguince leve de muñeca',
              'onset': 'sudden',
              'context': 'training',
              'startDate': _iso(_now.subtract(const Duration(days: 40))),
              'expectedReturn': _iso(_now.subtract(const Duration(days: 26))),
              'availability': 'available',
              'status': 'closed',
              'closedAt': _iso(_now.subtract(const Duration(days: 25))),
              'timeLossDays': 5,
              'severity': 'mild',
              'day': 15,
              'specialty': 'physio',
              'createdByName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
              'notes': 1,
            },
          ];
        }
        return [];
      });

  List<Map<String, dynamic>> _notesOf(String athleteId) => _bioNotes.putIfAbsent(athleteId, () {
        final a = athletes.firstWhere((x) => x.id == athleteId);
        final me = '${demoBiomed.firstName} ${demoBiomed.lastName}';
        if (a.firstName == 'Santiago') {
          return [
            {
              'clinicalNoteId': 'cn-s-2',
              'type': 'followup',
              'specialty': 'physio',
              'authorName': me,
              'mine': true,
              'healthProblemId': 'hp-santiago-1',
              'subjective': 'Refiere menos dolor al lanzar; molestia al final del día.',
              'objective': 'Rango completo. Dolor 3/10 en rotación externa contra resistencia.',
              'plan': 'Seguir con fortalecimiento excéntrico. Mantener la restricción de lanzamientos largos.',
              'nextControl': _iso(_now.add(const Duration(days: 4))),
              'visibility': 'team',
              'createdAt': _iso(_now.subtract(const Duration(days: 1))),
            },
            {
              'clinicalNoteId': 'cn-s-1',
              'type': 'initial',
              'specialty': 'physio',
              'authorName': me,
              'mine': true,
              'healthProblemId': 'hp-santiago-1',
              'subjective': 'Dolor en el hombro derecho tras sesiones largas de lanzamiento.',
              'objective': 'Dolor 5/10 a la palpación del supraespinoso. Arco doloroso entre 70° y 110°.',
              'plan': 'Hielo, ejercicios isométricos y bajar el volumen de lanzamientos.',
              'visibility': 'team',
              'createdAt': _iso(_now.subtract(const Duration(days: 6))),
            },
          ];
        }
        if (a.firstName == 'Mateo') {
          return [
            {
              'clinicalNoteId': 'cn-m-1',
              'type': 'initial',
              'specialty': 'doctor',
              'authorName': _orgDoctor.$2,
              'mine': false,
              'healthProblemId': 'hp-mateo-1',
              'subjective': 'Fiebre y malestar general desde ayer.',
              'objective': 'Temperatura 38,2 °C. Sin signos de alarma.',
              'plan': 'Reposo, hidratación y control en 48 horas.',
              'nextControl': _iso(_now.add(const Duration(days: 1))),
              'visibility': 'clinical',
              'createdAt': _iso(_now.subtract(const Duration(days: 2))),
            },
          ];
        }
        return [];
      });

  Map<String, dynamic>? _backgroundOf(String athleteId) => _bioBackground[athleteId] ??
      (athleteId == athletes[4].id
          ? {
              'conditions': 'Parálisis cerebral (diplejía espástica).',
              'surgeries': 'Liberación de aductores (2014).',
              'allergies': 'Ninguna conocida.',
              'medications': 'Baclofeno 10 mg cada 12 horas.',
              'updatedByName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
              'updatedAt': _iso(_now.subtract(const Duration(days: 30))),
            }
          : null);

  List<Map<String, dynamic>> _wellnessOf(String athleteId) {
    final list = wellness.where((w) => w['athleteId'] == athleteId).toList()
      ..sort((a, b) => '${b['assessmentDate']}'.compareTo('${a['assessmentDate']}'));
    return list;
  }

  Map<String, dynamic> _brief(Map<String, dynamic> p) => {
        for (final k in ['healthProblemId', 'kind', 'region', 'side', 'diagnosis', 'availability']) k: p[k],
      };

  Map<String, dynamic> _bioRow(_DemoAthlete a) {
    final w = _wellnessOf(a.id);
    final last = w.isEmpty ? null : w.first;
    final today = '${_now.year.toString().padLeft(4, '0')}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}';
    final consent = _consent(a.id);
    final granted = consent == 'granted';
    return {
      'athleteId': a.id,
      'name': _athName(a),
      'category': a.category,
      'teams': _teamsOf(a.id),
      'consent': consent,
      if (granted && last != null) ...{
        'lastWellnessDate': last['assessmentDate'],
        'answeredToday': '${last['assessmentDate']}'.startsWith(today),
        'totalScore': last['totalScore'],
        'readinessLevel': last['readinessLevel'],
        for (final f in _DemoStore._wFields) f: last[f],
        'followUp': last['followUp'],
      },
      'activeProblems': granted ? [for (final p in _problemsOf(a.id)) if (p['status'] == 'active') _brief(p)] : <Object>[],
    };
  }

  Map<String, dynamic> _bioDetail(_DemoAthlete a) {
    final granted = _consent(a.id) == 'granted';
    return {
      'athleteId': a.id,
      'organizationId': _orgId,
      'name': _athName(a),
      'category': a.category,
      'age': 19 + athletes.indexOf(a) * 3,
      'dominantHand': athletes.indexOf(a).isEven ? 'right' : 'left',
      'teams': _teamsOf(a.id),
      'mySpecialty': 'physio',
      'consent': _consent(a.id),
      if (granted) ...{
        'wellness': [
          // Del más viejo al más nuevo, como los manda el backend.
          for (final w in _wellnessOf(a.id).take(14).toList().reversed)
            {
              'date': w['assessmentDate'],
              'totalScore': w['totalScore'],
              'readinessLevel': w['readinessLevel'],
              for (final f in _DemoStore._wFields) f: w[f],
              'observations': w['observations'],
              'followUp': w['followUp'],
            },
        ],
        'background': _backgroundOf(a.id),
        'problems': _problemsOf(a.id),
        'notes': _notesOf(a.id),
      },
    };
  }

  _DemoAthlete? _ath(String id) => athletes.where((a) => a.id == id).firstOrNull;

  Map<String, _Handler> entidadRoutes() => {
        // ── Entidad ──
        'GET /v1/organizations/mine': (req, body, m) => [_orgSummary()],
        'GET /v1/organizations/([^/]+)/home': (req, body, m) => {
              'organization': _orgSummary(),
              'kpis': _orgKpis(30),
              'teams': [for (final t in teams) _orgTeam(t)],
              'athletesWithoutTeam': 0,
              'pendingInvitations': _orgMembers().where((x) => x['status'] == 'invited').length,
            },
        'GET /v1/organizations/([^/]+)/members': (req, body, m) => _orgMembers(),
        'GET /v1/organizations/([^/]+)/former-athletes': (req, body, m) => [
              {
                'memberId': 'om-ath-old',
                'userId': '33333333-3333-3333-3333-000000000010',
                'name': 'Daniel Arango',
                'role': 'athlete',
                'status': 'left',
                'category': 'BC3',
                'endedAt': _iso(_now.subtract(const Duration(days: 120))),
              },
            ],
        'POST /v1/organizations/([^/]+)/invitations': (req, body, m) => {
              'memberId': _newId('44444444'),
              'userId': null,
              'name': body?['name'] ?? body?['email'] ?? '',
              'email': body?['email'],
              'role': body?['role'] ?? 'athlete',
              'status': 'invited',
              'invitedAt': _iso(_now),
            },
        'POST /v1/organizations/([^/]+)/invitations/([^/]+)/resend': (req, body, m) => {},
        'DELETE /v1/organizations/([^/]+)/members/([^/]+)': (req, body, m) {
          _orgRemoved.add(m.group(2)!);
          return {};
        },
        'GET /v1/organizations/([^/]+)/teams': (req, body, m) => [for (final t in teams) _orgTeam(t)],
        'GET /v1/organizations/([^/]+)/performance': (req, body, m) {
          final days = int.tryParse(req.url.queryParameters['days'] ?? '') ?? 30;
          final teamId = req.url.queryParameters['teamId'];
          final cat = req.url.queryParameters['category'];
          return {
            'kpis': _orgKpis(days),
            'athletes': _orgPerformance().where((r) {
              if (cat != null && cat.isNotEmpty && r['category'] != cat) return false;
              if (teamId != null && teamId.isNotEmpty) {
                return (members[teamId] ?? const []).contains(r['userId']);
              }
              return true;
            }).toList(),
          };
        },
        'GET /v1/organizations/([^/]+)/profile': (req, body, m) => _orgProfile(),
        'PUT /v1/organizations/([^/]+)/profile': (req, body, m) => {..._orgProfile(), ...?body},
        'GET /v1/organizations/([^/]+)/announcements/recipients': (req, body, m) {
          final a = req.url.queryParameters['audience'];
          return a == 'coaches' ? 2 : a == 'athletes' ? athletes.length : athletes.length + 4;
        },
        'GET /v1/organizations/([^/]+)/announcements': (req, body, m) => _announcements(),
        'POST /v1/organizations/([^/]+)/announcements': (req, body, m) {
          final a = {
            'announcementId': _newId('55555555'),
            'title': body?['title'] ?? '',
            'message': body?['message'] ?? '',
            'audience': body?['audience'] ?? 'all',
            'sentByName': '${demoEntity.firstName} ${demoEntity.lastName}',
            'recipients': athletes.length + 4,
            'createdAt': _iso(_now),
          };
          _announcements().insert(0, a);
          return a;
        },
        // Coach y atletas: pertenecen a la liga (sin invitaciones pendientes).
        'GET /v1/me/organizations': (req, body, m) {
          final me = client._current;
          final role = me?.role == 'Athlete' ? 'athlete' : 'coach';
          final inOrg = me != null && !me.isNew && (me.role == 'Coach' || me.role == 'Athlete');
          return {
            'invitations': <Object>[],
            'memberships': [
              if (inOrg)
                {
                  'memberId': 'om-${me.id}',
                  'organizationId': _orgId,
                  'organizationName': _orgName,
                  'kind': 'liga',
                  'role': role,
                  'status': 'active',
                  'planName': 'Liga (demo)',
                  'joinedAt': '2026-02-01T00:00:00Z',
                },
            ],
          };
        },
        // ── Biomédico ──
        'GET /v1/biomed/me': (req, body, m) => [_bioMembership()],
        'GET /v1/biomed/organizations/([^/]+)/athletes': (req, body, m) => [for (final a in athletes) _bioRow(a)],
        'GET /v1/biomed/organizations/([^/]+)/athletes/([^/]+)': (req, body, m) {
          final a = _ath(m.group(2)!);
          return a == null ? _Status(404, {'success': false, 'message': 'Atleta no encontrado'}) : _bioDetail(a);
        },
        'POST /v1/biomed/organizations/([^/]+)/athletes/([^/]+)/problems': (req, body, m) {
          final p = {
            ...?body,
            'healthProblemId': _newId('66666666'),
            'status': 'active',
            'day': 0,
            'timeLossDays': 0,
            'severity': 'none',
            'specialty': 'physio',
            'createdByName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
            'notes': 0,
          };
          _problemsOf(m.group(2)!).insert(0, p);
          return p;
        },
        'PUT /v1/biomed/problems/([^/]+)': (req, body, m) {
          for (final l in _bioProblems.values) {
            for (final p in l) {
              if (p['healthProblemId'] == m.group(1)) {
                p.addAll({...?body});
                return p;
              }
            }
          }
          return _Status(404, {'success': false});
        },
        'POST /v1/biomed/problems/([^/]+)/close': (req, body, m) {
          for (final l in _bioProblems.values) {
            for (final p in l) {
              if (p['healthProblemId'] == m.group(1)) {
                p
                  ..['status'] = 'closed'
                  ..['availability'] = 'available'
                  ..['closedAt'] = _iso(_now);
                return p;
              }
            }
          }
          return _Status(404, {'success': false});
        },
        'POST /v1/biomed/organizations/([^/]+)/athletes/([^/]+)/notes': (req, body, m) {
          final n = {
            ...?body,
            'clinicalNoteId': _newId('77777777'),
            'specialty': 'physio',
            'authorName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
            'mine': true,
            'createdAt': _iso(_now),
          };
          _notesOf(m.group(2)!).insert(0, n);
          return n;
        },
        'PUT /v1/biomed/notes/([^/]+)': (req, body, m) {
          for (final l in _bioNotes.values) {
            for (final n in l) {
              if (n['clinicalNoteId'] == m.group(1)) {
                n.addAll({...?body});
                return n;
              }
            }
          }
          return _Status(404, {'success': false});
        },
        'PUT /v1/biomed/organizations/([^/]+)/athletes/([^/]+)/background': (req, body, m) {
          final b = {
            ...?body,
            'updatedByName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
            'updatedAt': _iso(_now),
          };
          _bioBackground[m.group(2)!] = b;
          return b;
        },
        // El atleta ve qué profesionales pidieron acceso a su información.
        'GET /v1/me/biomed/consents': (req, body, m) => [
              {
                'organizationId': _orgId,
                'organizationName': _orgName,
                'professionalId': demoBiomed.id,
                'professionalName': '${demoBiomed.firstName} ${demoBiomed.lastName}',
                'specialty': 'physio',
                'status': 'granted',
                'decidedAt': '2026-02-03T00:00:00Z',
              },
              {
                'organizationId': _orgId,
                'organizationName': _orgName,
                'professionalId': _orgDoctor.$1,
                'professionalName': _orgDoctor.$2,
                'specialty': 'doctor',
                'status': 'granted',
                'decidedAt': '2026-02-03T00:00:00Z',
              },
            ],
      };
}

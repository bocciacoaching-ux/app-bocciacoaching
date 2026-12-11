// MODO DEMO — simulación básica de la agenda del coach, pruebas SAREMAS+
// diseñadas y entrenamiento teórico (cuestionarios). No se versiona.
part of 'mock_api.dart';

final _demoActivities = <Map<String, dynamic>>[];
final _demoTemplates = <Map<String, dynamic>>[];
final _demoQuizzes = <Map<String, dynamic>>[];
final _demoQuestions = <Map<String, dynamic>>[];

extension _DemoOscarNew on _DemoStore {
  Map<String, dynamic> _emptyAchievements(String id) => {
        'athleteId': id,
        'athleteName': nameOf(id),
        'gold': 0,
        'silver': 0,
        'bronze': 0,
        'tournaments': 0,
        'byLevel': <String, int>{},
        'byTeam': <Object>[],
        'items': <Object>[],
      };

  /// Microciclos y sesiones de los macrociclos del coach que caen entre
  /// [from] y [to] (yyyy-MM-dd, ambos incluidos).
  Map<String, List<Map<String, dynamic>>> _agendaPlans(String from, String to, String team) {
    final f = DateTime.tryParse(from) ?? DateTime(2000);
    final t = (DateTime.tryParse(to) ?? DateTime(2100)).add(const Duration(days: 1));
    final micros = <Map<String, dynamic>>[];
    final out = <Map<String, dynamic>>[];
    for (final x in macrocycles) {
      if (x['coachId'] != _me) continue;
      if (team.isNotEmpty && x['teamId'] != team) continue;
      for (final u in (x['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final s = DateTime.parse(u['startDate'] as String);
        final e = DateTime.parse(u['endDate'] as String);
        if (!s.isBefore(t) || e.isBefore(f)) continue;
        micros.add({
          'microcycleId': u['microcycleId'],
          'macrocycleId': x['macrocycleId'],
          'athleteId': x['athleteId'],
          'athleteName': x['athleteName'],
          'macrocycleName': x['name'],
          'number': u['number'],
          'type': u['type'],
          'startDate': u['startDate'],
          'endDate': u['endDate'],
        });
        for (final ss in sessions.values.where((ss) => ss['microcycleId'] == u['microcycleId'])) {
          final d = DateTime.parse(ss['startTime'] as String);
          if (d.isBefore(f) || !d.isBefore(t)) continue;
          out.add({
            'trainingSessionId': ss['trainingSessionId'],
            'microcycleId': u['microcycleId'],
            'macrocycleId': x['macrocycleId'],
            'athleteId': x['athleteId'],
            'athleteName': x['athleteName'],
            'macrocycleName': x['name'],
            'microcycleNumber': u['number'],
            'microcycleType': u['type'],
            'date': _iso(DateTime(d.year, d.month, d.day)),
            'dayOfWeek': ss['dayOfWeek'],
            'status': ss['status'],
            'duration': ss['duration'],
            'throws': ss['maxThrows'],
            'parts': (ss['sessionParts'] as List? ?? ss['parts'] as List? ?? const []).length,
            'hasTheory': false,
          });
        }
      }
    }
    return {'microcycles': micros, 'sessions': out};
  }

  Map<String, _Handler> oscarNewRoutes() => {
        // ── Agenda del entrenador ─────────────────────────────────────
        'GET /v1/coach/agenda': (req, body, m) {
          final team = _q(req, 'teamId');
          return {
            'activities': _demoActivities
                .where((a) => a['coachId'] == _me && (team.isEmpty || a['teamId'] == null || a['teamId'] == team))
                .toList(),
            ..._agendaPlans(_q(req, 'from'), _q(req, 'to'), team),
          };
        },
        'POST /v1/coach/activities': (req, body, m) {
          final a = {...?body, 'activityId': _newId('a1a1a1a1'), 'coachId': _me};
          _demoActivities.add(a);
          return a;
        },
        'PUT /v1/coach/activities/([^/]+)': (req, body, m) {
          final i = _demoActivities.indexWhere((a) => a['activityId'] == m.group(1));
          if (i < 0) return _Status(404, {'success': false, 'message': 'No encontrada'});
          return _demoActivities[i] = {..._demoActivities[i], ...?body, 'activityId': m.group(1)};
        },
        'DELETE /v1/coach/activities/([^/]+)': (req, body, m) {
          _demoActivities.removeWhere((a) => a['activityId'] == m.group(1));
          return true;
        },

        // ── Pruebas SAREMAS+ diseñadas ────────────────────────────────
        // Lista vacía = la app muestra solo la prueba estándar.
        'GET /v1/saremas/templates': (req, body, m) => _demoTemplates.toList(),
        'POST /v1/saremas/templates': (req, body, m) {
          final t = {...?body, 'templateId': _newId('b2b2b2b2'), 'isBuiltIn': false, 'updatedAt': _iso(DateTime.now())};
          _demoTemplates.add(t);
          return t;
        },
        'PUT /v1/saremas/templates/([^/]+)': (req, body, m) {
          final i = _demoTemplates.indexWhere((t) => t['templateId'] == m.group(1));
          if (i < 0) return _Status(404, {'success': false, 'message': 'No encontrada'});
          return _demoTemplates[i] = {..._demoTemplates[i], ...?body, 'updatedAt': _iso(DateTime.now())};
        },
        'DELETE /v1/saremas/templates/([^/]+)': (req, body, m) {
          _demoTemplates.removeWhere((t) => t['templateId'] == m.group(1));
          return true;
        },


        // ── Palmarés y medallas (vacío: el atleta puede cargar los suyos) ──
        'GET /v1/me/achievements': (req, body, m) => _emptyAchievements(_me),
        'GET /v1/athletes/([^/]+)/achievements': (req, body, m) => _emptyAchievements(m.group(1)!),
        'GET /v1/achievements/medals': (req, body, m) => [
              for (final id in _q(req, 'athleteIds').split(',').where((e) => e.isNotEmpty))
                {'athleteId': id, 'gold': 0, 'silver': 0, 'bronze': 0}
            ],

        // ── Indicadores de entrenamiento (sin datos en el demo) ──────
        'GET /v1/statistics/training': (req, body, m) => {
              'athleteId': _q(req, 'athleteId').isEmpty ? null : _q(req, 'athleteId'),
              'from': _q(req, 'from'),
              'to': _q(req, 'to'),
              'sessions': 0,
              'sessionsDone': 0,
              'athletes': 0,
              'avgRpe': 0,
              'total': <String, Object>{},
            },
        'POST /v1/me/push-tokens': (req, body, m) => true,
        // Entrenamientos en vivo y bochas calibradas: vacíos en el demo.
        'GET /v1/coach/live-trainings': (req, body, m) => <Object>[],
        'GET /v1/me/boccia-balls': (req, body, m) => <Object>[],
        'GET /v1/coach/athletes/([^/]+)/boccia-balls': (req, body, m) => <Object>[],
        'GET /v1/me/boccia-balls/performance': (req, body, m) => <String, Object>{},
        'GET /v1/coach/athletes/([^/]+)/boccia-balls/performance': (req, body, m) => <String, Object>{},
        // Comunidad, macro compartido, perfil verificado y disponibilidad:
        // respuestas vacías pero válidas (sin datos de ejemplo todavía).
        'GET /v1/feed': (req, body, m) => {'items': <Object>[]},
        'GET /v1/feed/compose-options': (req, body, m) => {'teams': <Object>[]},
        'GET /v1/feed/blocks': (req, body, m) => <Object>[],
        'GET /v1/feed/tags': (req, body, m) => <Object>[],
        'GET /v1/feed/mention-suggestions': (req, body, m) => <Object>[],
        'GET /v1/feed/search': (req, body, m) => {'query': req.url.queryParameters['q'] ?? '', 'tags': <Object>[], 'people': <Object>[], 'posts': <Object>[]},
        'GET /v1/exercise-bank': (req, body, m) => <Object>[],
        'GET /v1/double-load/requests': (req, body, m) => {'incoming': <Object>[], 'outgoing': <Object>[], 'pendingIncoming': 0},
        'PUT /v1/microcycles/([^/]+)/marks/([^/]+)': (req, body, m) => {'notes': <Object>[]},
        'DELETE /v1/microcycles/([^/]+)/marks/([^/]+)': (req, body, m) => {'notes': <Object>[]},
        'GET /v1/macrocycles/([^/]+)/collab': (req, body, m) => {'macrocycleId': m.group(1), 'canEdit': true},
        'GET /v1/macrocycles/([^/]+)/comments': (req, body, m) => {'items': <Object>[]},
        'GET /v1/me/verification': (req, body, m) => {'status': 'none'},
        'GET /v1/me/availability': (req, body, m) => {'days': <Object>[]},
        'GET /v1/coach/athletes/([^/]+)/availability': (req, body, m) => {'athleteId': m.group(1), 'days': <Object>[]},
        'GET /v1/coach/microcycles/([^/]+)/availability': (req, body, m) => <String, Object>{},

        // ── Entrenamiento teórico ─────────────────────────────────────
        'GET /v1/rule-questions': (req, body, m) => {
              'topics': <String>{for (final q in _demoQuestions) q['topic']?.toString() ?? ''}.toList(),
              'questions': _demoQuestions.toList(),
            },
        'POST /v1/rule-questions': (req, body, m) {
          final q = {...?body, 'id': _newId('c3c3c3c3'), 'source': 'mine'};
          _demoQuestions.add(q);
          return q;
        },
        'PUT /v1/rule-questions/([^/]+)': (req, body, m) {
          final i = _demoQuestions.indexWhere((q) => q['id'] == m.group(1));
          if (i < 0) return _Status(404, {'success': false, 'message': 'No encontrada'});
          return _demoQuestions[i] = {..._demoQuestions[i], ...?body};
        },
        'DELETE /v1/rule-questions/([^/]+)': (req, body, m) {
          _demoQuestions.removeWhere((q) => q['id'] == m.group(1));
          return true;
        },
        'GET /v1/quizzes': (req, body, m) => _demoQuizzes
            .map((q) => {...q, 'questionCount': (q['items'] as List? ?? const []).length})
            .toList(),
        'GET /v1/quizzes/([^/]+)/attempts': (req, body, m) => <Object>[],
        'GET /v1/quizzes/([^/]+)': (req, body, m) =>
            _demoQuizzes.where((q) => q['quizId'] == m.group(1)).firstOrNull ??
            _Status(404, {'success': false, 'message': 'No encontrado'}),
        'POST /v1/quizzes': (req, body, m) {
          final q = {...?body, 'quizId': _newId('d4d4d4d4'), 'createdAt': _iso(DateTime.now())};
          _demoQuizzes.add(q);
          return q;
        },
        'PUT /v1/quizzes/([^/]+)': (req, body, m) {
          final i = _demoQuizzes.indexWhere((q) => q['quizId'] == m.group(1));
          if (i < 0) return _Status(404, {'success': false, 'message': 'No encontrado'});
          return _demoQuizzes[i] = {..._demoQuizzes[i], ...?body, 'quizId': m.group(1)};
        },
        'DELETE /v1/quizzes/([^/]+)': (req, body, m) {
          _demoQuizzes.removeWhere((q) => q['quizId'] == m.group(1));
          return true;
        },
      };
}

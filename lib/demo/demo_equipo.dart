// MODO DEMO — entrenadores del equipo, «Mis equipos» del deportista y su
// historial de evaluaciones (pantallas nuevas de main). No se versiona.
part of 'mock_api.dart';

/// Entrenadores invitados de cada equipo (además del responsable).
final _demoExtraCoaches = <String, List<Map<String, dynamic>>>{};

extension _DemoEquipo on _DemoStore {
  List<Map<String, dynamic>> _equipoCoaches(String teamId) {
    final t = teamById(teamId);
    if (t == null) return const [];
    final extra = _demoExtraCoaches.putIfAbsent(teamId, () => [
          if (teamId == teams.first['teamId'])
            {
              'userId': '22222222-2222-2222-2222-0000000000c2',
              'name': 'Martín Gil',
              'email': 'martin.gil@demo.com',
              'image': null,
              'isOwner': false,
              'since': _iso(_now.subtract(const Duration(days: 45))),
            },
        ]);
    return [
      {
        'userId': t['coachId'],
        'name': nameOf(t['coachId'] as String),
        'email': 'coach@demo.com',
        'image': null,
        'isOwner': true,
        'since': _iso(_now.subtract(const Duration(days: 400))),
      },
      ...extra,
    ];
  }

  Map<String, _Handler> equipoRoutes() => {
        'GET /v1/teams/([^/]+)/coaches': (req, body, m) {
          final id = m.group(1)!;
          final t = teamById(id);
          if (t == null) return _Status(404, {'success': false, 'message': 'Equipo no encontrado.'});
          return {
            'teamId': id,
            'teamName': t['nameTeam'],
            'athleteCount': (members[id] ?? const []).length,
            'canManage': t['coachId'] == _me,
            'coaches': _equipoCoaches(id),
          };
        },
        'DELETE /v1/teams/([^/]+)/coaches/([^/]+)': (req, body, m) {
          _equipoCoaches(m.group(1)!);
          _demoExtraCoaches[m.group(1)!]?.removeWhere((c) => c['userId'] == m.group(2));
          return <String, dynamic>{};
        },
        'GET /v1/me/teams': (req, body, m) => [
              for (final t in teams)
                if ((members[t['teamId']] ?? const []).contains(_me))
                  {
                    'teamId': t['teamId'],
                    'name': t['nameTeam'],
                    'image': t['image'],
                    'coachName': nameOf(t['coachId'] as String),
                    'since': _iso(_now.subtract(const Duration(days: 300))),
                  }
            ],
        'DELETE /v1/teams/([^/]+)/athletes/([^/]+)': (req, body, m) {
          members[m.group(1)!]?.remove(m.group(2));
          return <String, dynamic>{};
        },
        'GET /v1/athletes/([^/]+)/evaluation-history': (req, body, m) {
          final aid = m.group(1)!;
          String? teamIdOf(String? name) {
            for (final t in teams) {
              if (t['nameTeam'] == name) return t['teamId'] as String;
            }
            return null;
          }
          return {
            'evaluations': [
              for (final e in _ejShareEvalsOf(aid))
                () {
                  final s = Map<String, dynamic>.from(e['summary'] as Map);
                  final tid = teamIdOf(s['teamName'] as String?);
                  return {
                    ...s,
                    'teamId': tid ?? 'otro-${s['teamName']}',
                    'fromOtherTeam': tid == null,
                  };
                }(),
            ],
          };
        },
        'GET /v1/athletes/([^/]+)/evaluation-history/([^/]+)/([^/]+)': (req, body, m) {
          for (final e in _ejShareEvalsOf(m.group(1)!)) {
            final s = e['summary'] as Map;
            if (s['kind'] == m.group(2) && s['id'] == m.group(3)) return {'throws': e['throws']};
          }
          return {'throws': <Object>[]};
        },
      };
}

// MODO DEMO — inicio del entrenador, planificador de microciclos,
// efectividad por ejercicio, foto de perfil y firma. No se versiona.
part of 'mock_api.dart';

/// Catálogo de ejercicios por componente (clave → (nombre, ejercicios)).
const _planCatalog = <String, (String, List<(String, String, double)>)>{
  'propulsion': ('Propulsión', [
    ('FUE', 'Control de fuerza', 0.45),
    ('DIR', 'Control de dirección', 0.35),
    ('LAR', 'Lanzamientos largos', 0.20),
  ]),
  'saremas': ('SAREMAS+', [
    ('ARR', 'Arrimar', 0.30),
    ('ROM', 'Romper', 0.20),
    ('EMP', 'Empujar', 0.20),
    ('SAP', 'Sapito', 0.15),
    ('SAL', 'Salida', 0.15),
  ]),
  '2x1': ('2x1', [
    ('VEN', 'Situaciones de ventaja', 0.6),
    ('DEF', 'Defensa en desventaja', 0.4),
  ]),
  'escenarios': ('Escenarios de juego', [
    ('FIN', 'Final de parcial', 0.6),
    ('TIE', 'Bola de tie-break', 0.4),
  ]),
};

/// Gestos SAREMAS+ que alimentan cada ejercicio del catálogo.
const _planSaremasGestures = <String, List<String>>{
  'ARR': ['Arrimar', 'Arrima R Zona'],
  'ROM': ['Romper', 'Romper AE'],
  'EMP': ['Empujar A', 'Empujar F', 'Empujar LA'],
  'SAP': ['Sapito Ras', 'Sapito AE'],
  'SAL': ['Salida'],
};

const _planDays = [
  ('Lunes', 'Lunes'),
  ('Martes', 'Martes'),
  ('Miercoles', 'Miércoles'),
  ('Jueves', 'Jueves'),
  ('Viernes', 'Viernes'),
  ('Sabado', 'Sábado'),
  ('Domingo', 'Domingo'),
];

/// Plantillas por defecto: % del VPM por día (lu..do) y reparto entre
/// propulsión, SAREMAS+, 2x1 y escenarios.
const _planTemplates = <String, (List<double>, List<double>)>{
  'ordinario': ([0.8, 0, 0.7, 0, 0.8, 0.4, 0], [0.40, 0.35, 0.15, 0.10]),
  'choque': ([1.0, 0, 0.9, 0, 1.0, 0.5, 0], [0.45, 0.35, 0.10, 0.10]),
  'activacion': ([0.7, 0, 0.6, 0, 0.7, 0, 0], [0.30, 0.35, 0.15, 0.20]),
  'competitivo': ([0.6, 0, 0.5, 0, 0.4, 0, 0], [0.20, 0.30, 0.20, 0.30]),
  'recuperacion': ([0.5, 0, 0.4, 0, 0.5, 0, 0], [0.40, 0.40, 0.10, 0.10]),
  'descarga': ([0.5, 0, 0.5, 0, 0.3, 0, 0], [0.40, 0.40, 0.10, 0.10]),
  'evaluacion': ([0.6, 0, 0.8, 0, 0.6, 0, 0], [0.50, 0.40, 0.05, 0.05]),
};

const _planTemplateNames = {
  'ordinario': 'Ordinario',
  'choque': 'Choque (volumen)',
  'activacion': 'Activación',
  'competitivo': 'Competitivo',
  'recuperacion': 'Recuperación',
  'descarga': 'Descarga',
  'evaluacion': 'Evaluación',
};

extension _DemoPlanning on _DemoStore {
  Map<String, _Handler> planningRoutes() => {
        // ── Inicio del entrenador ─────────────────────────────────────
        'GET /v1/teams/([^/]+)/home': (req, body, m) => teamHome(m.group(1)!),

        // ── Planificador de microciclos ───────────────────────────────
        'GET /v1/microcycles/([^/]+)/plan': (req, body, m) => microPlan(
            m.group(1)!,
            vpm: int.tryParse(_q(req, 'vpm')),
            type: _q(req, 'type')),
        'POST /v1/microcycles/([^/]+)/plan': (req, body, m) =>
            saveMicroPlan(m.group(1)!, body ?? const {}),
        'PUT /v1/micro-templates/([^/]+)': (req, body, m) {
          customTemplates[m.group(1)!] = body ?? {};
          return true;
        },
        'DELETE /v1/micro-templates/([^/]+)': (req, body, m) {
          customTemplates.remove(m.group(1)!);
          return true;
        },
        'GET /v1/athletes/([^/]+)/vpm': (req, body, m) => vpmInfo(m.group(1)!),
        'PUT /v1/athletes/([^/]+)/vpm': (req, body, m) {
          final v = (body?['baseVpm'] as num?)?.toInt() ?? 0;
          if (v <= 0) {
            return _Status(400, {'success': false, 'message': 'El VPM debe ser mayor que 0.'});
          }
          vpmBase[m.group(1)!] = v;
          return vpmInfo(m.group(1)!);
        },
        'GET /v1/teams/([^/]+)/vpm': (req, body, m) =>
            (members[m.group(1)] ?? const <String>[]).map(vpmInfo).toList(),

        // ── Efectividad por ejercicio ─────────────────────────────────
        'GET /v1/athletes/([^/]+)/effectiveness': (req, body, m) =>
            effectiveness(m.group(1)!),
        'GET /v1/session-parts/([^/]+)/effectiveness': (req, body, m) {
          final aid = _athleteOfPart(m.group(1)!);
          return aid == null
              ? _wNotFound('No se encontró la parte de la sesión.')
              : effectiveness(aid);
        },

        // ── Foto de perfil y firma ────────────────────────────────────
        'PUT /v1/me/photo': (req, body, m) {
          final raw = body?['image']?.toString() ?? '';
          final i = raw.indexOf('base64,');
          final b64 = i >= 0 ? raw.substring(i + 7) : raw;
          profileEdits.putIfAbsent(_me, () => {})['image'] = b64;
          return {'image': b64};
        },
        'DELETE /v1/me/photo': (req, body, m) {
          profileEdits.putIfAbsent(_me, () => {})['image'] = null;
          return true;
        },
        'GET /v1/me/signature': (req, body, m) {
          final s = signatures[_me];
          return s == null
              ? _wNotFound('No hay firma guardada.')
              : {'imageDataUrl': s};
        },
        'PUT /v1/me/signature': (req, body, m) {
          signatures[_me] = body?['imageDataUrl']?.toString() ?? '';
          return {'imageDataUrl': signatures[_me]};
        },
        'DELETE /v1/me/signature': (req, body, m) {
          signatures.remove(_me);
          return true;
        },
      };

  // ════════════════════════════════════════════════════════════════════
  // INICIO DEL ENTRENADOR (GET /v1/teams/{id}/home)
  // ════════════════════════════════════════════════════════════════════
  Object teamHome(String teamId) {
    final team = teamById(teamId);
    if (team == null) {
      return _Status(404, {'success': false, 'message': 'No se encontró el equipo.', 'data': null});
    }
    final now = _now;
    final today = _day(now);
    final ids = members[teamId] ?? const <String>[];
    final roster = ids.map(athleteById).whereType<_DemoAthlete>().toList();

    // ── Deportistas por categoría ──
    final cats = <String, int>{};
    for (final a in roster) {
      cats[a.category] = (cats[a.category] ?? 0) + 1;
    }
    final catKeys = cats.keys.toList()..sort();

    // ── Bienestar de hoy ──
    final w = _wTeamSummary(teamId, _wDay(now));
    final done = (w['assessments'] as List).cast<Map<String, dynamic>>();
    final alerts = [
      for (final a in done)
        if (a['readinessLevel'] != 'Green')
          {
            'athleteId': a['athleteId'],
            'athleteName': a['athleteName'],
            'readinessLevel': a['readinessLevel'],
            'totalScore': a['totalScore'],
            'observations': a['observations'] ??
                (a['followUp'] as Map?)?['painNote'] ??
                _followUpSummary(a['followUp'] as Map?),
          },
    ];

    // ── Evaluaciones del equipo ──
    final evals = _teamEvaluations(teamId);
    int inWindow(int from, int to) => evals.where((e) {
          final d = now.difference(e.date).inDays;
          return d >= from && d < to;
        }).length;

    // ── Rendimiento por deportista ──
    final perf = <Map<String, dynamic>>[];
    for (final a in roster) {
      final row = _athletePerformance(a, teamId);
      perf.add(row);
    }
    perf.sort((x, y) => ((y['overall'] as double?) ?? -1).compareTo((x['overall'] as double?) ?? -1));
    double? avgOf(String k) {
      final v = perf.map((r) => r[k] as double?).whereType<double>().toList();
      return v.isEmpty ? null : _r1(v.reduce((a, b) => a + b) / v.length);
    }

    // ── Planificación ──
    final macros = macrocycles.where((x) => x['teamId'] == teamId).toList();
    final active = <Map<String, dynamic>>[];
    final events = <String, Map<String, dynamic>>{};
    var weekPlanned = 0, weekCompleted = 0;
    final todaySessions = <Map<String, dynamic>>[];
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    for (final x in macros) {
      final start = DateTime.parse(x['startDate'] as String);
      final end = DateTime.parse(x['endDate'] as String);
      final micros = (x['microcycles'] as List).cast<Map<String, dynamic>>();
      if (!today.isBefore(start) && !today.isAfter(end)) {
        final cur = _microAt(micros, today);
        active.add({
          'macrocycleId': x['macrocycleId'],
          'name': x['name'],
          'athleteName': x['athleteName'],
          'startDate': x['startDate'],
          'endDate': x['endDate'],
          'currentWeek': cur?['number'] ?? 0,
          'totalWeeks': micros.length,
          'periodName': cur?['periodName'],
          'mesocycleName': cur?['mesocycleName'],
          'microcycleType': cur?['type'],
        });
      }
      for (final e in (x['events'] as List).cast<Map<String, dynamic>>()) {
        final s = DateTime.parse(e['startDate'] as String);
        final en = DateTime.parse(e['endDate'] as String);
        if (en.isBefore(today) || s.difference(today).inDays > 120) continue;
        final key = '${e['name']}|${e['startDate']}';
        final ev = events.putIfAbsent(
            key,
            () => {
                  'name': e['name'],
                  'type': e['type'],
                  'startDate': e['startDate'],
                  'endDate': e['endDate'],
                  'location': e['location'],
                  'daysLeft': s.isBefore(today) ? 0 : _day(s).difference(today).inDays,
                  'athletes': <String>[],
                });
        (ev['athletes'] as List<String>).add(x['athleteName'] as String);
      }
      for (final u in micros) {
        for (final s in sessions.values.where((s) => s['microcycleId'] == u['microcycleId'])) {
          final st = DateTime.tryParse(s['startTime'] as String? ?? '');
          if (st == null) continue;
          final finished = s['status'] == 'Finalizada' || s['status'] == 'Terminada';
          if (!st.isBefore(weekStart) && st.isBefore(weekEnd)) {
            weekPlanned++;
            if (finished) weekCompleted++;
          }
          if (_day(st) == today) {
            todaySessions.add({
              'trainingSessionId': s['trainingSessionId'],
              'athleteName': x['athleteName'],
              'macrocycleName': x['name'],
              'status': s['status'],
              'duration': s['duration'],
              'microcycleType': u['type'],
            });
          }
        }
      }
    }
    final upcoming = events.values.toList()
      ..sort((a, b) => (a['startDate'] as String).compareTo(b['startDate'] as String));

    return {
      'teamId': teamId,
      'teamName': team['nameTeam'],
      'country': team['country'],
      'today': '${_wDay(now)}T00:00:00',
      'athletes': {
        'total': roster.length,
        'byCategory': [for (final k in catKeys) {'label': k, 'count': cats[k]}],
      },
      'wellness': {
        'available': roster.isNotEmpty,
        'total': w['totalAthletes'],
        'completed': w['completed'],
        'pending': w['pending'],
        'green': w['green'],
        'yellow': w['yellow'],
        'red': w['red'],
        'averageScore': done.isEmpty
            ? null
            : _r1(done.map((a) => a['averageScore'] as num).reduce((a, b) => a + b) / done.length),
        'alerts': alerts,
        'pendingAthletes': w['pendingAthletes'],
      },
      'evaluations': {
        'completedLast30Days': inWindow(0, 30),
        'completedPrevious30Days': inWindow(30, 60),
        'completedTotal': evals.length,
        'lastEvaluationDate': evals.isEmpty ? null : _iso(evals.first.date),
        // La demo no tiene evaluaciones a medias (GetActiveEvaluation → null).
        'active': <Object>[],
        'recent': [
          for (final e in evals.take(5))
            {
              'evaluationId': e.id,
              'kind': e.kind,
              'description': e.description,
              'evaluationDate': _iso(e.date),
              'athletes': e.scores.length,
              'average': e.scores.isEmpty
                  ? null
                  : _r1(e.scores.reduce((a, b) => a + b) / e.scores.length),
            },
        ],
      },
      'performance': {
        'strengthAverage': avgOf('strength'),
        'directionAverage': avgOf('direction'),
        'saremasAverage': avgOf('saremas'),
        'athletes': perf,
      },
      'planning': {
        'activeMacrocycles': active,
        'upcomingEvents': upcoming,
      },
      'sessions': {
        'weekPlanned': weekPlanned,
        'weekCompleted': weekCompleted,
        'todayPlanned': todaySessions.length,
        'today': todaySessions,
      },
    };
  }

  String? _followUpSummary(Map<dynamic, dynamic>? f) {
    if (f == null) return null;
    final areas = (f['painAreas'] as List? ?? const [])
        .map((a) => (a as Map)['name']?.toString())
        .whereType<String>()
        .toList();
    if (areas.isEmpty) return null;
    final i = f['painIntensity'];
    return 'Dolor en ${areas.join(', ').toLowerCase()}${i == null ? '' : ' ($i/10)'}';
  }

  /// Evaluaciones terminadas del equipo (más reciente primero) con el
  /// resultado (%) de cada atleta.
  List<({String id, String kind, String description, DateTime date, List<double> scores})>
      _teamEvaluations(String teamId) {
    final out = <({String id, String kind, String description, DateTime date, List<double> scores})>[];
    for (final ev in strengthForTeam(teamId)) {
      out.add((
        id: ev['id'] as String,
        kind: 'fuerza',
        description: ev['description'] as String,
        date: DateTime.parse(ev['evaluationDate'] as String),
        scores: [
          for (final id in (ev['athleteIds'] as List).cast<String>())
            if (effOf(ev, id) case final v?) v,
        ],
      ));
    }
    for (final ev in direction.where((e) => e['teamId'] == teamId)) {
      out.add((
        id: ev['assessDirectionId'] as String,
        kind: 'direccion',
        description: ev['description'] as String,
        date: DateTime.parse(ev['evaluationDate'] as String),
        scores: [
          for (final id in (ev['athletes'] as List).cast<String>())
            if (dirEffOf(ev, id) case final v?) v,
        ],
      ));
    }
    for (final ev in saremas.where((e) => e['teamId'] == teamId)) {
      out.add((
        id: ev['saremasEvalId'] as String,
        kind: 'saremas',
        description: ev['description'] as String,
        date: DateTime.parse(ev['evaluationDate'] as String),
        scores: [
          for (final id in (ev['athletes'] as List).cast<String>())
            if (sarTotalOf(ev, id) != null) _r1(sarTotalOf(ev, id)! / 140 * 100),
        ],
      ));
    }
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  Map<String, dynamic> _athletePerformance(_DemoAthlete a, String teamId) {
    int byDate(Map<String, dynamic> x, Map<String, dynamic> y) =>
        (y['evaluationDate'] as String).compareTo(x['evaluationDate'] as String);
    final str = strengthForTeam(teamId).where((e) => effOf(e, a.id) != null).toList();
    final dir = direction
        .where((e) => e['teamId'] == teamId && dirEffOf(e, a.id) != null)
        .toList()
      ..sort(byDate);
    final sar = saremas
        .where((e) => e['teamId'] == teamId && sarTotalOf(e, a.id) != null)
        .toList()
      ..sort(byDate);
    final s = str.map((e) => effOf(e, a.id)!).toList();
    final d = dir.map((e) => dirEffOf(e, a.id)!).toList();
    final p = sar.map((e) => _r1(sarTotalOf(e, a.id)! / 140 * 100)).toList();
    double? trend(List<double> l) => l.length < 2 ? null : _r1(l[0] - l[1]);
    final latest = [s.firstOrNull, d.firstOrNull, p.firstOrNull].whereType<double>().toList();
    final dates = [
      if (str.isNotEmpty) str.first['evaluationDate'] as String,
      if (dir.isNotEmpty) dir.first['evaluationDate'] as String,
      if (sar.isNotEmpty) sar.first['evaluationDate'] as String,
    ]..sort();
    return {
      'athleteId': a.id,
      'athleteName': a.name,
      'category': a.category,
      'strength': s.firstOrNull,
      'strengthTrend': trend(s),
      'direction': d.firstOrNull,
      'directionTrend': trend(d),
      'saremas': p.firstOrNull,
      'saremasTrend': trend(p),
      'overall': latest.isEmpty ? null : _r1(latest.reduce((x, y) => x + y) / latest.length),
      'lastEvaluationDate': dates.isEmpty ? null : dates.last,
    };
  }

  Map<String, dynamic>? _microAt(List<Map<String, dynamic>> micros, DateTime day) {
    for (final u in micros) {
      final s = DateTime.parse(u['startDate'] as String);
      final e = DateTime.parse(u['endDate'] as String);
      if (!day.isBefore(_day(s)) && !day.isAfter(_day(e))) return u;
    }
    return null;
  }

  // ════════════════════════════════════════════════════════════════════
  // PLANIFICADOR DE MICROCICLOS
  // ════════════════════════════════════════════════════════════════════
  (Map<String, dynamic>, Map<String, dynamic>)? _findMicro(String microId) {
    for (final x in macrocycles) {
      for (final u in (x['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        if (u['microcycleId'] == microId) return (x, u);
      }
    }
    return null;
  }

  Map<String, dynamic> vpmInfo(String athleteId) {
    final a = athleteById(athleteId);
    final custom = vpmBase[athleteId];
    final suggested = _suggestedVpm(a?.category);
    return {
      'athleteId': athleteId,
      'athleteName': nameOf(athleteId),
      'category': a?.category,
      'baseVpm': custom ?? suggested,
      'isSuggested': custom == null,
      'source': custom == null
          ? 'Sugerido para ${a?.category ?? 'su categoría'}'
          : 'Definido por el entrenador',
    };
  }

  int _suggestedVpm(String? category) => switch (category) {
        'BC1' => 300,
        'BC2' => 320,
        'BC3' => 240,
        'BC4' => 280,
        _ => 300,
      };

  Object microPlan(String microId, {int? vpm, String? type}) {
    final found = _findMicro(microId);
    if (found == null) {
      return _Status(404, {'success': false, 'message': 'No se encontró el microciclo.', 'data': null});
    }
    final (macro, micro) = found;
    final micros = (macro['microcycles'] as List).cast<Map<String, dynamic>>();
    final athleteId = macro['athleteId'] as String? ?? '';
    final week = (micro['number'] as num?)?.toInt() ?? 1;
    final start = _day(DateTime.parse(micro['startDate'] as String));
    final end = _day(DateTime.parse(micro['endDate'] as String));

    Map<String, dynamic>? within(List? list) {
      for (final p in (list ?? const []).cast<Map<String, dynamic>>()) {
        final s = _day(DateTime.parse(p['startDate'] as String));
        final e = _day(DateTime.parse(p['endDate'] as String));
        if (!start.isBefore(s) && !start.isAfter(e)) return p;
      }
      return null;
    }

    final period = within(macro['periods'] as List?);
    final meso = within(macro['mesocycles'] as List?);
    final mesoStart = meso == null ? start : _day(DateTime.parse(meso['startDate'] as String));
    final weekInMeso = start.difference(mesoStart).inDays ~/ 7 + 1;
    final events = [
      for (final e in (macro['events'] as List? ?? const []).cast<Map<String, dynamic>>())
        if (!_day(DateTime.parse(e['endDate'] as String)).isBefore(start) &&
            !_day(DateTime.parse(e['startDate'] as String)).isAfter(end))
          e,
    ];

    // ── VPM ──
    final info = vpmInfo(athleteId);
    final base = info['baseVpm'] as int;
    final stage = switch (period?['type']) {
      'preparatorioGeneral' => 1.0,
      'preparatorioEspecial' => 0.9,
      'competitivo' => 0.8,
      'transicion' => 0.6,
      _ => 1.0,
    };
    final progression = weekInMeso == 1 ? 0.9 : 1.0;
    final calculated = (base * stage * progression).round();
    final weekVpm = vpm ?? calculated;

    // ── Plantilla ──
    final weekType = normalizeType(micro['type']?.toString());
    final key = (type != null && _planTemplates.containsKey(type)) ? type : weekType;
    final (dayPct, compPct) = _planTemplates[key]!;
    final custom = customTemplates[key];

    double customDayPct(int i, double fallback) {
      final days = (custom?['days'] as List?)?.cast<Map<String, dynamic>>();
      final d = days?.where((d) => d['day'] == _planDays[i].$1).firstOrNull;
      return (d?['percent'] as num?)?.toDouble() ?? fallback;
    }

    double customCompPct(int dayIdx, String compKey, double fallback) {
      final days = (custom?['days'] as List?)?.cast<Map<String, dynamic>>();
      final d = days?.where((d) => d['day'] == _planDays[dayIdx].$1).firstOrNull;
      final c = (d?['components'] as List?)
          ?.cast<Map<String, dynamic>>()
          .where((c) => c['key'] == compKey)
          .firstOrNull;
      return (c?['percent'] as num?)?.toDouble() ?? fallback;
    }

    List<double> customWeights(String compKey, List<double> fallback) {
      final c = (custom?['components'] as List?)
          ?.cast<Map<String, dynamic>>()
          .where((c) => c['key'] == compKey)
          .firstOrNull;
      final w = (c?['sections'] as List?)
          ?.cast<Map<String, dynamic>>()
          .map((s) => (s['weight'] as num?)?.toDouble() ?? 0)
          .toList();
      return w != null && w.length == fallback.length ? w : fallback;
    }

    final days = <Map<String, dynamic>>[];
    for (var i = 0; i < 7; i++) {
      final date = start.add(Duration(days: i));
      final ev = events
          .where((e) =>
              (e['type'] == 'competencia' || e['type'] == 'descanso') &&
              !date.isBefore(_day(DateTime.parse(e['startDate'] as String))) &&
              !date.isAfter(_day(DateTime.parse(e['endDate'] as String))))
          .firstOrNull;
      final blocked = ev != null;
      final pct = blocked ? 0.0 : customDayPct(i, dayPct[i]);
      final total = (weekVpm * pct).round();
      final keys = _planCatalog.keys.toList();
      final cw = [for (var k = 0; k < keys.length; k++) customCompPct(i, keys[k], compPct[k])];
      final split = _split(total, cw);
      final own = i.isEven;
      days.add({
        'day': _planDays[i].$1,
        'label': _planDays[i].$2,
        'date': _iso(date),
        'percent': pct,
        'duration': pct >= 0.8 ? 150 : (pct > 0 ? 120 : 0),
        'ownDiagonal': own,
        'blocked': blocked,
        'note': ev?['name'],
        'components': [
          for (var k = 0; k < keys.length; k++)
            () {
              final (name, secs) = _planCatalog[keys[k]]!;
              final weights = customWeights(keys[k], [for (final s in secs) s.$3]);
              final twoByOne = keys[k] == '2x1';
              final parts = twoByOne
                  ? _split(split[k] ~/ 2, weights).map((n) => n * 2).toList()
                  : _split(split[k], weights);
              return {
                'key': keys[k],
                'name': name,
                'percent': cw[k],
                'sections': [
                  for (var s = 0; s < secs.length; s++)
                    {
                      'code': secs[s].$1,
                      'name': secs[s].$2,
                      'throws': parts[s],
                      'weight': weights[s],
                      'ownDiagonal': own,
                      'modality': 'individual',
                      'box': 3,
                      'ballColor': 'roja',
                      'distance': secs[s].$1 == 'LAR' ? 'larga' : null,
                      'rightHandPercent': null,
                    },
                ],
              };
            }(),
        ],
      });
    }

    final notes = <String>[
      if (micro['notes'] != null) micro['notes'] as String,
      if (weekInMeso == 1) 'Primera semana del mesociclo: el volumen se reduce un 10 %.',
      if (period?['type'] == 'competitivo') 'Periodo competitivo: menos volumen y más escenarios de juego.',
    ];

    return {
      'microcycleId': microId,
      'macrocycleId': macro['macrocycleId'],
      'macrocycleName': macro['name'],
      'athleteId': athleteId,
      'athleteName': macro['athleteName'],
      'context': {
        'weekNumber': week,
        'totalWeeks': micros.length,
        'startDate': micro['startDate'],
        'endDate': micro['endDate'],
        'microcycleType': micro['type'],
        'periodName': period?['name'],
        'periodType': period?['type'],
        'mesocycleName': meso?['name'],
        'mesocycleType': meso?['type'],
        'weekInMesocycle': weekInMeso,
        'mesocycleWeeks': meso?['weeks'] ?? 0,
        'hasPeakPerformance': micro['hasPeakPerformance'] == true,
        'focus': meso?['objective'],
        'notes': notes,
        'events': [
          for (final e in events)
            {'name': e['name'], 'type': e['type'], 'startDate': e['startDate'], 'endDate': e['endDate']},
        ],
      },
      'vpm': {
        'base': base,
        'baseIsSuggested': info['isSuggested'],
        'baseSource': info['source'],
        'stageFactor': stage,
        'stageLabel': period?['name'] ?? '',
        'progressionFactor': progression,
        'final': weekVpm,
        'isOverride': vpm != null,
      },
      'templateKey': key,
      'templateName': _planTemplateNames[key],
      'templateIsCustom': custom != null,
      'days': days,
      'existing': [
        for (final s in sessions.values.where((s) => s['microcycleId'] == microId))
          {
            'trainingSessionId': s['trainingSessionId'],
            'day': s['dayOfWeek'],
            'status': s['status'],
            'throws': s['maxThrows'],
          },
      ],
    };
  }

  String normalizeType(String? t) {
    final k = (t ?? '').toLowerCase();
    if (_planTemplates.containsKey(k)) return k;
    if (k.startsWith('transi')) return 'descarga';
    return 'ordinario';
  }

  /// Reparto exacto por el mayor resto.
  List<int> _split(int total, List<double> weights) {
    final out = List<int>.filled(weights.length, 0);
    final sum = weights.fold<double>(0, (a, b) => a + (b > 0 ? b : 0));
    if (total <= 0 || sum <= 0) return out;
    final raw = [for (final w in weights) w > 0 ? total * w / sum : 0.0];
    for (var i = 0; i < raw.length; i++) {
      out[i] = raw[i].floor();
    }
    var left = total - out.fold<int>(0, (a, b) => a + b);
    final order = [for (var i = 0; i < raw.length; i++) i]
      ..sort((a, b) => (raw[b] - raw[b].floor()).compareTo(raw[a] - raw[a].floor()));
    for (final i in order) {
      if (left-- <= 0) break;
      out[i]++;
    }
    return out;
  }

  Object saveMicroPlan(String microId, Map<String, dynamic> body) {
    final found = _findMicro(microId);
    if (found == null) {
      return _Status(404, {'success': false, 'message': 'No se encontró el microciclo.', 'data': null});
    }
    final (_, micro) = found;
    final replace = body['replaceExisting'] == true;
    final vpm = (body['vpm'] as num?)?.toInt() ?? 300;
    final start = _day(DateTime.parse(micro['startDate'] as String));
    var created = 0, replaced = 0;
    final skipped = <String>[];
    for (final d in (body['days'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final day = d['day']?.toString() ?? '';
      final idx = _planDays.indexWhere((x) => x.$1 == day);
      final label = idx < 0 ? day : _planDays[idx].$2;
      final existing = sessions.values
          .where((s) => s['microcycleId'] == microId && s['dayOfWeek'] == day)
          .toList();
      if (existing.isNotEmpty) {
        final started = existing.any((s) => s['status'] != 'Programada');
        if (started) {
          skipped.add('$label: la sesión ya empezó o terminó');
          continue;
        }
        if (!replace) {
          skipped.add('$label: ya tiene una sesión programada');
          continue;
        }
        for (final s in existing) {
          sessions.remove(s['trainingSessionId']);
          replaced++;
        }
      }
      final date = start.add(Duration(days: idx < 0 ? 0 : idx));
      final st = date.add(const Duration(hours: 15));
      final duration = (d['duration'] as num?)?.toInt() ?? 120;
      final id = '${5000 + ++_seq}';
      var k = 0;
      final comps = (d['components'] as List? ?? const []).cast<Map<String, dynamic>>();
      final throws = comps.fold<int>(
          0,
          (n, c) => n +
              (c['sections'] as List? ?? const [])
                  .cast<Map<String, dynamic>>()
                  .fold<int>(0, (m, s) => m + ((s['throws'] as num?)?.toInt() ?? 0)));
      sessions[id] = {
        'trainingSessionId': id,
        'microcycleId': microId,
        'dayOfWeek': day,
        'duration': duration,
        'status': 'Programada',
        'startTime': _iso(st),
        'endTime': _iso(st.add(Duration(minutes: duration))),
        'photoEvidence1': null,
        'photoEvidence2': null,
        'photoEvidence3': null,
        'photoEvidence4': null,
        'throwPercentage': _r1((d['percent'] as num? ?? 0) * 100),
        'totalThrowsBase': vpm,
        'maxThrows': throws,
        'createdAt': _iso(_now),
        'updatedAt': _iso(_now),
        'parts': [
          for (final (pi, c) in comps.indexed)
            {
              'sessionPartId': '$id-p$pi',
              'name': c['name'],
              'order': pi + 1,
              'createdAt': _iso(_now),
              'sections': [
                for (final s in (c['sections'] as List? ?? const []).cast<Map<String, dynamic>>())
                  if (((s['throws'] as num?) ?? 0) > 0)
                    {
                      'sessionSectionId': '$id-s${k++}',
                      'sessionPartId': '$id-p$pi',
                      'name': '${s['code']} · ${s['name']}',
                      'numberOfThrows': s['throws'],
                      'status': 'Programada',
                      'isOwnDiagonal': s['ownDiagonal'] == true,
                      'modality': s['modality'],
                      'box': s['box'],
                      'ballColor': s['ballColor'],
                      'distance': s['distance'],
                      'rightHandPercent': s['rightHandPercent'],
                      'startTime': null,
                      'endTime': null,
                      'observation': null,
                      'createdAt': _iso(_now),
                      'updatedAt': null,
                    },
              ],
            },
        ],
      };
      created++;
    }
    return {'created': created, 'replaced': replaced, 'skipped': skipped};
  }

  // ════════════════════════════════════════════════════════════════════
  // EFECTIVIDAD POR EJERCICIO
  // ════════════════════════════════════════════════════════════════════
  String? _athleteOfPart(String partId) {
    for (final s in sessions.values) {
      final parts = (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>();
      if (!parts.any((p) => p['sessionPartId'] == partId)) continue;
      final found = _findMicro(s['microcycleId'] as String? ?? '');
      return found?.$1['athleteId'] as String?;
    }
    return null;
  }

  Map<String, dynamic> effectiveness(String aid) {
    int byDate(Map<String, dynamic> x, Map<String, dynamic> y) =>
        (y['evaluationDate'] as String).compareTo(x['evaluationDate'] as String);
    final str = strength.where((e) => effOf(e, aid) != null).toList()..sort(byDate);
    final dir = direction.where((e) => dirEffOf(e, aid) != null).toList()..sort(byDate);
    final sar = saremas.where((e) => sarTotalOf(e, aid) != null).toList()..sort(byDate);

    Map<String, dynamic>? strengthArea() {
      if (str.isEmpty) return null;
      final st = athleteStats(str.first, aid);
      return {
        'name': 'Control de fuerza',
        'percent': effOf(str.first, aid),
        'change': str.length > 1 ? _r1(effOf(str.first, aid)! - effOf(str[1], aid)!) : null,
        'short': st['shortEffectivenessPercentage'],
        'medium': st['mediumEffectivenessPercentage'],
        'long': st['longEffectivenessPercentage'],
        'lastDate': str.first['evaluationDate'],
        'evaluations': str.length,
      };
    }

    Map<String, dynamic>? directionArea() {
      if (dir.isEmpty) return null;
      final st = directionStats(dir.first, aid);
      return {
        'name': 'Control de dirección',
        'percent': dirEffOf(dir.first, aid),
        'change': dir.length > 1 ? _r1(dirEffOf(dir.first, aid)! - dirEffOf(dir[1], aid)!) : null,
        'short': st['shortEffectivenessPercentage'],
        'medium': st['mediumEffectivenessPercentage'],
        'long': st['longEffectivenessPercentage'],
        'lastDate': dir.first['evaluationDate'],
        'evaluations': dir.length,
      };
    }

    Map<String, dynamic>? saremasArea() {
      if (sar.isEmpty) return null;
      double pct(Map<String, dynamic> e) => _r1(sarTotalOf(e, aid)! / 140 * 100);
      return {
        'name': 'SAREMAS+',
        'percent': pct(sar.first),
        'change': sar.length > 1 ? _r1(pct(sar.first) - pct(sar[1])) : null,
        'lastDate': sar.first['evaluationDate'],
        'evaluations': sar.length,
      };
    }

    final sArea = strengthArea();
    final dArea = directionArea();
    final pArea = saremasArea();

    (double, int)? gesturePct(Map<String, dynamic> ev, List<String> gestures) {
      final ts = (sarThrows[ev['saremasEvalId']]?[aid] ?? const [])
          .where((t) => gestures.contains(t['technicalComponent']))
          .toList();
      if (ts.isEmpty) return null;
      final pts = ts.fold<int>(0, (s, t) => s + (t['scoreObtained'] as int));
      return (_r1(pts / (ts.length * 5) * 100), ts.length);
    }

    final codes = <Map<String, dynamic>>[];
    for (final e in _planCatalog.entries) {
      for (final (code, name, _) in e.value.$2) {
        final base = {'componentKey': e.key, 'code': code, 'name': name};
        Map<String, dynamic> noData(String note) => {...base, 'percent': null, 'source': '', 'note': note};
        switch ((e.key, code)) {
          case ('propulsion', 'FUE'):
            codes.add(sArea == null
                ? noData('Aún no tiene controles de fuerza.')
                : {
                    ...base,
                    'percent': sArea['percent'],
                    'source': 'Control de fuerza · ${str.first['description']}',
                    'short': sArea['short'],
                    'medium': sArea['medium'],
                    'long': sArea['long'],
                    'change': sArea['change'],
                    'lastDate': sArea['lastDate'],
                    'items': [
                      for (final ev in str.take(3))
                        {'name': ev['description'], 'percent': effOf(ev, aid), 'throws': throwsOf(ev, aid).length},
                    ],
                  });
          case ('propulsion', 'DIR'):
            codes.add(dArea == null
                ? noData('Aún no tiene controles de dirección.')
                : {
                    ...base,
                    'percent': dArea['percent'],
                    'source': 'Control de dirección · ${dir.first['description']}',
                    'short': dArea['short'],
                    'medium': dArea['medium'],
                    'long': dArea['long'],
                    'change': dArea['change'],
                    'lastDate': dArea['lastDate'],
                    'items': [
                      for (final ev in dir.take(3)) {'name': ev['description'], 'percent': dirEffOf(ev, aid), 'throws': 36},
                    ],
                  });
          case ('propulsion', 'LAR'):
            final longs = [sArea?['long'], dArea?['long']].whereType<num>().toList();
            codes.add(longs.isEmpty
                ? noData('Aún no tiene controles de fuerza ni de dirección.')
                : {
                    ...base,
                    'percent': _r1(longs.reduce((a, b) => a + b) / longs.length),
                    'source': 'Distancia larga en los controles de fuerza y dirección',
                    'long': _r1(longs.reduce((a, b) => a + b) / longs.length),
                    'lastDate': sArea?['lastDate'] ?? dArea?['lastDate'],
                    'items': [
                      if (sArea != null) {'name': 'Fuerza · larga', 'percent': sArea['long'], 'throws': 12},
                      if (dArea != null) {'name': 'Dirección · larga', 'percent': dArea['long'], 'throws': 12},
                    ],
                  });
          case ('saremas', _):
            final gestures = _planSaremasGestures[code] ?? const <String>[];
            final cur = sar.isEmpty ? null : gesturePct(sar.first, gestures);
            final prev = sar.length > 1 ? gesturePct(sar[1], gestures) : null;
            codes.add(cur == null
                ? noData('Aún no tiene evaluaciones SAREMAS+.')
                : {
                    ...base,
                    'percent': cur.$1,
                    'source': 'SAREMAS+ · ${sar.first['description']}',
                    'change': prev == null ? null : _r1(cur.$1 - prev.$1),
                    'lastDate': sar.first['evaluationDate'],
                    'items': [
                      for (final g in gestures)
                        if (gesturePct(sar.first, [g]) case final r?)
                          {'name': g, 'percent': r.$1, 'throws': r.$2},
                    ],
                  });
          default:
            codes.add(noData(
                'Este ejercicio aún no se mide en las evaluaciones (fuerza, dirección o SAREMAS+). '
                'Registra observaciones en las sesiones para seguir su evolución.'));
        }
      }
    }

    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'strength': sArea,
      'direction': dArea,
      'saremas': pArea,
      'codes': codes,
    };
  }
}

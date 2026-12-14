// MODO DEMO — modo entrenamiento del atleta (/v1/me/training), sus
// evaluaciones (/v1/me/evaluations) y la distribución por tipo de
// mesociclo del entrenador (/v1/me/mesocycle-distributions). No se versiona.
part of 'mock_api.dart';

const _mesoTypes = <String, String>{
  'introductorio': 'Introductorio',
  'desarrollador': 'Desarrollador',
  'estabilizador': 'Estabilizador',
  'precompetitivo': 'Pre-competitivo',
  'competitivo': 'Competitivo',
  'recuperacion': 'Recuperación',
};

const _mesoSuggested = <String, List<double>>{
  'introductorio': [0.25, 0.15, 0.25, 0.10, 0.15, 0.10],
  'desarrollador': [0.20, 0.20, 0.25, 0.15, 0.10, 0.10],
  'estabilizador': [0.15, 0.15, 0.30, 0.20, 0.10, 0.10],
  'precompetitivo': [0.10, 0.15, 0.25, 0.25, 0.10, 0.15],
  'competitivo': [0.05, 0.10, 0.25, 0.30, 0.10, 0.20],
  'recuperacion': [0.30, 0.10, 0.15, 0.10, 0.20, 0.15],
};

const _distKeys = ['fisicaGeneral', 'fisicaEspecial', 'tecnica', 'tactica', 'teorica', 'psicologica'];

extension _DemoTraining on _DemoStore {
  Map<String, _Handler> trainingRoutes() => {
        'GET /v1/me/training/streak': (req, body, m) => trainingStreak(_me),
        'GET /v1/me/home-summary': (req, body, m) => athleteHomeSummary(_me),
        'GET /v1/teams/([^/]+)/overview': (req, body, m) => teamOverview(m.group(1)!, req.url),
        'GET /v1/teams/([^/]+)/strength-throws': (req, body, m) => <Object>[],
        'GET /v1/teams/([^/]+)/wellness/history': (req, body, m) => teamWellnessHistory(m.group(1)!, req.url),
        'GET /v1/feed/users/([^/]+)/about': (req, body, m) => {'userId': m.group(1), 'isMe': m.group(1) == _me, 'intro': null, 'achievements': <Object>[], 'experience': <Object>[]},
        'GET /v1/feed/me/about': (req, body, m) => {'userId': _me, 'isMe': true, 'intro': null, 'achievements': <Object>[], 'experience': <Object>[]},
        'GET /v1/feed/me/about/athletes': (req, body, m) => <Object>[],
        'GET /v1/coach/training/sessions/([^/]+)/schedule-options': (req, body, m) =>
            scheduleOptions(m.group(1)!) ?? _wNotFound('No se encontró la sesión.'),
        'POST /v1/coach/training/sessions/([^/]+)/copy': (req, body, m) =>
            copySession(m.group(1)!, body) ?? _wNotFound('No se encontró la sesión.'),
        'POST /v1/coach/training/sessions/([^/]+)/move': (req, body, m) =>
            moveSession(m.group(1)!, body) ?? _wNotFound('No se encontró la sesión.'),
        'GET /v1/exercise-bank/blocks': (req, body, m) => bankBlocks,
        'POST /v1/exercise-bank/blocks': (req, body, m) {
          final b = {...?body, 'id': _newId('b10cb10c')};
          bankBlocks.add(b);
          return b;
        },
        'PUT /v1/exercise-bank/blocks/([^/]+)': (req, body, m) {
          final i = bankBlocks.indexWhere((b) => b['id'] == m.group(1));
          if (i >= 0) bankBlocks[i] = {...bankBlocks[i], ...?body, 'id': m.group(1)};
          return i >= 0 ? bankBlocks[i] : null;
        },
        'DELETE /v1/exercise-bank/blocks/([^/]+)': (req, body, m) {
          bankBlocks.removeWhere((b) => b['id'] == m.group(1));
          return true;
        },
        'PUT /v1/exercise-bank/([^/]+)/block': (req, body, m) => true,
        'GET /v1/me/training/sessions/([^/]+)': (req, body, m) =>
            _player(m.group(1)!) ?? _wNotFound('No se encontró la sesión.'),
        'POST /v1/me/training/sessions/([^/]+)/start': (req, body, m) {
          final s = sessions[m.group(1)];
          if (s == null) return _wNotFound('No se encontró la sesión.');
          if (s['status'] == 'Programada') {
            s['status'] = 'EnProceso';
            trainingStarted[m.group(1)!] = DateTime.now();
          }
          return _player(m.group(1)!);
        },
        'PUT /v1/me/training/sections/([^/]+)': (req, body, m) {
          final done = body?['done'];
          if (done == null) {
            sectionStatus.remove(m.group(1)!);
          } else {
            sectionStatus[m.group(1)!] = done == true ? 'terminada' : 'no_realizada';
          }
          return true;
        },
        'POST /v1/me/training/sessions/([^/]+)/finish': (req, body, m) {
          final id = m.group(1)!;
          final s = sessions[id];
          if (s == null) return _wNotFound('No se encontró la sesión.');
          final secs = _sectionsOf(s);
          var done = 0, skipped = 0, thrDone = 0, thrPlanned = 0;
          for (final sec in secs) {
            final n = (sec['numberOfThrows'] as num?)?.toInt() ?? 0;
            thrPlanned += n;
            final st = sectionStatus[sec['sessionSectionId']];
            if (st == 'terminada') {
              done++;
              thrDone += n;
            } else {
              skipped++;
            }
          }
          final started = trainingStarted[id] ?? DateTime.now().subtract(const Duration(minutes: 45));
          final seconds = DateTime.now().difference(started).inSeconds;
          trainingSeconds[id] = seconds;
          s['status'] = 'Finalizada';
          final xp = 50 + thrDone ~/ 4;
          trainingXpBonus[_me] = (trainingXpBonus[_me] ?? 0) + xp;
          return {
            'durationSeconds': seconds,
            'sectionsDone': done,
            'sectionsSkipped': skipped,
            'throwsDone': thrDone,
            'throwsPlanned': thrPlanned,
            'xpEarned': xp,
            'streak': trainingStreak(_me),
          };
        },
        'GET /v1/me/evaluations': (req, body, m) => myEvaluations(_me),
        'GET /v1/me/mesocycle-distributions': (req, body, m) => _mesoList(),
        'PUT /v1/me/mesocycle-distributions': (req, body, m) {
          for (final it in (body?['items'] as List? ?? const []).cast<Map<String, dynamic>>()) {
            final t = it['mesocycleType']?.toString() ?? '';
            if (it['distribution'] is Map) {
              mesoCustom[t] = Map<String, dynamic>.from(it['distribution'] as Map);
            }
          }
          return _mesoList();
        },
        'DELETE /v1/me/mesocycle-distributions/([^/]+)': (req, body, m) {
          if (m.group(1) == 'all') {
            mesoCustom.clear();
          } else {
            mesoCustom.remove(m.group(1));
          }
          return _mesoList();
        },
        'POST /v1/me/mesocycle-distributions/apply/([^/]+)': (req, body, m) {
          final x = macrocycles.where((x) => x['macrocycleId'] == m.group(1)).firstOrNull;
          if (x == null) return _wNotFound('No se encontró el macrociclo.');
          var n = 0;
          final mesos = (x['mesocycles'] as List? ?? const []).cast<Map<String, dynamic>>();
          for (final u in (x['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
            final meso = mesos.where((e) => e['name'] == u['mesocycleName']).firstOrNull;
            final dist = mesoCustom[meso?['type']];
            if (dist != null) {
              u['trainingDistribution'] = {...dist};
              n++;
            }
          }
          return {'weeksUpdated': n};
        },
      };

  // ── Distribución por mesociclo ───────────────────────────────────────
  List<Map<String, dynamic>> _mesoList() => [
        for (final e in _mesoTypes.entries)
          {
            'mesocycleType': e.key,
            'label': e.value,
            'isCustom': mesoCustom.containsKey(e.key),
            'distribution': mesoCustom[e.key] ??
                {for (var i = 0; i < _distKeys.length; i++) _distKeys[i]: _mesoSuggested[e.key]![i]},
          },
      ];

  // ── Modo entrenamiento ───────────────────────────────────────────────
  List<Map<String, dynamic>> _sectionsOf(Map<String, dynamic> s) => [
        for (final p in (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>())
          ...(p['sections'] as List? ?? const []).cast<Map<String, dynamic>>(),
      ];

  bool _isDone(Object? status) => status == 'Finalizada' || status == 'Terminada';

  String _apiStatus(Object? status) => switch (status) {
        'EnProceso' => 'en_proceso',
        'Finalizada' => 'finalizada',
        'Terminada' => 'terminada',
        'Cancelada' => 'cancelada',
        _ => 'programada',
      };

  /// Sesiones del atleta (con su macrociclo y microciclo), por fecha.
  List<(Map<String, dynamic>, Map<String, dynamic>, Map<String, dynamic>)> _mySessions(String aid) {
    final out = <(Map<String, dynamic>, Map<String, dynamic>, Map<String, dynamic>)>[];
    for (final x in macrocycles.where((x) => x['athleteId'] == aid)) {
      for (final u in (x['microcycles'] as List).cast<Map<String, dynamic>>()) {
        for (final s in sessions.values.where((s) => s['microcycleId'] == u['microcycleId'])) {
          out.add((s, x, u));
        }
      }
    }
    out.sort((a, b) => (a.$1['startTime'] as String? ?? '').compareTo(b.$1['startTime'] as String? ?? ''));
    return out;
  }

  String _sectionState(Map<String, dynamic> session, Map<String, dynamic> sec) =>
      sectionStatus[sec['sessionSectionId']] ?? (_isDone(session['status']) ? 'terminada' : 'pendiente');

  Map<String, dynamic> _card((Map<String, dynamic>, Map<String, dynamic>, Map<String, dynamic>) t) {
    final (s, x, u) = t;
    final secs = _sectionsOf(s);
    final done = _isDone(s['status']);
    return {
      'trainingSessionId': s['trainingSessionId'],
      'date': s['startTime'],
      'dayOfWeek': s['dayOfWeek'],
      'status': _apiStatus(s['status']),
      'macrocycleName': x['name'],
      'microcycleNumber': u['number'],
      'microcycleType': u['type'],
      'duration': s['duration'],
      'throws': s['maxThrows'],
      'sections': secs.length,
      'sectionsDone': secs.where((sec) => _sectionState(s, sec) == 'terminada').length,
      'durationSeconds': done ? (trainingSeconds[s['trainingSessionId']] ?? ((s['duration'] as num? ?? 120) * 55).round()) : null,
    };
  }

  Map<String, dynamic> trainingStreak(String aid) {
    final all = _mySessions(aid);
    final today = _day(_now);
    DateTime dateOf(Map<String, dynamic> s) => _day(DateTime.parse(s['startTime'] as String));
    final past = all.where((t) => dateOf(t.$1).isBefore(today) || _isDone(t.$1['status'])).toList();
    // Racha: sesiones pasadas terminadas seguidas, desde la más reciente.
    var streak = 0, best = 0, run = 0;
    for (final t in past) {
      run = _isDone(t.$1['status']) ? run + 1 : 0;
      best = max(best, run);
    }
    for (final t in past.reversed) {
      if (!_isDone(t.$1['status'])) break;
      streak++;
    }
    final doneAll = all.where((t) => _isDone(t.$1['status'])).toList();
    final minutes = doneAll.fold<int>(0, (n, t) => n + ((t.$1['duration'] as num?)?.toInt() ?? 0));
    final throws = doneAll.fold<int>(0, (n, t) => n + ((t.$1['maxThrows'] as num?)?.toInt() ?? 0));
    final xp = doneAll.length * 50 + throws ~/ 4 + (trainingXpBonus[aid] ?? 0);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final week = <Map<String, dynamic>>[];
    var weekScheduled = 0, weekCompleted = 0;
    for (var i = 0; i < 7; i++) {
      final d = weekStart.add(Duration(days: i));
      final s = all.where((t) => dateOf(t.$1) == d).map((t) => t.$1).firstOrNull;
      String state;
      if (s == null) {
        state = 'rest';
      } else {
        weekScheduled++;
        if (_isDone(s['status'])) {
          weekCompleted++;
          state = 'done';
        } else if (s['status'] == 'EnProceso') {
          state = 'in_progress';
        } else {
          state = d.isBefore(today) ? 'missed' : 'pending';
        }
      }
      week.add({'date': _iso(d), 'state': state, 'isToday': d == today});
    }
    final current = all
            .where((t) => t.$1['status'] == 'EnProceso')
            .firstOrNull ??
        all.where((t) => dateOf(t.$1) == today && !_isDone(t.$1['status'])).firstOrNull;
    final upcoming = all
        .where((t) => t.$1['status'] == 'Programada' && dateOf(t.$1).isAfter(today))
        .take(3)
        .map(_card)
        .toList();
    final recent = doneAll.reversed.take(3).map(_card).toList();
    final atRisk = current != null && current.$1['status'] != 'EnProceso';
    return {
      'currentStreak': streak,
      'bestStreak': max(best, streak),
      'totalCompleted': doneAll.length,
      'totalMinutes': minutes,
      'totalThrows': throws,
      'xp': xp,
      'level': xp ~/ 500 + 1,
      'levelXp': xp % 500,
      'levelGoal': 500,
      'weekScheduled': weekScheduled,
      'weekCompleted': weekCompleted,
      'week': week,
      'current': current == null ? null : _card(current),
      'upcoming': upcoming,
      'recent': recent,
      'streakAtRisk': atRisk,
      'message': all.isEmpty
          ? 'Cuando tu entrenador programe sesiones, aparecerán aquí.'
          : atRisk
              ? '¡Hoy tienes sesión! Complétala para mantener tu racha de $streak.'
              : streak > 0
                  ? '¡Llevas $streak sesiones seguidas! Sigue así.'
                  : 'Completa tu próxima sesión para empezar una racha.',
    };
  }

  Map<String, dynamic>? _player(String id) {
    final t = _mySessions(_me).where((t) => t.$1['trainingSessionId'] == id).firstOrNull ??
        () {
          final s = sessions[id];
          if (s == null) return null;
          for (final x in macrocycles) {
            for (final u in (x['microcycles'] as List).cast<Map<String, dynamic>>()) {
              if (u['microcycleId'] == s['microcycleId']) return (s, x, u);
            }
          }
          return null;
        }();
    if (t == null) return null;
    final (s, x, u) = t;
    final started = trainingStarted[id];
    return {
      'trainingSessionId': id,
      'date': s['startTime'],
      'dayOfWeek': s['dayOfWeek'],
      'macrocycleName': x['name'],
      'microcycleNumber': u['number'],
      'microcycleType': u['type'],
      'status': _apiStatus(s['status']),
      'plannedDuration': s['duration'],
      'elapsedSeconds': started == null
          ? (trainingSeconds[id] ?? 0)
          : DateTime.now().difference(started).inSeconds,
      'totalThrows': s['maxThrows'],
      'parts': [
        for (final p in (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>())
          {
            'name': p['name'],
            'sections': [
              for (final sec in (p['sections'] as List? ?? const []).cast<Map<String, dynamic>>())
                {
                  'sessionSectionId': sec['sessionSectionId'],
                  'name': sec['name'],
                  'throws': sec['numberOfThrows'],
                  'ownDiagonal': sec['isOwnDiagonal'] == true,
                  'observation': sec['observation'],
                  'modality': sec['modality'] ?? 'individual',
                  'box': sec['box'] ?? 3,
                  'ballColor': sec['ballColor'] ?? 'roja',
                  'distance': sec['distance'],
                  'rightHandPercent': sec['rightHandPercent'],
                  'status': _sectionState(s, sec),
                },
            ],
          },
      ],
    };
  }

  // ── Mis evaluaciones (atleta) ────────────────────────────────────────
  Map<String, dynamic> myEvaluations(String aid) {
    final str = strength.where((e) => effOf(e, aid) != null).toList();
    final dir = direction.where((e) => dirEffOf(e, aid) != null).toList();
    final sar = saremas.where((e) => sarTotalOf(e, aid) != null).toList();
    final comps = <String, List<int>>{};
    for (final e in sar) {
      for (final t in sarThrows[e['saremasEvalId']]?[aid] ?? const <Map<String, dynamic>>[]) {
        comps.putIfAbsent(t['technicalComponent'] as String, () => []).add(t['scoreObtained'] as int);
      }
    }
    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'strength': [
        for (final e in str)
          () {
            final st = athleteStats(e, aid);
            return {
              'evaluationId': e['id'],
              'evaluationDate': e['evaluationDate'],
              'description': e['description'],
              'coachName': nameOf(e['coachId'] as String),
              'effectiveness': st['effectivenessPercentage'],
              'accuracy': st['accuracyPercentage'],
              'effectiveThrows': st['effectiveThrow'],
              'failedThrows': st['failedThrow'],
              'shortEffectiveness': st['shortEffectivenessPercentage'],
              'mediumEffectiveness': st['mediumEffectivenessPercentage'],
              'longEffectiveness': st['longEffectivenessPercentage'],
              'shortAccuracy': st['shortAccuracyPercentage'],
              'mediumAccuracy': st['mediumAccuracyPercentage'],
              'longAccuracy': st['longAccuracyPercentage'],
            };
          }(),
      ],
      'direction': [
        for (final e in dir)
          () {
            final st = directionStats(e, aid);
            return {
              'evaluationId': e['assessDirectionId'],
              'evaluationDate': e['evaluationDate'],
              'description': e['description'],
              'coachName': e['coachName'],
              'effectiveness': st['effectivenessPercentage'],
              'accuracy': st['accuracyPercentage'],
              'effectiveThrows': st['effectiveThrow'],
              'failedThrows': st['failedThrow'],
              'shortEffectiveness': st['shortEffectivenessPercentage'],
              'mediumEffectiveness': st['mediumEffectivenessPercentage'],
              'longEffectiveness': st['longEffectivenessPercentage'],
              'deviatedLeftPercentage': st['deviatedLeftPercentage'],
              'deviatedRightPercentage': st['deviatedRightPercentage'],
            };
          }(),
      ],
      'saremas': [
        for (final e in sar)
          {
            'evaluationId': e['saremasEvalId'],
            'evaluationDate': e['evaluationDate'],
            'description': e['description'],
            'coachName': e['coachName'],
            'totalScore': sarTotalOf(e, aid),
            'throws': 28,
            'averageScore': _r2(sarTotalOf(e, aid)! / 28),
            'maxScore': 140,
          },
      ],
      'saremasComponents': [
        for (final c in comps.entries)
          {
            'component': c.key,
            'average': _r2(c.value.reduce((a, b) => a + b) / c.value.length),
            'throws': c.value.length,
          },
      ],
    };
  }
}

/// Inicio del atleta (`GET /v1/me/home-summary`) y historial de bienestar del
/// equipo (`GET /v1/teams/{id}/wellness/history`) armados con los datos del demo.
extension _DemoHome on _DemoStore {
  String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> athleteHomeSummary(String aid) {
    final all = _mySessions(aid);
    final today = _day(_now);
    DateTime dateOf(Map<String, dynamic> s) => _day(DateTime.parse(s['startTime'] as String));
    Map<String, dynamic> home((Map<String, dynamic>, Map<String, dynamic>, Map<String, dynamic>) t) {
      final c = _card(t);
      final st = DateTime.parse(t.$1['startTime'] as String);
      return {
        ...c,
        'parts': c['sections'],
        'scheduledTime': '${st.hour.toString().padLeft(2, '0')}:${st.minute.toString().padLeft(2, '0')}',
        'status': '${t.$1['status']}'.toLowerCase() == 'terminada' ? 'terminada' : '${t.$1['status']}'.toLowerCase(),
      };
    }

    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final week = <Map<String, dynamic>>[];
    var weekLoad = 0;
    for (var i = 0; i < 7; i++) {
      final d = weekStart.add(Duration(days: i));
      final ss = all.where((t) => dateOf(t.$1) == d).toList();
      final done = ss.where((t) => _isDone(t.$1['status'])).length;
      weekLoad += ss.where((t) => _isDone(t.$1['status'])).fold<int>(0, (n, t) => n + ((t.$1['maxThrows'] as num?)?.toInt() ?? 0));
      week.add({
        'date': _ymd(d),
        'status': ss.isEmpty
            ? 'rest'
            : done == ss.length
                ? 'done'
                : done > 0
                    ? 'partial'
                    : (d.isBefore(today) ? 'missed' : 'pending'),
        'sessions': ss.length,
        'done': done,
      });
    }
    final monthStart = DateTime(today.year, today.month);
    final month = all.where((t) => !dateOf(t.$1).isBefore(monthStart) && !dateOf(t.$1).isAfter(today)).toList();
    final monthDone = month.where((t) => _isDone(t.$1['status'])).length;

    final recs = wellness.where((w) => w['athleteId'] == aid).toList()
      ..sort((a, b) => (a['assessmentDate'] as String).compareTo(b['assessmentDate'] as String));
    final last = recs.length > 14 ? recs.sublist(recs.length - 14) : recs;
    final avg = last.isEmpty ? null : last.map((w) => (w['averageScore'] as num).toDouble()).reduce((a, b) => a + b) / last.length;


    Map<String, dynamic>? next;
    for (final x in macrocycles.where((x) => x['athleteId'] == aid)) {
      for (final e in (x['events'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final s = _day(DateTime.parse(e['startDate'] as String));
        if (s.isBefore(today)) continue;
        if (next == null || s.isBefore(DateTime.parse(next['startDate'] as String))) {
          next = {...e, 'startDate': _ymd(s), 'daysLeft': s.difference(today).inDays};
        }
      }
    }
    return {
      'today': _ymd(today),
      'todaySessions': all.where((t) => dateOf(t.$1) == today).map(home).toList(),
      'week': week,
      'weekLoad': weekLoad,
      'weekRpe': 6.4,
      'weekPlannedRpe': 7.0,
      'monthCompliance': month.isEmpty ? null : (monthDone * 100 / month.length).roundToDouble(),
      'monthDone': monthDone,
      'monthDue': month.length,
      'wellnessAverage': avg == null ? null : (avg * 10).round() / 10,
      'wellness': [
        for (final w in last)
          {
            'date': (w['assessmentDate'] as String).substring(0, 10),
            'score': w['averageScore'],
            'level': w['readinessLevel'],
            'sleep': w['sleep'],
            'fatigue': w['fatigue'],
            'musclePain': w['musclePain'],
            'stress': w['stress'],
            'mood': w['mood'],
          },
      ],
      'tests': [
        for (final e in _athleteSeries(aid).entries)
          {
            'key': e.key,
            'label': const {'fuerza': 'Fuerza', 'direccion': 'Dirección', 'saremas': 'SAREMAS+'}[e.key],
            'last': e.value.isEmpty ? null : e.value.last.$2,
            'previous': e.value.length < 2 ? null : e.value[e.value.length - 2].$2,
            'lastDate': e.value.isEmpty ? null : _ymd(e.value.last.$1),
            'points': [for (final p in e.value) {'date': _ymd(p.$1), 'value': p.$2}],
          },
      ],
      'nextEvent': next,
    };
  }

  String? _teamOf(String aid) {
    for (final e in members.entries) {
      if (e.value.contains(aid)) return e.key;
    }
    return null;
  }

  /// Resultados del atleta por prueba (fuerza, dirección, SAREMAS+), del más viejo al más nuevo.
  Map<String, List<(DateTime, double)>> _athleteSeries(String aid) {
    final team = _teamOf(aid);
    final out = <String, List<(DateTime, double)>>{'fuerza': [], 'direccion': [], 'saremas': []};
    if (team == null) return out;
    DateTime d(Map<String, dynamic> e) => DateTime.parse(e['evaluationDate'] as String);
    for (final e in strengthForTeam(team)) {
      if (effOf(e, aid) case final v?) out['fuerza']!.add((d(e), v));
    }
    for (final e in direction.where((e) => e['teamId'] == team)) {
      if (dirEffOf(e, aid) case final v?) out['direccion']!.add((d(e), v));
    }
    for (final e in saremas.where((e) => e['teamId'] == team)) {
      if (sarTotalOf(e, aid) case final v?) out['saremas']!.add((d(e), _r1(v / 140 * 100)));
    }
    for (final l in out.values) {
      l.sort((a, b) => a.$1.compareTo(b.$1));
    }
    return out;
  }

  /// Estadísticas › Resumen (`GET /v1/teams/{id}/overview`).
  Object teamOverview(String teamId, Uri url) {
    if (teamById(teamId) == null) {
      return _Status(404, {'success': false, 'message': 'No se encontró el equipo.', 'data': null});
    }
    final today = _day(_now);
    final qFrom = DateTime.tryParse(url.queryParameters['from'] ?? '');
    final qTo = DateTime.tryParse(url.queryParameters['to'] ?? '');
    final days = qFrom != null && qTo != null
        ? qTo.difference(qFrom).inDays + 1
        : (int.tryParse(url.queryParameters['days'] ?? '') ?? 90);
    final to = qTo ?? today;
    final from = qFrom ?? to.subtract(Duration(days: days - 1));
    bool inRange(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
    final ids = members[teamId] ?? const <String>[];
    double? avg(Iterable<double?> v) {
      final l = v.whereType<double>().toList();
      return l.isEmpty ? null : _r1(l.reduce((a, b) => a + b) / l.length);
    }

    final rows = <Map<String, dynamic>>[];
    final alerts = <Map<String, dynamic>>[];
    final improved = <Map<String, dynamic>>[];
    final recent = <Map<String, dynamic>>[];
    var done = 0, missed = 0, minutes = 0, throws = 0;
    for (final id in ids) {
      final ss = _mySessions(id).where((t) => inRange(_day(DateTime.parse(t.$1['startTime'] as String)))).toList();
      final past = ss.where((t) => !_day(DateTime.parse(t.$1['startTime'] as String)).isAfter(today)).toList();
      final dn = past.where((t) => _isDone(t.$1['status'])).toList();
      done += dn.length;
      missed += past.length - dn.length;
      minutes += dn.fold<int>(0, (n, t) => n + ((t.$1['duration'] as num?)?.toInt() ?? 0));
      throws += dn.fold<int>(0, (n, t) => n + ((t.$1['maxThrows'] as num?)?.toInt() ?? 0));
      final w7 = wellness.where((w) =>
          w['athleteId'] == id && today.difference(DateTime.parse((w['assessmentDate'] as String).substring(0, 10))).inDays < 7);
      final red7 = w7.where((w) => w['readinessLevel'] == 'Red').length;
      final ser = _athleteSeries(id);
      double? lastOf(String k) => ser[k]!.isEmpty ? null : ser[k]!.last.$2;
      double? deltaOf(String k) => ser[k]!.length < 2 ? null : _r1(ser[k]!.last.$2 - ser[k]![ser[k]!.length - 2].$2);
      final lastEval = [for (final l in ser.values) if (l.isNotEmpty) l.last.$1]..sort();
      rows.add({
        'athleteId': id,
        'name': nameOf(id),
        'compliance': past.isEmpty ? null : _r1(dn.length * 100 / past.length),
        'acwr': 1.05,
        'wellness7': avg(w7.map((w) => (w['averageScore'] as num).toDouble())),
        'strength': lastOf('fuerza'),
        'direction': lastOf('direccion'),
        'saremas': lastOf('saremas'),
        'sessionsDone': dn.length,
        'sessionsDue': past.length,
        'wellnessRed7': red7,
        'lastEvaluation': lastEval.isEmpty ? null : _ymd(lastEval.last),
      });
      if (red7 >= 2) {
        alerts.add({'level': 'red', 'athleteId': id, 'athleteName': nameOf(id), 'message': 'En riesgo $red7 de los últimos 7 días.'});
      }
      improved.add({'athleteId': id, 'name': nameOf(id), 'strength': deltaOf('fuerza'), 'direction': deltaOf('direccion'), 'saremas': deltaOf('saremas')});
      for (final e in ser.entries) {
        for (final p in e.value.where((p) => inRange(_day(p.$1)))) {
          recent.add({'date': _ymd(p.$1), 'athleteId': id, 'athleteName': nameOf(id), 'test': e.key, 'value': p.$2});
        }
      }
    }
    recent.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));

    // Semanas del rango.
    final buckets = <Map<String, dynamic>>[];
    var ws = from.subtract(Duration(days: from.weekday - 1));
    while (!ws.isAfter(to)) {
      final we = ws.add(const Duration(days: 7));
      var bd = 0, bm = 0, bt = 0;
      for (final id in ids) {
        for (final t in _mySessions(id)) {
          final d = _day(DateTime.parse(t.$1['startTime'] as String));
          if (d.isBefore(ws) || !d.isBefore(we) || d.isAfter(today)) continue;
          if (_isDone(t.$1['status'])) {
            bd++;
            bt += (t.$1['maxThrows'] as num?)?.toInt() ?? 0;
          } else {
            bm++;
          }
        }
      }
      final ww = wellness.where((w) {
        final d = DateTime.parse((w['assessmentDate'] as String).substring(0, 10));
        return ids.contains(w['athleteId']) && !d.isBefore(ws) && d.isBefore(we);
      }).toList();
      int lv(String l) => ww.where((w) => w['readinessLevel'] == l).length;
      buckets.add({
        'start': _ymd(ws),
        'label': '${ws.day}/${ws.month}',
        'sessionsDone': bd,
        'sessionsMissed': bm,
        'wellnessGreen': lv('Green'),
        'wellnessYellow': lv('Yellow'),
        'wellnessRed': lv('Red'),
        'loadPerAthlete': ids.isEmpty ? null : _r1(bt * 6.5 / ids.length),
        'wellnessResponse': ids.isEmpty ? null : _r1(ww.length * 100 / (ids.length * 7)),
        'rpePlanned': 7.0,
        'rpeReported': 6.4,
        'trainingHits': null,
      });
      ws = we;
    }

    // Meses con evaluaciones.
    const mes = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    final months = <Map<String, dynamic>>[];
    for (var m = DateTime(from.year, from.month); !m.isAfter(to); m = DateTime(m.year, m.month + 1)) {
      final vals = <String, List<double>>{'fuerza': [], 'direccion': [], 'saremas': []};
      for (final id in ids) {
        for (final e in _athleteSeries(id).entries) {
          for (final p in e.value) {
            if (p.$1.year == m.year && p.$1.month == m.month) vals[e.key]!.add(p.$2);
          }
        }
      }
      months.add({
        'label': '${mes[m.month - 1]} ${m.year % 100}',
        'strength': avg(vals['fuerza']!),
        'direction': avg(vals['direccion']!),
        'saremas': avg(vals['saremas']!),
        'strengthCount': vals['fuerza']!.length,
        'directionCount': vals['direccion']!.length,
        'saremasCount': vals['saremas']!.length,
      });
    }
    final active = rows.where((r) => (r['sessionsDone'] as int) > 0).length;
    final wAll = wellness.where((w) =>
        ids.contains(w['athleteId']) && inRange(DateTime.parse((w['assessmentDate'] as String).substring(0, 10))));
    return {
      'days': days,
      'bucketUnit': 'semana',
      'kpis': {
        'athletes': ids.length,
        'activeAthletes': active,
        'sessionsDone': done,
        'sessionsMissed': missed,
        'compliance': done + missed == 0 ? null : _r1(done * 100 / (done + missed)),
        'compliancePrevious': null,
        'hours': _r1(minutes / 60),
        'weeklyLoad': buckets.isEmpty ? null : _r1(throws * 6.5 / buckets.length / (ids.isEmpty ? 1 : ids.length)),
        'wellness': avg(wAll.map((w) => (w['averageScore'] as num).toDouble())),
        'wellnessResponse': ids.isEmpty ? null : _r1(wAll.length * 100 / (ids.length * days)),
        'strength': avg(rows.map((r) => r['strength'] as double?)),
        'direction': avg(rows.map((r) => r['direction'] as double?)),
        'saremas': avg(rows.map((r) => r['saremas'] as double?)),
      },
      'alerts': alerts,
      'athletes': rows,
      'buckets': buckets,
      'months': months,
      'improved': improved,
      'recent': recent.take(10).toList(),
    };
  }

  Map<String, dynamic> teamWellnessHistory(String teamId, Uri url) {
    final days = int.tryParse(url.queryParameters['days'] ?? '') ?? 30;
    final to = DateTime.tryParse(url.queryParameters['to'] ?? '') ?? _day(_now);
    final from = to.subtract(Duration(days: days - 1));
    final ids = members[teamId] ?? const <String>[];
    return {
      'from': _ymd(from),
      'to': _ymd(to),
      'athletes': [for (final id in ids) {'athleteId': id, 'athleteName': nameOf(id)}],
      'records': [
        for (final w in wellness)
          if (ids.contains(w['athleteId']))
            if (() {
              final d = DateTime.parse((w['assessmentDate'] as String).substring(0, 10));
              return !d.isBefore(from) && !d.isAfter(to);
            }())
              {
                'date': (w['assessmentDate'] as String).substring(0, 10),
                'athleteId': w['athleteId'],
                'averageScore': w['averageScore'],
                'readinessLevel': w['readinessLevel'],
                'sleep': w['sleep'],
                'fatigue': w['fatigue'],
                'musclePain': w['musclePain'],
                'stress': w['stress'],
                'mood': w['mood'],
              },
      ],
    };
  }
}

/// Copiar y mover sesiones del entrenador (tablero de la semana).
extension _DemoSchedule on _DemoStore {
  static const _dows = ['Lunes', 'Martes', 'Miercoles', 'Jueves', 'Viernes', 'Sabado', 'Domingo'];

  DateTime _d0(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Macrociclo y microciclo de una sesión.
  (Map<String, dynamic>, Map<String, dynamic>)? _microOf(String microId) {
    for (final mc in macrocycles) {
      for (final mi in (mc['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        if (mi['microcycleId'] == microId) return (mc, mi);
      }
    }
    return null;
  }

  /// Microciclo del atleta que cubre la fecha.
  Map<String, dynamic>? _microAt(String athleteId, DateTime day) {
    for (final mc in macrocycles.where((mc) => mc['athleteId'] == athleteId)) {
      for (final mi in (mc['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final a = _d0(DateTime.parse(mi['startDate'] as String));
        final b = _d0(DateTime.parse(mi['endDate'] as String));
        if (!day.isBefore(a) && !day.isAfter(b)) return mi;
      }
    }
    return null;
  }

  (DateTime, DateTime)? _rangeOf(String athleteId, DateTime today) {
    DateTime? to;
    for (final mc in macrocycles.where((mc) => mc['athleteId'] == athleteId)) {
      for (final mi in (mc['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final b = _d0(DateTime.parse(mi['endDate'] as String));
        if (to == null || b.isAfter(to)) to = b;
      }
    }
    return to == null || to.isBefore(today) ? null : (today, to);
  }

  Map<String, dynamic>? scheduleOptions(String id) {
    final s = sessions[id];
    if (s == null) return null;
    final owner = _microOf(s['microcycleId'] as String);
    final aid = owner?.$1['athleteId'] as String? ?? '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final team = members.values.firstWhere((l) => l.contains(aid), orElse: () => [aid]);
    final st = DateTime.parse(s['startTime'] as String);
    return {
      'trainingSessionId': id,
      'date': _SessionDay.of(st),
      'scheduledTime': '${st.hour.toString().padLeft(2, '0')}:${st.minute.toString().padLeft(2, '0')}',
      'athleteId': aid,
      'athleteName': owner?.$1['athleteName'] ?? 'Atleta',
      'canMove': s['status'] == 'Programada',
      'today': _SessionDay.of(today),
      'athletes': [
        for (final x in team)
          if (_rangeOf(x, today) case final r?)
            {'athleteId': x, 'name': nameOf(x), 'from': _SessionDay.of(r.$1), 'to': _SessionDay.of(r.$2)},
      ],
    };
  }

  DateTime _at(Map<String, dynamic>? body, DateTime fallback) {
    final d = DateTime.parse('${body?['date']}');
    final t = '${body?['scheduledTime'] ?? ''}'.split(':');
    final h = t.length == 2 ? int.tryParse(t[0]) : null;
    final mi = t.length == 2 ? int.tryParse(t[1]) : null;
    return DateTime(d.year, d.month, d.day, h ?? fallback.hour, mi ?? fallback.minute);
  }

  void _place(Map<String, dynamic> s, String microId, DateTime st) {
    final dur = (s['duration'] as num?)?.toInt() ?? 120;
    s
      ..['microcycleId'] = microId
      ..['dayOfWeek'] = _dows[st.weekday - 1]
      ..['startTime'] = st.toIso8601String()
      ..['endTime'] = st.add(Duration(minutes: dur)).toIso8601String();
  }

  Map<String, dynamic>? copySession(String id, Map<String, dynamic>? body) {
    final s = sessions[id];
    if (s == null) return null;
    final owner = _microOf(s['microcycleId'] as String);
    final st = _at(body, DateTime.parse(s['startTime'] as String));
    final ids = [for (final x in (body?['athleteIds'] as List? ?? const [])) '$x'];
    final targets = ids.isEmpty ? [owner?.$1['athleteId'] as String? ?? ''] : ids;
    final created = <String>[];
    final skipped = <String>[];
    for (final aid in targets) {
      final micro = _microAt(aid, _d0(st));
      if (micro == null) {
        skipped.add(nameOf(aid));
        continue;
      }
      final nid = _newId('c0de0000');
      final copy = jsonDecode(jsonEncode(s)) as Map<String, dynamic>;
      copy['trainingSessionId'] = nid;
      copy['status'] = 'Programada';
      for (final (pi, p) in (copy['parts'] as List? ?? const []).cast<Map<String, dynamic>>().indexed) {
        final pid = '$nid-p$pi';
        p['sessionPartId'] = pid;
        p['trainingSessionId'] = nid;
        for (final (si, sec) in (p['sections'] as List? ?? const []).cast<Map<String, dynamic>>().indexed) {
          sec['sessionSectionId'] = '$pid-s$si';
          sec['sessionPartId'] = pid;
          sec['status'] = 'Programada';
        }
      }
      _place(copy, micro['microcycleId'] as String, st);
      sessions[nid] = copy;
      created.add(nid);
    }
    return {'created': created, 'skipped': skipped};
  }

  Map<String, dynamic>? moveSession(String id, Map<String, dynamic>? body) {
    final s = sessions[id];
    if (s == null) return null;
    final owner = _microOf(s['microcycleId'] as String);
    final st = _at(body, DateTime.parse(s['startTime'] as String));
    final micro = _microAt(owner?.$1['athleteId'] as String? ?? '', _d0(st));
    _place(s, (micro?['microcycleId'] ?? s['microcycleId']) as String, st);
    return {'trainingSessionId': id};
  }
}

class _SessionDay {
  static String of(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

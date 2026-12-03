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

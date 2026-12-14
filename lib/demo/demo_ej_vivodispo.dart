// MODO DEMO — datos de ejemplo (VivoDispo): entrenamientos en vivo y
// calibración de la intensidad, disponibilidad del atleta, chat del macro
// compartido e intentos de los cuestionarios teóricos. No se versiona.
//
// Solo el entrenador con datos (coach@demo.com) y sus atletas ven ejemplos;
// los usuarios nuevos siguen viendo las pantallas vacías.
part of 'mock_api.dart';

// ── En vivo ─────────────────────────────────────────────────────────
bool _ejLiveSeeded = false;

/// Sesión de ejemplo → atleta (las sesiones reales lo sacan del macrociclo).
final _ejLiveAthlete = <String, String>{};

/// Sesiones de ejemplo que se agregan al tablero (además de las reales de hoy).
final _ejLiveExtra = <String>[];

/// Sesiones cuyo avance simula el demo → porcentaje base de aciertos.
final _ejLiveCtl = <String, double>{};

/// Sesiones en curso que se quedaron quietas (alerta "sin actividad").
final _ejLiveStalled = <String>{};

final _ejHits = <String, int>{};
final _ejCoachHits = <String, int>{};

/// Bloque → (RPE, calidad 1-5) que reportó el atleta al terminarlo.
final _ejPartAthlete = <String, (int, int)>{};

/// Bloque → calificación del entrenador.
final _ejPartCoach = <String, Map<String, dynamic>>{};
final _ejPlannedRpe = <String, int?>{};
final _ejFatigue = <String, int>{};
final _ejLastAct = <String, DateTime>{};
final _ejEnded = <String, DateTime>{};

/// Sesión terminada → (RPE de la sesión, satisfacción 1-5, comentario).
final _ejFinal = <String, (int, int, String?)>{};

/// Sesiones a las que el entrenador les quitó la hora.
final _ejNoTime = <String>{};

// ── Disponibilidad ──────────────────────────────────────────────────
final _ejAvail = <String, Map<String, dynamic>>{};

// ── Chat del macro compartido ───────────────────────────────────────
final _ejComments = <String, List<Map<String, dynamic>>>{};
const _ejCoachJorge = '11111111-1111-1111-1111-0000000000c1';
const _ejCoachMarta = '11111111-1111-1111-1111-0000000000c2';

// ── Cuestionarios teóricos ──────────────────────────────────────────
bool _ejQuizSeeded = false;
const _ejQuizId = 'ej-quiz-reglamento-1';
final _ejAttempts = <String, List<Map<String, dynamic>>>{};

extension _DemoEjVivoDispo on _DemoStore {
  static const _ejDows = ['Lunes', 'Martes', 'Miercoles', 'Jueves', 'Viernes', 'Sabado', 'Domingo'];

  bool get _ejMain => _me == demoCoach.id;

  int _ejH(String s) => s.codeUnits.fold(17, (a, c) => (a * 31 + c) & 0x3fffffff);

  String _ejHm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  DateTime? _ejDt(Object? v) => v == null ? null : DateTime.tryParse(v.toString());

  Map<String, dynamic> _ejNotFound(String msg) => {'success': false, 'message': msg};

  Map<String, _Handler> ejVivoDispoRoutes() => {
        // ── En vivo ──────────────────────────────────────────────────
        'GET /v1/coach/live-trainings': (req, body, m) {
          if (!_ejMain) return <Object>[];
          _ejLiveSeed();
          _ejTick();
          final out = [for (final id in _ejBoardIds()) _ejSummary(id)];
          // Posición de cada sesión entre las del atleta hoy.
          for (final s in out) {
            final same = out.where((x) => x['athleteId'] == s['athleteId']).toList();
            s['dayIndex'] = same.indexOf(s) + 1;
            s['dayCount'] = same.length;
          }
          return out;
        },
        'GET /v1/coach/live-trainings/([^/]+)': (req, body, m) {
          final id = m.group(1)!;
          if (_ejMain) {
            _ejLiveSeed();
            _ejTick();
          }
          if (sessions[id] == null) return _Status(404, _ejNotFound('No se encontró la sesión.'));
          return _ejSummary(id, detail: true);
        },
        'PUT /v1/coach/live-trainings/parts/([^/]+)/rating': (req, body, m) {
          final found = _ejFindPart(m.group(1)!);
          if (found == null) return _Status(404, _ejNotFound('No se encontró el bloque.'));
          final (s, p) = found;
          final pid = '${p['sessionPartId']}';
          final note = body?['note']?.toString().trim();
          if (body?['rpe'] == null && body?['score'] == null && (note == null || note.isEmpty)) {
            _ejPartCoach.remove(pid);
          } else {
            _ejPartCoach[pid] = {
              'coachRpe': (body?['rpe'] as num?)?.toInt(),
              'coachScore': (body?['score'] as num?)?.toInt(),
              'coachNote': note == null || note.isEmpty ? null : note,
              'coachRatedAt': _iso(_now),
            };
          }
          return _ejPartJson(s, p, _ejCurrentId(s));
        },
        'PUT /v1/coach/live-trainings/sections/([^/]+)/hits': (req, body, m) {
          final id = m.group(1)!;
          final hits = (body?['hits'] as num?)?.toInt();
          if (hits == null) {
            _ejCoachHits.remove(id);
          } else {
            _ejCoachHits[id] = hits;
          }
          _ejLastAct[_ejSessionOfSection(id) ?? ''] = _now;
          return true;
        },
        'PUT /v1/coach/sessions/([^/]+)/time': (req, body, m) {
          final id = m.group(1)!;
          final s = sessions[id];
          if (s == null) return _Status(404, _ejNotFound('No se encontró la sesión.'));
          final t = body?['time']?.toString();
          final parts = (t ?? '').split(':');
          if (t == null || parts.length < 2) {
            _ejNoTime.add(id);
          } else {
            _ejNoTime.remove(id);
            final d = _ejDt(s['startTime']) ?? _now;
            final st = DateTime(d.year, d.month, d.day, int.tryParse(parts[0]) ?? 15, int.tryParse(parts[1]) ?? 0);
            final dur = (s['duration'] as num?)?.toInt() ?? 90;
            s['startTime'] = _iso(st);
            s['endTime'] = _iso(st.add(Duration(minutes: dur)));
          }
          return {'trainingSessionId': id, 'time': t};
        },
        'PUT /v1/coach/sessions/([^/]+)/planned-rpe': (req, body, m) {
          final rpe = (body?['rpe'] as num?)?.toInt();
          _ejPlannedRpe[m.group(1)!] = rpe;
          return {'rpe': rpe};
        },
        'GET /v1/coach/teams/([^/]+)/intensity-calibration': (req, body, m) {
          final team = teamById(m.group(1)!);
          final (from, to) = _ejRange(req, 180);
          final ids = _ejMain && team != null && team['coachId'] == demoCoach.id
              ? (members[m.group(1)!] ?? const <String>[])
              : const <String>[];
          final pts = _ejCalPoints(ids, from, to);
          return {
            ..._ejCalib('team', '${team?['nameTeam'] ?? 'Equipo'}', from, to, pts),
            'athletes': [
              for (final id in ids)
                if (pts.any((p) => p['athleteId'] == id))
                  {
                    'athleteId': id,
                    'name': nameOf(id),
                    'image': null,
                    ..._ejCalStats(pts.where((p) => p['athleteId'] == id).toList()),
                  },
            ],
          };
        },
        'GET /v1/coach/athletes/([^/]+)/intensity-calibration': (req, body, m) {
          final id = m.group(1)!;
          final (from, to) = _ejRange(req, 180);
          final pts = _ejMain ? _ejCalPoints([id], from, to) : <Map<String, dynamic>>[];
          return {..._ejCalib('athlete', nameOf(id), from, to, pts), 'athletes': <Object>[]};
        },
        'GET /v1/coach/athletes/([^/]+)/rating-comparison': (req, body, m) =>
            _ejComparison(m.group(1)!, req),

        // ── Disponibilidad ───────────────────────────────────────────
        'GET /v1/me/availability': (req, body, m) => _ejAvailJson(_me),
        'PUT /v1/me/availability': (req, body, m) {
          final days = [
            for (final d in (body?['days'] as List? ?? const []).whereType<Map<String, dynamic>>())
              {
                'dayOfWeek': (d['dayOfWeek'] as num?)?.toInt() ?? 1,
                'available': d['available'] == true,
                'morning': d['morning'] == true,
                'afternoon': d['afternoon'] == true,
                'evening': d['evening'] == true,
                'maxSessions': (d['maxSessions'] as num?)?.toInt() ?? 1,
              }
          ];
          final notes = body?['notes']?.toString().trim();
          _ejAvail[_me] = {
            'isSet': true,
            'days': days,
            'notes': notes == null || notes.isEmpty ? null : notes,
            'updatedAt': _now.toUtc().toIso8601String(),
          };
          return _ejAvailJson(_me);
        },
        'GET /v1/coach/athletes/([^/]+)/availability': (req, body, m) => _ejAvailJson(m.group(1)!),
        'GET /v1/coach/microcycles/([^/]+)/availability': (req, body, m) {
          final found = _findMicro(m.group(1)!);
          if (found == null) {
            return {
              'athleteName': 'El atleta',
              'availability': {'athleteId': '', 'isSet': false, 'days': <Object>[]},
              'sessions': <Object>[],
            };
          }
          final (x, u) = found;
          final aid = '${x['athleteId']}';
          final exclude = _q(req, 'excludeSessionId');
          return {
            'athleteName': nameOf(aid),
            'availability': _ejAvailJson(aid),
            'sessions': [
              for (final s in sessions.values.where((s) => s['microcycleId'] == u['microcycleId']))
                if (s['trainingSessionId'] != exclude && s['status'] != 'Cancelada')
                  if (_ejDt(s['startTime']) case final d?)
                    {
                      'trainingSessionId': s['trainingSessionId'],
                      'dayOfWeek': d.weekday,
                      'time': _ejNoTime.contains(s['trainingSessionId']) ? null : _ejHm(d),
                    },
            ],
          };
        },

        // ── Macro compartido: chat entre los entrenadores del atleta ─
        'GET /v1/macrocycles/([^/]+)/collab': (req, body, m) => _ejCollab(m.group(1)!),
        'GET /v1/macrocycles/([^/]+)/comments': (req, body, m) {
          final after = _ejDt(_q(req, 'after'));
          final list = _ejCommentsOf(m.group(1)!);
          return {
            'items': [
              for (final c in list)
                if (after == null || DateTime.parse(c['createdAt'] as String).isAfter(after))
                  {...c, 'mine': c['authorId'] == _me},
            ],
            'serverTime': _now.toUtc().toIso8601String(),
            'requestsStamp': null,
          };
        },
        'POST /v1/macrocycles/([^/]+)/comments': (req, body, m) {
          final text = body?['text']?.toString().trim() ?? '';
          if (text.isEmpty) return _Status(400, _ejNotFound('Escribe un mensaje.'));
          final c = {
            'commentId': _newId('c0c0c0c0'),
            'changeRequestId': body?['changeRequestId'],
            'authorId': _me,
            'authorName': _wName(_me),
            'authorLevel': _me == demoCoach.id ? 'liga' : 'club',
            'authorVerified': false,
            'text': text,
            'createdAt': _now.toUtc().toIso8601String(),
          };
          _ejCommentsOf(m.group(1)!).add(c);
          return {...c, 'mine': true};
        },

        // ── Cuestionarios teóricos: respuestas de los atletas ─────────
        'GET /v1/quizzes': (req, body, m) {
          if (_ejMain) _ejSeedQuiz();
          final prev = _ejPrevQuizList(req, body, m);
          if (prev is! List) return prev;
          return [
            for (final q in prev.whereType<Map<String, dynamic>>())
              if (_ejMain || q['quizId'] != _ejQuizId) _ejQuizSummary(q),
          ];
        },
        'GET /v1/quizzes/([^/]+)/attempts': (req, body, m) {
          final quiz = _demoQuizzes.where((q) => q['quizId'] == m.group(1)).firstOrNull;
          final list = quiz == null ? (_ejAttempts[m.group(1)] ?? const []) : _ejAttemptsFor(quiz);
          return [
            for (final a in list) {...a, 'answers': <Object>[]},
          ];
        },
        'GET /v1/quiz-attempts/([^/]+)': (req, body, m) =>
            _ejAttemptById(m.group(1)!) ?? _Status(404, _ejNotFound('No se encontró el intento.')),
        'PUT /v1/quiz-attempts/([^/]+)/grade': (req, body, m) {
          final a = _ejAttemptById(m.group(1)!);
          if (a == null) return _Status(404, _ejNotFound('No se encontró el intento.'));
          for (final g in (body?['grades'] as List? ?? const []).whereType<Map<String, dynamic>>()) {
            for (final ans in (a['answers'] as List).cast<Map<String, dynamic>>()) {
              if (ans['itemId'] != g['itemId']) continue;
              final max = (ans['maxPoints'] as num).toDouble();
              ans['points'] = ((g['points'] as num?)?.toDouble() ?? 0).clamp(0, max);
              ans['feedback'] = g['feedback'];
              ans['correct'] = (ans['points'] as num) >= max;
            }
          }
          _ejRecalc(a);
          return a;
        },
      };

  // ════════════════════════════════════════════════════════════════════
  // EN VIVO
  // ════════════════════════════════════════════════════════════════════

  String? _ejAthleteOf(Map<String, dynamic> s) =>
      _ejLiveAthlete['${s['trainingSessionId']}'] ?? _findMicro('${s['microcycleId']}')?.$1['athleteId'] as String?;

  /// Sesiones reales de hoy en los macrociclos de la entrenadora demo.
  List<String> _ejTodayReal() {
    final today = _day(_now);
    final out = <String>[];
    for (final x in macrocycles.where((x) => x['coachId'] == demoCoach.id)) {
      for (final u in (x['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        for (final s in sessions.values.where((s) => s['microcycleId'] == u['microcycleId'])) {
          final d = _ejDt(s['startTime']);
          if (d != null && _day(d) == today && s['status'] != 'Cancelada') out.add('${s['trainingSessionId']}');
        }
      }
    }
    return out;
  }

  /// Arma el tablero de hoy una sola vez: 2 en curso (una avanza sola y otra
  /// está quieta), 1-2 sin iniciar y 2 terminadas.
  void _ejLiveSeed() {
    if (_ejLiveSeeded) return;
    _ejLiveSeeded = true;
    final now = _now;
    final today = _day(now);
    final real = _ejTodayReal();
    String? realOf(_DemoAthlete a) => real.where((id) => _ejAthleteOf(sessions[id]!) == a.id).firstOrNull;

    // Valentina entrena ahora (su sesión de hoy si la tiene).
    final vale = athletes[1];
    final vStart = now.subtract(const Duration(minutes: 34));
    final vReal = realOf(vale);
    if (vReal == null || sessions[vReal]!['status'] == 'Programada') {
      final id = vReal ?? _ejNewSession(vale, vStart, 'Programada');
      _ejStartLive(id, vale, vStart, base: 0.74, planned: 6);
    }

    // Mateo empezó, pero no registra nada hace 17 min.
    final mateo = athletes[2];
    final mStart = now.subtract(const Duration(minutes: 52));
    final mId = _ejNewSession(mateo, mStart, 'Programada');
    _ejStartLive(mId, mateo, mStart, base: 0.58, planned: 5);
    _ejAdvance(mId, 3, now.subtract(const Duration(minutes: 17)));
    _ejLiveStalled.add(mId);

    // Andrés: su sesión real de hoy queda como está (sin iniciar hasta que él la empiece).
    final aReal = realOf(athletes[0]);
    if (aReal != null) _ejPlannedRpe.putIfAbsent(aReal, () => 5);

    // Camila: sin iniciar, más tarde.
    final at = DateTime(today.year, today.month, today.day, min(now.hour + 2, 21), now.minute < 30 ? 0 : 30);
    final cId = _ejNewSession(athletes[5], at, 'Programada');
    _ejPlannedRpe[cId] = 4;

    // Terminadas hace poco.
    final lStart = now.subtract(const Duration(hours: 3, minutes: 5));
    _ejFinishAt(_ejNewSession(athletes[3], lStart, 'Programada'), lStart,
        now.subtract(const Duration(hours: 1, minutes: 32)),
        base: 0.69, fatigue: 3, planned: 6, rpe: 7, sat: 4, skip: {3}, rated: 2,
        feedback: 'Me costó la diagonal contraria, pero los finales salieron muy bien.');
    final sStart = now.subtract(const Duration(hours: 2, minutes: 20));
    _ejFinishAt(_ejNewSession(athletes[4], sStart, 'Programada'), sStart,
        now.subtract(const Duration(minutes: 55)),
        base: 0.55, fatigue: 6, planned: 5, rpe: 8, sat: 2, skip: {1, 6}, rated: 0,
        feedback: 'Llegué cansado de la universidad; el bloque de fuerza se me hizo muy pesado.');
  }

  String _ejNewSession(_DemoAthlete a, DateTime start, String status) {
    final sid = 'ej-vivo-${_ejLiveExtra.length + 1}';
    final s = _buildSession(sid, 'ej-vivo-micro', 'Martes', _day(start), status, 10);
    s['dayOfWeek'] = _ejDows[start.weekday - 1];
    // Hora programada: el cuarto de hora en que empezó (o empezará).
    final at = DateTime(start.year, start.month, start.day, start.hour, start.minute - start.minute % 15);
    s['startTime'] = _iso(at);
    s['endTime'] = _iso(at.add(const Duration(minutes: 90)));
    s['duration'] = 90;
    sessions[sid] = s;
    _ejLiveAthlete[sid] = a.id;
    _ejLiveExtra.add(sid);
    return sid;
  }

  void _ejStartLive(String sid, _DemoAthlete a, DateTime started, {required double base, required int planned}) {
    final s = sessions[sid]!;
    s['status'] = 'EnProceso';
    trainingStarted[sid] = started;
    _ejLiveCtl[sid] = base;
    _ejFatigue[sid] = 2 + _ejH(sid) % 3;
    _ejPlannedRpe.putIfAbsent(sid, () => planned);
    _ejLastAct[sid] = started;
  }

  void _ejFinishAt(String sid, DateTime start, DateTime end,
      {required double base,
      required int fatigue,
      required int planned,
      required int rpe,
      required int sat,
      required Set<int> skip,
      required int rated,
      String? feedback}) {
    final s = sessions[sid]!;
    trainingStarted[sid] = start;
    _ejLiveCtl[sid] = base;
    _ejFatigue[sid] = fatigue;
    _ejPlannedRpe[sid] = planned;
    for (final (i, sec) in _sectionsOf(s).indexed) {
      final id = '${sec['sessionSectionId']}';
      if (sectionStatus.containsKey(id)) continue;
      if (skip.contains(i)) {
        sectionStatus[id] = 'no_realizada';
      } else {
        sectionStatus[id] = 'terminada';
        _ejSetHits(sid, sec, base);
      }
    }
    _ejPartsReported(s);
    s['status'] = 'Finalizada';
    trainingSeconds[sid] = end.difference(start).inSeconds;
    _ejEnded[sid] = end;
    _ejLastAct[sid] = end;
    _ejFinal[sid] = (rpe, sat, feedback);
    const notes = [
      'Buena rutina previa al lanzamiento; mantener el tiempo de apuntado.',
      'Le faltó precisión en la diagonal contraria, repetir el martes.',
    ];
    for (final (i, p) in (s['parts'] as List).cast<Map<String, dynamic>>().take(rated).indexed) {
      final pid = '${p['sessionPartId']}';
      final ath = _ejPartAthlete[pid];
      _ejPartCoach[pid] = {
        'coachRpe': ((ath?.$1 ?? 5) + (i.isEven ? -1 : 1)).clamp(0, 10),
        'coachScore': (ath?.$2 ?? 3).clamp(1, 5),
        'coachNote': notes[i % notes.length],
        'coachRatedAt': _iso(end.add(Duration(minutes: 5 + i))),
      };
    }
  }

  void _ejSetHits(String sid, Map<String, dynamic> sec, double base) {
    final id = '${sec['sessionSectionId']}';
    final n = (sec['numberOfThrows'] as num?)?.toInt() ?? 0;
    final p = base + ((_ejH(id) % 21) - 10) / 100;
    final hits = (n * p).round().clamp(0, n);
    _ejHits[id] = hits;
    if (_ejH('$id#') % 3 == 0) _ejCoachHits[id] = (hits - _ejH(id) % 2).clamp(0, n);
  }

  /// Bloques terminados: el atleta reporta su RPE y la calidad de ejecución.
  void _ejPartsReported(Map<String, dynamic> s) {
    for (final p in (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final ps = (p['sections'] as List? ?? const []).cast<Map<String, dynamic>>();
      final pid = '${p['sessionPartId']}';
      if (ps.isEmpty || _ejPartAthlete.containsKey(pid)) continue;
      if (ps.every((x) => _sectionState(s, x) != 'pendiente')) {
        _ejPartAthlete[pid] = (4 + _ejH(pid) % 4, 3 + _ejH('$pid*') % 3);
      }
    }
  }

  /// Registra las primeras [count] tandas de una sesión en curso.
  void _ejAdvance(String sid, int count, DateTime at) {
    final s = sessions[sid]!;
    final base = _ejLiveCtl[sid] ?? 0.65;
    var changed = false;
    for (final (i, sec) in _sectionsOf(s).take(count).indexed) {
      final id = '${sec['sessionSectionId']}';
      if (sectionStatus.containsKey(id)) continue;
      final skip = i == 3 && _ejH(sid).isOdd;
      sectionStatus[id] = skip ? 'no_realizada' : 'terminada';
      if (!skip) _ejSetHits(sid, sec, base);
      changed = true;
    }
    if (changed) _ejLastAct[sid] = at;
    _ejPartsReported(s);
  }

  /// Avance de las sesiones simuladas: una tanda cada ~9 min; a los 95 min termina.
  void _ejTick() {
    final now = _now;
    for (final sid in _ejLiveCtl.keys.toList()) {
      final s = sessions[sid];
      if (s == null || s['status'] != 'EnProceso' || _ejLiveStalled.contains(sid)) continue;
      final started = trainingStarted[sid] ?? now;
      final mins = now.difference(started).inMinutes;
      final total = _sectionsOf(s).length;
      if (mins >= 95) {
        _ejFinishAt(sid, started, now, base: _ejLiveCtl[sid]!, fatigue: _ejFatigue[sid] ?? 3,
            planned: _ejPlannedRpe[sid] ?? 6, rpe: 6, sat: 4, skip: const {}, rated: 0,
            feedback: 'Buena sesión, me sentí precisa en las diagonales.');
        continue;
      }
      final target = min(total - 1, 2 + mins ~/ 9);
      _ejAdvance(sid, target, now.subtract(Duration(minutes: mins % 9)));
    }
  }

  List<String> _ejBoardIds() {
    final ids = <String>{..._ejTodayReal(), ..._ejLiveExtra}.where(sessions.containsKey).toList();
    int rank(String id) => switch (_ejState(sessions[id]!)) { 'en_proceso' => 0, 'programada' => 1, _ => 2 };
    ids.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : '${sessions[a]!['startTime']}'.compareTo('${sessions[b]!['startTime']}');
    });
    return ids;
  }

  String _ejState(Map<String, dynamic> s) =>
      s['status'] == 'EnProceso' ? 'en_proceso' : (_isDone(s['status']) ? 'finalizada' : 'programada');

  String? _ejCurrentId(Map<String, dynamic> s) => s['status'] != 'EnProceso'
      ? null
      : _sectionsOf(s).where((x) => _sectionState(s, x) == 'pendiente').map((x) => '${x['sessionSectionId']}').firstOrNull;

  (Map<String, dynamic>, Map<String, dynamic>)? _ejFindPart(String partId) {
    for (final s in sessions.values) {
      for (final p in (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        if (p['sessionPartId'] == partId) return (s, p);
      }
    }
    return null;
  }

  String? _ejSessionOfSection(String sectionId) {
    for (final s in sessions.values) {
      if (_sectionsOf(s).any((x) => x['sessionSectionId'] == sectionId)) return '${s['trainingSessionId']}';
    }
    return null;
  }

  int _ejSum(Iterable<Map<String, dynamic>> xs, String k) => xs.fold(0, (a, x) => a + ((x[k] as num?)?.toInt() ?? 0));

  Map<String, dynamic> _ejSecJson(Map<String, dynamic> s, Map<String, dynamic> sec, String? currentId) {
    final id = '${sec['sessionSectionId']}';
    final st = _sectionState(s, sec);
    final n = (sec['numberOfThrows'] as num?)?.toInt() ?? 0;
    return {
      'sessionSectionId': id,
      'name': sec['name'],
      'throws': n,
      'status': st,
      'hits': st == 'terminada' ? _ejHits[id] : null,
      'coachHits': _ejCoachHits[id],
      'seconds': st == 'pendiente' ? 0 : n * 35 + _ejH(id) % 90,
      'current': id == currentId,
    };
  }

  Map<String, dynamic> _ejPartJson(Map<String, dynamic> s, Map<String, dynamic> p, String? currentId) {
    final secs = [
      for (final x in (p['sections'] as List? ?? const []).cast<Map<String, dynamic>>()) _ejSecJson(s, x, currentId)
    ];
    final pid = '${p['sessionPartId']}';
    final allDone = secs.isNotEmpty && secs.every((x) => x['status'] != 'pendiente');
    final started = secs.any((x) => x['status'] != 'pendiente' || x['current'] == true);
    final state = allDone ? 'terminado' : (started && s['status'] == 'EnProceso' ? 'en_curso' : 'pendiente');
    final done = secs.where((x) => x['status'] == 'terminada');
    final withHits = done.where((x) => x['hits'] != null);
    final withCoach = secs.where((x) => x['coachHits'] != null);
    final ath = _ejPartAthlete[pid];
    final c = _ejPartCoach[pid];
    return {
      'sessionPartId': pid,
      'name': p['name'],
      'order': p['order'],
      'isTheory': false,
      'state': state,
      'durationSeconds': _ejSum(secs, 'seconds'),
      'throwsPlanned': _ejSum(secs, 'throws'),
      'throwsDone': _ejSum(done, 'throws'),
      'hits': _ejSum(withHits, 'hits'),
      'hitsThrows': _ejSum(withHits, 'throws'),
      'coachHits': _ejSum(withCoach, 'coachHits'),
      'coachHitsThrows': _ejSum(withCoach, 'throws'),
      'sections': secs,
      'athleteRpe': ath?.$1,
      'athleteScore': ath?.$2,
      'photoUrl': null,
      'coachRpe': c?['coachRpe'],
      'coachScore': c?['coachScore'],
      'coachNote': c?['coachNote'],
      'coachRatedAt': c?['coachRatedAt'],
    };
  }

  Map<String, dynamic> _ejSummary(String sid, {bool detail = false}) {
    final s = sessions[sid]!;
    final now = _now;
    final aid = _ejAthleteOf(s) ?? '';
    final state = _ejState(s);
    final live = state == 'en_proceso';
    final currentId = _ejCurrentId(s);
    final parts = [
      for (final p in (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>()) _ejPartJson(s, p, currentId)
    ];
    final secs = [for (final p in parts) ...(p['sections'] as List).cast<Map<String, dynamic>>()];
    final done = secs.where((x) => x['status'] == 'terminada');
    final withHits = done.where((x) => x['hits'] != null);
    final withCoach = secs.where((x) => x['coachHits'] != null);
    final hits = _ejSum(withHits, 'hits');
    final hitsThrows = _ejSum(withHits, 'throws');
    final scheduled = _ejDt(s['startTime']);
    final started = state == 'programada' ? null : (trainingStarted[sid] ?? scheduled);
    final ended = state == 'finalizada'
        ? (_ejEnded[sid] ?? started?.add(Duration(seconds: trainingSeconds[sid] ?? 5400)))
        : null;
    final elapsed = started == null
        ? 0
        : (live ? now.difference(started).inSeconds : (trainingSeconds[sid] ?? ended!.difference(started).inSeconds));
    final last = _ejLastAct[sid] ?? started;
    final reported = parts.where((p) => p['athleteRpe'] != null).toList();
    final fin = _ejFinal[sid];
    final out = <String, dynamic>{
      'trainingSessionId': sid,
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'athleteImage': null,
      'teamId': _team1,
      'teamName': teamById(_team1)?['nameTeam'],
      'dayOfWeek': s['dayOfWeek'],
      'date': _iso(_day(scheduled ?? now)),
      'scheduledTime': _ejNoTime.contains(sid) || scheduled == null ? null : _ejHm(scheduled),
      'dayIndex': 1,
      'dayCount': 1,
      'state': state,
      'plannedMinutes': (s['duration'] as num?)?.toInt() ?? 90,
      'startTime': started == null ? null : _iso(started),
      'endTime': ended == null ? null : _iso(ended),
      'elapsedSeconds': elapsed,
      'lastActivityAt': last == null ? null : _iso(last),
      'serverTime': _iso(now),
      'idle': live && last != null && now.difference(last).inMinutes >= 15,
      'startFatigueRpe': _ejFatigue[sid],
      'plannedRpe': _ejPlannedRpe[sid],
      'sessionRpe': fin?.$1,
      'sectionsTotal': secs.length,
      'sectionsDone': done.length,
      'sectionsSkipped': secs.where((x) => x['status'] == 'no_realizada').length,
      'throwsPlanned': _ejSum(secs, 'throws'),
      'throwsDone': _ejSum(done, 'throws'),
      'hits': hits,
      'hitsThrows': hitsThrows,
      'effectiveness': hitsThrows == 0 ? null : _r1(hits / hitsThrows * 100),
      'coachHits': _ejSum(withCoach, 'coachHits'),
      'coachHitsThrows': _ejSum(withCoach, 'throws'),
      'startedByCoach': false,
      'partsTotal': parts.length,
      'partsDone': parts.where((p) => p['state'] == 'terminado').length,
      'partsRated': parts.where((p) => p['coachRpe'] != null || p['coachScore'] != null).length,
      'currentPart': currentId == null
          ? null
          : parts.where((p) => (p['sections'] as List).any((x) => (x as Map)['current'] == true)).firstOrNull?['name'],
      'currentSection': currentId == null ? null : secs.where((x) => x['current'] == true).firstOrNull?['name'],
      'lastPartRpe': reported.isEmpty ? null : reported.last['athleteRpe'],
    };
    if (!detail) return out;
    final found = _findMicro('${s['microcycleId']}');
    return {
      ...out,
      'macrocycleName': found?.$1['name'] ?? 'Preparación Nacional 2027 — ${nameOf(aid).split(' ').first}',
      'microcycleNumber': found?.$2['number'] ?? 10,
      'parts': parts,
      'photosCount': 0,
      'athleteRpe': fin?.$1,
      'athleteSatisfaction': fin?.$2,
      'athleteFeedback': fin?.$3,
    };
  }

  // ── Calibración de la intensidad y atleta vs. entrenador ───────────

  (DateTime, DateTime) _ejRange(http.BaseRequest req, int days) {
    final to = DateTime.tryParse(_q(req, 'to')) ?? _day(_now);
    final from = DateTime.tryParse(_q(req, 'from')) ?? to.subtract(Duration(days: days));
    return (from, to);
  }

  int _ejPlannedFor(String? type, String sid) {
    const base = {'choque': 7, 'ordinario': 5, 'recuperacion': 3, 'activacion': 6, 'competitivo': 8, 'transitorio': 3};
    return ((base[type] ?? 5) + _ejH(sid) % 3 - 1).clamp(1, 10);
  }

  /// Andrés comprime la escala (siente duras las suaves y suaves las duras);
  /// el resto está bastante calibrado.
  int _ejAthleteRpeFor(String aid, int planned, String sid) {
    final noise = _ejH('$sid-a') % 3 - 1;
    final v = aid == athletes[0].id ? (2.6 + 0.55 * planned).round() + noise : planned + noise;
    return v.clamp(0, 10);
  }

  List<Map<String, dynamic>> _ejCalPoints(List<String> athleteIds, DateTime from, DateTime to) {
    final out = <Map<String, dynamic>>[];
    final end = to.add(const Duration(days: 1));
    void add(Map<String, dynamic> s, String aid, String? type) {
      final d = _ejDt(s['startTime']);
      if (d == null || d.isBefore(from) || !d.isBefore(end) || !_isDone(s['status'])) return;
      final sid = '${s['trainingSessionId']}';
      final planned = _ejPlannedRpe[sid] ?? _ejPlannedFor(type, sid);
      final athlete = _ejFinal[sid]?.$1 ?? _ejAthleteRpeFor(aid, planned, sid);
      out.add({
        'trainingSessionId': sid,
        'date': _iso(d),
        'athleteId': aid,
        'athleteName': nameOf(aid),
        'planned': planned,
        'athlete': athlete,
        'blocksAvg': null,
      });
    }

    for (final x in macrocycles.where((x) => x['coachId'] == demoCoach.id && athleteIds.contains(x['athleteId']))) {
      for (final u in (x['microcycles'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        for (final s in sessions.values.where((s) => s['microcycleId'] == u['microcycleId'])) {
          add(s, '${x['athleteId']}', u['type']?.toString());
        }
      }
    }
    for (final sid in _ejLiveExtra) {
      final aid = _ejLiveAthlete[sid];
      if (aid != null && athleteIds.contains(aid) && sessions[sid] != null) add(sessions[sid]!, aid, 'ordinario');
    }
    out.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return out;
  }

  Map<String, dynamic> _ejCalStats(List<Map<String, dynamic>> pts) {
    final n = pts.length;
    if (n == 0) return {'pairs': 0, 'pattern': 'insuficiente'};
    final xs = [for (final p in pts) (p['planned'] as int).toDouble()];
    final ys = [for (final p in pts) (p['athlete'] as int).toDouble()];
    final mx = xs.reduce((a, b) => a + b) / n;
    final my = ys.reduce((a, b) => a + b) / n;
    var sxy = 0.0, sxx = 0.0, syy = 0.0, abs = 0.0, ok = 0;
    for (var i = 0; i < n; i++) {
      sxy += (xs[i] - mx) * (ys[i] - my);
      sxx += (xs[i] - mx) * (xs[i] - mx);
      syy += (ys[i] - my) * (ys[i] - my);
      abs += (ys[i] - xs[i]).abs();
      if ((ys[i] - xs[i]).abs() <= 1) ok++;
    }
    final slope = sxx == 0 ? null : sxy / sxx;
    final bias = my - mx;
    final mae = abs / n;
    final agreement = ok / n * 100;
    final pattern = n < 5
        ? 'insuficiente'
        : (slope != null && slope < 0.75 && agreement < 80)
            ? 'compresion'
            : bias >= 1
                ? 'subestima'
                : bias <= -1
                    ? 'sobreestima'
                    : (mae <= 1.1 ? 'calibrado' : 'variable');
    return {
      'pairs': n,
      'meanPlanned': _r1(mx),
      'meanAthlete': _r1(my),
      'bias': _r1(bias),
      'mae': _r1(mae),
      'agreement': _r1(agreement),
      'correlation': sxx == 0 || syy == 0 ? null : (sxy / sqrt(sxx * syy) * 100).round() / 100,
      'slope': slope == null ? null : (slope * 100).round() / 100,
      'intercept': slope == null ? null : (((my - slope * mx) * 100).round() / 100),
      'pattern': pattern,
    };
  }

  Map<String, dynamic> _ejCalib(String scope, String name, DateTime from, DateTime to, List<Map<String, dynamic>> pts) {
    final st = _ejCalStats(pts);
    String zoneOf(int v) => v <= 3 ? 'baja' : (v <= 6 ? 'media' : 'alta');
    double? avg(Iterable<int> v) => v.isEmpty ? null : _r1(v.reduce((a, b) => a + b) / v.length);
    final slope = (st['slope'] as num?)?.toDouble();
    final intercept = (st['intercept'] as num?)?.toDouble();
    return {
      'scope': scope,
      'name': name,
      'from': _iso(from),
      'to': _iso(to),
      ...st,
      'missingPlanned': 0,
      'zones': [
        for (final (z, label) in [('baja', 'Baja'), ('media', 'Media'), ('alta', 'Alta')])
          () {
            final zs = pts.where((p) => zoneOf(p['planned'] as int) == z).toList();
            final c = avg(zs.map((p) => p['planned'] as int));
            final a = avg(zs.map((p) => p['athlete'] as int));
            return {
              'zone': z,
              'label': label,
              'sessions': zs.length,
              'coachAvg': c,
              'athleteAvg': a,
              'gap': c == null || a == null ? null : _r1(a - c),
              'harderPct': zs.isEmpty
                  ? null
                  : _r1(zs.where((p) => (p['athlete'] as int) > (p['planned'] as int)).length / zs.length * 100),
              'easierPct': zs.isEmpty
                  ? null
                  : _r1(zs.where((p) => (p['athlete'] as int) < (p['planned'] as int)).length / zs.length * 100),
            };
          }(),
      ],
      'points': pts,
      'expected': [
        if (pts.length >= 5 && slope != null && intercept != null)
          for (var p = 0; p <= 10; p++) {'planned': p, 'athlete': _r1((intercept + slope * p).clamp(0, 10))},
      ],
    };
  }

  Map<String, dynamic> _ejComparison(String aid, http.BaseRequest req) {
    final (from, to) = _ejRange(req, 90);
    final pts = _ejMain ? _ejCalPoints([aid], from, to) : <Map<String, dynamic>>[];
    final rows = <(String, Map<String, dynamic>)>[]; // (componente, fila)
    final detail = <Map<String, dynamic>>[];
    for (final pt in pts) {
      final sid = pt['trainingSessionId'] as String;
      final s = sessions[sid];
      if (s == null) continue;
      final parts = <Map<String, dynamic>>[];
      for (final p in (s['parts'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final pid = '${p['sessionPartId']}';
        final h = _ejH(pid);
        final ath = _ejPartAthlete[pid] ?? (3 + h % 5, 2 + (h ~/ 7) % 4);
        final rated = _ejPartCoach[pid] ??
            (h % 10 < 7
                ? {
                    'coachRpe': (ath.$1 + (aid == athletes[0].id ? -1 : 0) + (h ~/ 3) % 3 - 1).clamp(0, 10),
                    'coachScore': (ath.$2 + (h ~/ 11) % 3 - 1).clamp(1, 5),
                    'coachNote': h % 9 == 0 ? 'Revisar la salida de la bola en la diagonal contraria.' : null,
                  }
                : null);
        final row = {
          'sessionPartId': pid,
          'name': p['name'],
          'athleteRpe': ath.$1,
          'athleteScore': ath.$2,
          'coachRpe': rated?['coachRpe'],
          'coachScore': rated?['coachScore'],
          'coachNote': rated?['coachNote'],
        };
        parts.add(row);
        rows.add(('${p['name']}', row));
      }
      detail.add({'trainingSessionId': sid, 'date': pt['date'], 'parts': parts});
    }
    Map<String, dynamic> agree(Iterable<Map<String, dynamic>> xs) {
      final rp = xs.where((x) => x['coachRpe'] != null).toList();
      final sp = xs.where((x) => x['coachScore'] != null).toList();
      double? avg(List<Map<String, dynamic>> l, String k) =>
          l.isEmpty ? null : _r1(l.fold<int>(0, (a, x) => a + (x[k] as int)) / l.length);
      final ar = avg(rp, 'athleteRpe'), cr = avg(rp, 'coachRpe');
      final asc = avg(sp, 'athleteScore'), cs = avg(sp, 'coachScore');
      return {
        'athleteRpe': ar,
        'coachRpe': cr,
        'rpeGap': ar == null || cr == null ? null : _r1(ar - cr),
        'rpeAgreement': rp.isEmpty
            ? null
            : _r1(rp.where((x) => ((x['athleteRpe'] as int) - (x['coachRpe'] as int)).abs() <= 1).length / rp.length * 100),
        'athleteScore': asc,
        'coachScore': cs,
        'scoreGap': asc == null || cs == null ? null : _r1(asc - cs),
        'scoreAgreement': sp.isEmpty
            ? null
            : _r1(sp.where((x) => x['athleteScore'] == x['coachScore']).length / sp.length * 100),
        'rpePairs': rp.length,
        'scorePairs': sp.length,
      };
    }

    final names = <String>{for (final r in rows) r.$1}.toList();
    final all = rows.map((r) => r.$2).toList();
    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'from': _iso(from),
      'to': _iso(to),
      'sessions': detail.length,
      'pairs': all.where((x) => x['coachRpe'] != null || x['coachScore'] != null).length,
      'overall': agree(all),
      'components': [
        for (final c in names)
          {
            'component': c,
            'blocks': rows.where((r) => r.$1 == c).length,
            'agreement': agree(rows.where((r) => r.$1 == c).map((r) => r.$2)),
          }
      ],
      'sessionsDetail': detail.take(12).toList(),
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // DISPONIBILIDAD
  // ════════════════════════════════════════════════════════════════════

  Map<String, dynamic>? _ejAvailSeed(String id) {
    Map<String, dynamic> d(int dow, {bool m = false, bool t = false, bool n = false, int max = 1}) => {
          'dayOfWeek': dow,
          'available': m || t || n,
          'morning': m,
          'afternoon': t,
          'evening': n,
          'maxSessions': m || t || n ? max : 1,
        };
    final idx = athletes.indexWhere((a) => a.id == id);
    final (days, notes, ago) = switch (idx) {
      // Andrés: sus sesiones son lunes, miércoles y viernes a las 15:00.
      0 => (
          [
            d(1, t: true, n: true),
            d(2, n: true),
            d(3, t: true, max: 2),
            d(4),
            d(5, t: true),
            d(6, m: true, max: 2),
            d(7),
          ],
          'Los jueves tengo fisioterapia. Los sábados puedo hacer doble sesión si es en la mañana.',
          4,
        ),
      1 => (
          [
            d(1, m: true, t: true),
            d(2, m: true, t: true, max: 2),
            d(3, m: true, t: true),
            d(4, m: true, t: true, max: 2),
            d(5, m: true, t: true),
            d(6, m: true),
            d(7),
          ],
          'Estudio en la noche (universidad): prefiero no entrenar después de las 6 p. m.',
          9,
        ),
      2 => (
          [
            d(1, t: true, n: true),
            d(2, n: true),
            d(3, t: true, n: true),
            d(4, n: true),
            d(5, t: true, n: true),
            d(6, m: true, t: true, max: 2),
            d(7),
          ],
          'Dependo del transporte adaptado: necesito confirmar la hora con un día de anticipación.',
          2,
        ),
      3 => (
          [
            d(1, m: true),
            d(2, m: true),
            d(3, m: true),
            d(4, m: true),
            d(5, m: true),
            d(6),
            d(7),
          ],
          'Trabajo en las tardes; solo puedo entrenar en la mañana entre semana.',
          15,
        ),
      4 => (
          [
            for (var i = 1; i <= 5; i++) d(i, m: true, t: true, n: true, max: 2),
            d(6, m: true, t: true),
            d(7),
          ],
          null,
          21,
        ),
      _ => (null, null, 0), // Camila aún no la define.
    };
    if (days == null) return null;
    return {
      'isSet': true,
      'days': days,
      'notes': notes,
      'updatedAt': _now.subtract(Duration(days: ago, hours: 3)).toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> _ejAvailJson(String id) {
    final a = _ejAvail[id] ?? _ejAvailSeed(id);
    if (a != null) _ejAvail[id] = a;
    return {
      'athleteId': id,
      'isSet': a?['isSet'] == true,
      'days': a?['days'] ?? <Object>[],
      'notes': a?['notes'],
      'updatedAt': a?['updatedAt'],
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // MACRO COMPARTIDO (chat)
  // ════════════════════════════════════════════════════════════════════

  Map<String, dynamic> _ejCoachJson(String id, {bool editor = false}) => switch (id) {
        _ejCoachJorge => {
            'userId': id,
            'name': 'Jorge Pineda',
            'teamName': 'Selección Colombia de Boccia',
            'teamLevel': 'federacion',
            'verified': true,
            'isEditor': editor,
          },
        _ejCoachMarta => {
            'userId': id,
            'name': 'Marta Ruiz',
            'teamName': 'Liga Antioqueña de Boccia',
            'teamLevel': 'regional',
            'verified': false,
            'isEditor': editor,
          },
        _ => {
            'userId': id,
            'name': _wName(id),
            'teamName': id == demoCoach.id ? (teamById(_team1)?['nameTeam']) : null,
            'teamLevel': id == demoCoach.id ? 'liga' : 'club',
            'verified': false,
            'isEditor': editor,
          },
      };

  /// Segundo entrenador de los macros de ejemplo (null en los demás).
  String? _ejOtherCoach(String macroId) => switch (macroId) {
        '88888888-0000-4000-8000-000000000001' => _ejCoachJorge,
        '88888888-0000-4000-8000-000000000002' => _ejCoachMarta,
        _ => null,
      };

  Map<String, dynamic> _ejCollab(String macroId) {
    final x = macrocycles.where((x) => x['macrocycleId'] == macroId).firstOrNull;
    if (x == null) return {'macrocycleId': macroId, 'canEdit': true};
    final owner = '${x['coachId'] ?? _me}';
    final other = _ejOtherCoach(macroId);
    final editor = _ejCoachJson(owner, editor: true);
    return {
      'macrocycleId': macroId,
      'athleteId': x['athleteId'],
      'athleteName': x['athleteName'] ?? nameOf('${x['athleteId']}'),
      'name': x['name'],
      'archived': false,
      'canEdit': true,
      'editor': editor,
      'coaches': [editor, if (other != null) _ejCoachJson(other)],
      'pendingEditor': null,
      'transferOfferedToMe': false,
      'pendingRequests': 0,
      'comments': _ejCommentsOf(macroId).length,
    };
  }

  List<Map<String, dynamic>> _ejCommentsOf(String macroId) => _ejComments.putIfAbsent(macroId, () {
        final other = _ejOtherCoach(macroId);
        if (other == null) return [];
        final now = _now;
        Map<String, dynamic> c(int n, String author, Duration ago, String text) {
          final a = _ejCoachJson(author);
          return {
            'commentId': 'ej-com-$macroId-$n',
            'changeRequestId': null,
            'authorId': author,
            'authorName': a['name'],
            'authorLevel': a['teamLevel'],
            'authorVerified': a['verified'],
            'text': text,
            'createdAt': now.subtract(ago).toUtc().toIso8601String(),
          };
        }

        final me = demoCoach.id;
        return other == _ejCoachJorge
            ? [
                c(1, other, const Duration(days: 3, hours: 5),
                    'Carla, revisé el mesociclo Estabilizador. Para la concentración de Rionegro quiero que Andrés llegue con más volumen en lanzamientos largos.'),
                c(2, me, const Duration(days: 3, hours: 3),
                    'De acuerdo. Esta semana subo Saremas a 30 lanzamientos y dejo el viernes para escenarios de juego.'),
                c(3, other, const Duration(days: 2, hours: 1),
                    'Perfecto. Vi en su disponibilidad que los jueves tiene fisioterapia, así que no le programo nada ese día.'),
                c(4, me, const Duration(hours: 20),
                    'Sí, lo confirmé con él. Te comparto el control de fuerza del lunes apenas lo terminemos.'),
              ]
            : [
                c(1, me, const Duration(days: 5, hours: 2),
                    'Marta, Valentina va muy bien en precisión. ¿Te parece si la semana del Nacional bajamos la carga física al 10 %?'),
                c(2, other, const Duration(days: 4, hours: 22),
                    'Me parece bien. Yo agregaría una sesión corta de psicología antes de viajar a Bogotá.'),
                c(3, me, const Duration(days: 1, hours: 4),
                    'Listo, la dejé el miércoles en la mañana porque ella estudia en la noche.'),
              ];
      });

  // ════════════════════════════════════════════════════════════════════
  // CUESTIONARIOS TEÓRICOS (respuestas de los atletas)
  // ════════════════════════════════════════════════════════════════════

  /// Respuesta de la ruta `GET /v1/quizzes` de los demás archivos del demo.
  Object? _ejPrevQuizList(http.BaseRequest req, Map<String, dynamic>? body, RegExpMatch m) {
    for (final routes in [ejLogrosBocciasRoutes, ejComunidadRoutes, ejBancoRoutes, oscarNewRoutes]) {
      final h = routes()['GET /v1/quizzes'];
      if (h != null) return h(req, body, m);
    }
    return <Object>[];
  }

  void _ejSeedQuiz() {
    if (_ejQuizSeeded) return;
    _ejQuizSeeded = true;
    if (_demoQuizzes.any((q) => q['quizId'] == _ejQuizId)) return;
    Map<String, dynamic> o(String id, String text, [bool correct = false]) => {'id': id, 'text': text, 'correct': correct};
    final created = _iso(_now.subtract(const Duration(days: 6)));
    _demoQuizzes.add({
      'quizId': _ejQuizId,
      'title': 'Reglamento básico: bolas, turnos y penalizaciones',
      'description': 'Repaso del reglamento antes de la concentración.',
      'teamId': _team1,
      'passPercent': 70,
      'shuffleQuestions': false,
      'shuffleOptions': true,
      'createdAt': created,
      'updatedAt': created,
      'items': [
        {
          'itemId': 'ej-q1',
          'sourceId': null,
          'type': 'single',
          'topic': 'Partido',
          'ruleRef': null,
          'text': '¿Cuántas bolas de color lanza cada jugador en un parcial de individuales?',
          'options': [o('a', '4'), o('b', '6', true), o('c', '3')],
          'explanation': 'En individuales cada jugador tiene 6 bolas de su color por parcial.',
          'points': 1,
        },
        {
          'itemId': 'ej-q2',
          'sourceId': null,
          'type': 'truefalse',
          'topic': 'Bola muerta',
          'ruleRef': null,
          'text': 'Una bola de color que sale de la cancha se considera bola muerta.',
          'options': [o('v', 'Verdadero', true), o('f', 'Falso')],
          'explanation': 'La bola que sale de la cancha queda fuera de juego para ese parcial.',
          'points': 1,
        },
        {
          'itemId': 'ej-q3',
          'sourceId': null,
          'type': 'multiple',
          'topic': 'Penalizaciones',
          'ruleRef': null,
          'text': '¿Cuáles de estas acciones son sancionables?',
          'options': [
            o('a', 'Lanzar cuando no es tu turno', true),
            o('b', 'Que el asistente BC3 mire hacia la cancha durante el parcial', true),
            o('c', 'Pedir al árbitro que mida las distancias'),
          ],
          'explanation': 'Lanzar fuera de turno y que el asistente BC3 mire la cancha se sancionan; pedir una medición está permitido.',
          'points': 1,
        },
        {
          'itemId': 'ej-q4',
          'sourceId': null,
          'type': 'open',
          'topic': 'Táctica',
          'ruleRef': null,
          'text': 'El rival tiene la bola más cercana a la blanca y te quedan dos bolas. Describe qué harías y por qué.',
          'options': <Object>[],
          'explanation': null,
          'points': 2,
        },
      ],
    });
  }

  Map<String, dynamic> _ejQuizSummary(Map<String, dynamic> q) {
    final items = (q['items'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    final attempts = _ejAttemptsFor(q);
    final done = attempts.where((a) => a['status'] != 'pending_review').toList();
    return {
      ...q,
      'questions': q['questions'] ?? items.length,
      'maxScore': q['maxScore'] ?? items.fold<double>(0, (a, i) => a + _ejPoints(i)),
      if (attempts.isNotEmpty) ...{
        'attempts': attempts.length,
        'averagePercent':
            done.isEmpty ? null : _r1(done.fold<double>(0, (a, x) => a + (x['percent'] as num)) / done.length),
        'pendingReview': attempts.length - done.length,
      },
    };
  }

  double _ejPoints(Map<String, dynamic> item) {
    final p = (item['points'] as num?)?.toDouble() ?? 0;
    return p == 0 ? 1 : p;
  }

  Map<String, dynamic>? _ejAttemptById(String id) {
    for (final l in _ejAttempts.values) {
      for (final a in l) {
        if (a['attemptId'] == id) return a;
      }
    }
    return null;
  }

  /// Intentos de ejemplo de Andrés, Valentina y Mateo. Los cuestionarios
  /// recién creados (menos de una hora) no tienen respuestas todavía.
  List<Map<String, dynamic>> _ejAttemptsFor(Map<String, dynamic> quiz) {
    final qid = '${quiz['quizId']}';
    final have = _ejAttempts[qid];
    if (have != null) return have;
    if (!_ejMain) return const [];
    final created = _ejDt(quiz['createdAt']);
    final items = (quiz['items'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    if (items.isEmpty || (created != null && _now.difference(created).inMinutes < 60)) return const [];
    const who = [
      // (atleta, preguntas que falla, fracción de la abierta, comentario, texto)
      (0, {2}, 0.75, 'Bien planteado; te faltó mencionar la bola de bloqueo.',
          'Lanzaría a golpear la bola rival para sacarla y dejar la mía cerca; si no, bloquearía la entrada.'),
      (1, <int>{}, null, null,
          'Primero intento arrimar por la diagonal libre; si no gano el punto, uso la última para empujar la blanca hacia mis bolas.'),
      (2, {0, 1}, 0.5, 'Revisa la regla de bola muerta y vuelve a intentarlo.', 'Tiraría fuerte a la blanca.'),
    ];
    final pass = (quiz['passPercent'] as num?)?.toInt() ?? 70;
    final list = <Map<String, dynamic>>[];
    for (final (k, w) in who.indexed) {
      final (ai, wrong, frac, fb, openText) = w;
      final a = athletes[ai];
      final answers = <Map<String, dynamic>>[];
      for (final (i, it) in items.indexed) {
        final type = '${it['type'] ?? 'single'}';
        final opts = (it['options'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
        final pts = _ejPoints(it);
        final open = type == 'open';
        final right = [for (final x in opts) if (x['correct'] == true) '${x['id']}'];
        final bad = [for (final x in opts) if (x['correct'] != true) '${x['id']}'];
        final fails = wrong.contains(i) && !open;
        final selected = open
            ? <String>[]
            : !fails
                ? right
                : type == 'multiple'
                    ? [...right.take(1), ...bad.take(1)]
                    : bad.take(1).toList();
        answers.add({
          'itemId': '${it['itemId'] ?? 'item-${i + 1}'}',
          'order': i + 1,
          'type': type,
          'text': it['text'],
          'ruleRef': it['ruleRef'],
          'options': opts,
          'selected': selected,
          'textAnswer': open ? openText : null,
          'correct': open ? (frac == null ? null : frac >= 1) : !fails,
          'points': open ? (frac == null ? null : pts * frac) : (fails ? 0 : pts),
          'maxPoints': pts,
          'explanation': it['explanation'],
          'feedback': open ? fb : null,
        });
      }
      list.add(_ejRecalc({
        'attemptId': '$qid-intento-${k + 1}',
        'quizId': qid,
        'quizTitle': quiz['title'],
        'athleteId': a.id,
        'athleteName': a.name,
        'submittedAt': _now.subtract(Duration(days: 1 + k, hours: 2 * k + 1)).toUtc().toIso8601String(),
        'passPercent': pass,
        'answers': answers,
      }));
    }
    return _ejAttempts[qid] = list;
  }

  Map<String, dynamic> _ejRecalc(Map<String, dynamic> a) {
    final answers = (a['answers'] as List).cast<Map<String, dynamic>>();
    final score = answers.fold<double>(0, (s, x) => s + ((x['points'] as num?)?.toDouble() ?? 0));
    final max = answers.fold<double>(0, (s, x) => s + (x['maxPoints'] as num).toDouble());
    final hasOpen = answers.any((x) => x['type'] == 'open');
    final pending = answers.any((x) => x['type'] == 'open' && x['points'] == null);
    final percent = max == 0 ? 0.0 : _r1(score / max * 100);
    a
      ..['score'] = score
      ..['maxScore'] = max
      ..['percent'] = percent
      ..['status'] = pending ? 'pending_review' : (hasOpen ? 'graded' : 'submitted')
      ..['passed'] = !pending && percent >= ((a['passPercent'] as num?) ?? 70);
    return a;
  }
}

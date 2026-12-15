// MODO DEMO — datos de ejemplo (compartir información entre entrenadores). No se versiona.
part of 'mock_api.dart';

// ─── Estado en memoria ────────────────────────────────────────────────

bool _ejShareSeeded = false;

/// Permisos / solicitudes (formato interno).
final _ejShares = <Map<String, dynamic>>[];

/// Evaluaciones de atletas de otros equipos (atleta → [{summary, throws}]).
final _ejShareExtEvals = <String, List<Map<String, dynamic>>>{};

/// Bienestar de atletas de otros equipos (formato ShareWellness).
final _ejShareExtWellness = <String, List<Map<String, dynamic>>>{};

/// Logros y perfil técnico de atletas de otros equipos.
final _ejShareExtAchievements = <String, List<Map<String, dynamic>>>{};
final _ejShareExtProfile = <String, Map<String, dynamic>>{};

int _ejShareSeq = 0;

/// Segundos tras los que un atleta "de mentira" (sin usuario demo) aprueba
/// solo, para poder ver el flujo completo en la demo.
const _ejShareAutoApproveSeconds = 20;

const _ejShareScopeOrder = ['evaluations', 'wellness', 'training', 'achievements'];

const _ejShareDirDistance = {'short': 2.5, 'medium': 5.0, 'long': 7.5};

String _ejShareIso(DateTime d) => d.toUtc().toIso8601String();

double _ejShareR1(num v) => (v * 10).round() / 10;

extension _DemoEjCompartir on _DemoStore {
  // ════════════════════════════════════════════════════════════════════
  // PERSONAS
  // ════════════════════════════════════════════════════════════════════

  /// Entrenadores que se pueden elegir (sin los usuarios nuevos del demo).
  List<String> get _ejShareCoachPool => [demoCoach.id, _ejCoachJorge, _ejCoachMarta, _ejComE1, _ejComE4];

  Map<String, dynamic> _ejSharePerson(String id) {
    String name;
    String? detail;
    if (id == _ejCoachJorge) {
      name = 'Jorge Pineda';
      detail = 'Selección Colombia de Boccia';
    } else if (id == _ejCoachMarta) {
      name = 'Marta Ruiz';
      detail = 'Liga Antioqueña de Boccia';
    } else if (_ejComExternals.containsKey(id)) {
      final e = _ejComExternals[id]!;
      name = e['name'] as String;
      final cat = e['category'] as String?;
      detail = [if (cat != null) cat, e['teamName'] as String].join(' · ');
    } else if (athleteById(id) != null) {
      final a = athleteById(id)!;
      name = a.name;
      final team = teams.where((t) => (members[t['teamId']] ?? const []).contains(id)).firstOrNull;
      detail = [a.category, if (team != null) team['nameTeam'] as String].join(' · ');
    } else {
      name = _wName(id);
      final coached = teams.where((t) => t['coachId'] == id).map((t) => t['nameTeam'] as String).toList();
      detail = coached.isEmpty ? null : coached.join(', ');
    }
    return {'userId': id, 'name': name, 'image': null, 'detail': detail};
  }

  bool _ejShareIsDemoUser(String id) => demoUsers.any((u) => u.id == id);

  // ════════════════════════════════════════════════════════════════════
  // EVALUACIONES (formato ShareEvaluation / ShareThrow)
  // ════════════════════════════════════════════════════════════════════

  Map<String, dynamic> _ejShareSummary(String kind, String id, String date, String? teamName,
      String? description, List<Map<String, dynamic>> throws) {
    final points = throws.fold<num>(0, (a, t) => a + ((t['score'] as num?) ?? 0));
    return {
      'kind': kind,
      'id': id,
      'date': date,
      'teamName': teamName,
      'description': description,
      'throws': throws.length,
      'points': points.round(),
      'percent': throws.isEmpty ? null : _ejShareR1(points / (throws.length * 5) * 100),
    };
  }

  List<Map<String, dynamic>> _ejShareDirThrows(List<Map<String, dynamic>> list) => [
        for (final (i, t) in list.indexed)
          {
            'order': i + 1,
            'distance': _ejShareDirDistance[t['distance']],
            'score': t['score'],
            'deviation': switch (t['deviation']) {
              'left' => -1,
              'right' => 1,
              _ => null,
            },
            'observations': switch (t['deviation']) {
              'left' => 'Se desvió a la izquierda',
              'right' => 'Se desvió a la derecha',
              _ => null,
            },
          }
      ];

  List<Map<String, dynamic>> _ejShareSarThrows(List<Map<String, dynamic>> list) => [
        for (final t in list)
          {
            'order': t['throwNumber'],
            'score': t['scoreObtained'],
            'component': t['technicalComponent'],
            'diagonal': 'Diagonal ${(t['diagonal'] as String).toLowerCase()}',
            'observations': (t['failureTags'] as List? ?? const []).isEmpty
                ? null
                : 'Fallo: ${(t['failureTags'] as List).join(', ')}',
          }
      ];

  /// Evaluaciones de un atleta del demo (con sus lanzamientos).
  List<Map<String, dynamic>> _ejShareStoreEvals(String aid) {
    final out = <Map<String, dynamic>>[];
    for (final ev in strength) {
      final ts = throwsOf(ev, aid);
      if (ts.isEmpty) continue;
      final throws = [
        for (final t in ts)
          {
            'order': t['throwOrder'],
            'box': t['boxNumber'],
            'distance': t['targetDistance'],
            'score': t['scoreObtained'],
            'observations': t['observations'],
          }
      ]..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
      out.add({
        'summary': _ejShareSummary('strength', '${ev['id']}', ev['evaluationDate'] as String,
            teamById(ev['teamId'] as String)?['nameTeam'] as String?, ev['description'] as String?, throws),
        'throws': throws,
      });
    }
    for (final ev in direction) {
      final list = dirThrows[ev['assessDirectionId']]?[aid];
      if (list == null || list.isEmpty) continue;
      final throws = _ejShareDirThrows(list);
      out.add({
        'summary': _ejShareSummary('direction', ev['assessDirectionId'] as String, ev['evaluationDate'] as String,
            ev['teamName'] as String?, ev['description'] as String?, throws),
        'throws': throws,
      });
    }
    for (final ev in saremas) {
      final list = sarThrows[ev['saremasEvalId']]?[aid];
      if (list == null || list.isEmpty) continue;
      final throws = _ejShareSarThrows(list);
      out.add({
        'summary': _ejShareSummary('saremas', ev['saremasEvalId'] as String, ev['evaluationDate'] as String,
            ev['teamName'] as String?, ev['description'] as String?, throws),
        'throws': throws,
      });
    }
    return out;
  }

  /// Todas las evaluaciones del atleta, de la más reciente a la más antigua.
  List<Map<String, dynamic>> _ejShareEvalsOf(String aid) {
    _ejShareSeed();
    final list = [...?_ejShareExtEvals[aid], ..._ejShareStoreEvals(aid)];
    list.sort((a, b) => ((b['summary'] as Map)['date'] as String).compareTo((a['summary'] as Map)['date'] as String));
    return list;
  }

  // ── Generadores para atletas de otros equipos ───────────────────────

  Map<String, dynamic> _ejShareGenStrength(Random rnd, String id, int daysAgo, double skill, String team, String desc) {
    final throws = <Map<String, dynamic>>[];
    for (var i = 0; i < _forceBoxes.length; i++) {
      final box = _forceBoxes[i];
      final raw = skill * 5.0 - box / 18 * 1.6 + (rnd.nextDouble() * 2.8 - 1.4);
      throws.add({
        'order': i + 1,
        'box': box,
        'distance': 1.0 + box * 0.5,
        'score': raw.round().clamp(0, 5),
        'observations': null,
      });
    }
    final date = _ejShareIso(_day(_now).subtract(Duration(days: daysAgo)).add(const Duration(hours: 9)));
    return {'summary': _ejShareSummary('strength', id, date, team, desc, throws), 'throws': throws};
  }

  Map<String, dynamic> _ejShareGenDirection(Random rnd, String id, int daysAgo, double skill, String team, String desc) {
    const dists = ['short', 'medium', 'long'];
    const diff = {'short': 0.2, 'medium': 0.7, 'long': 1.2};
    final raw = <Map<String, dynamic>>[];
    for (var n = 0; n < 36; n++) {
      final dist = dists[n ~/ 12];
      final score = (skill * 5.0 - diff[dist]! + (rnd.nextDouble() * 2.8 - 1.4)).round().clamp(0, 5);
      raw.add({
        'distance': dist,
        'score': score,
        'deviation': score < 3 && rnd.nextDouble() < 0.85 ? (rnd.nextDouble() < 0.6 ? 'left' : 'right') : null,
      });
    }
    final throws = _ejShareDirThrows(raw);
    final date = _ejShareIso(_day(_now).subtract(Duration(days: daysAgo)).add(const Duration(hours: 10)));
    return {'summary': _ejShareSummary('direction', id, date, team, desc, throws), 'throws': throws};
  }

  Map<String, dynamic> _ejShareGenSaremas(Random rnd, String id, int daysAgo, double skill, String team, String desc) {
    const tags = ['Fuerza', 'Dirección', 'Cadencia'];
    final raw = <Map<String, dynamic>>[];
    for (var n = 1; n <= 28; n++) {
      final comp = _DemoStore._sarComponents[n - 1];
      final block = (n - 1) ~/ 7 + 1;
      final difficulty = _DemoStore._sarDifficulty[comp] ?? 1.0;
      final score = (skill * 5.2 - difficulty + (rnd.nextDouble() * 3.0 - 1.5)).round().clamp(0, 5);
      raw.add({
        'throwNumber': n,
        'diagonal': block.isOdd ? 'Roja' : 'Azul',
        'technicalComponent': comp,
        'scoreObtained': score,
        'failureTags': [if (score <= 2) tags[rnd.nextInt(tags.length)]],
      });
    }
    final throws = _ejShareSarThrows(raw);
    final date = _ejShareIso(_day(_now).subtract(Duration(days: daysAgo)).add(const Duration(hours: 15)));
    return {'summary': _ejShareSummary('saremas', id, date, team, desc, throws), 'throws': throws};
  }

  // ════════════════════════════════════════════════════════════════════
  // EJEMPLOS
  // ════════════════════════════════════════════════════════════════════

  void _ejShareSeed() {
    if (_ejShareSeeded) return;
    _ejShareSeeded = true;
    final rnd = Random(3950);
    final now = _now;
    final today = _day(now);

    // ── Daniela Pardo (BC4): la comparte Marcela Ospina (Selección) ──
    const daniela = _ejComE2;
    const sel = 'Selección Colombia de Boccia';
    _ejShareExtEvals[daniela] = [
      _ejShareGenStrength(rnd, 'ej-share-dp-f1', 46, 0.74, sel, 'Control de fuerza — concentración de octubre'),
      _ejShareGenDirection(rnd, 'ej-share-dp-d1', 21, 0.78, sel, 'Dirección — distancias corta, media y larga'),
      _ejShareGenSaremas(rnd, 'ej-share-dp-s1', 8, 0.76, sel, 'SAREMAS+ diciembre'),
    ];
    final wl = <Map<String, dynamic>>[];
    for (var d = 1; d <= 20; d++) {
      if (d % 4 == 3) continue; // algunos días sin registro
      final day = today.subtract(Duration(days: d));
      final wave = sin(d / 2.5) * 0.6;
      int s() => (3.9 + wave + (rnd.nextDouble() - 0.5) * 1.6).round().clamp(1, 5);
      final scores = {'sleep': s(), 'fatigue': s(), 'musclePain': s(), 'stress': s(), 'mood': s()};
      final avg = scores.values.fold<int>(0, (a, b) => a + b) / 5;
      final ones = scores.values.where((v) => v == 1).length;
      var level = avg >= 3.8 ? 'Green' : (avg >= 2.6 ? 'Yellow' : 'Red');
      if (ones >= 2) level = 'Red';
      if (ones == 1 && level == 'Green') level = 'Yellow';
      wl.add({
        'date': _ejShareIso(day),
        ...scores,
        'averageScore': _ejShareR1(avg),
        'readinessLevel': level,
      });
    }
    _ejShareExtWellness[daniela] = wl;
    _ejShareExtAchievements[daniela] = [
      {
        'tournament': 'Copa Panamericana de Boccia',
        'date': _ejShareIso(today.subtract(const Duration(days: 74))),
        'level': 'Internacional',
        'medal': 'plata',
        'position': 2,
        'category': 'BC4',
        'location': 'São Paulo, Brasil',
      },
      {
        'tournament': 'Campeonato Nacional de Boccia',
        'date': _ejShareIso(today.subtract(const Duration(days: 160))),
        'level': 'Nacional',
        'medal': 'oro',
        'position': 1,
        'category': 'BC4',
        'location': 'Bogotá, D.C.',
      },
    ];
    _ejShareExtProfile[daniela] = {
      'category': 'BC4',
      'club': 'Club Paraboccia Bogotá',
      'dominantHand': 'Derecha',
      'country': 'Colombia',
    };

    // ── Julián Arango (BC3): Héctor Quintero comparte 2 evaluaciones ──
    const julian = _ejComE3;
    const risa = 'Liga de Boccia de Risaralda';
    _ejShareExtEvals[julian] = [
      _ejShareGenStrength(rnd, 'ej-share-ja-f1', 62, 0.58, risa, 'Diagnóstico de fuerza — inicio de ciclo'),
      _ejShareGenStrength(rnd, 'ej-share-ja-f2', 33, 0.64, risa, 'Control de fuerza — mes 2'),
      _ejShareGenDirection(rnd, 'ej-share-ja-d1', 11, 0.66, risa, 'Control de dirección con canaleta'),
    ];

    DateTime ago({int days = 0, int hours = 0}) => now.subtract(Duration(days: days, hours: hours));

    Map<String, dynamic> share(String id,
            {required String athlete,
            required String recipient,
            String? owner,
            required String requestedBy,
            required String initiator,
            List<String> scopes = const [],
            String mode = 'period',
            int? durationDays,
            List<Map<String, String>> items = const [],
            String? message,
            required String status,
            required DateTime createdAt,
            DateTime? approvedAt,
            DateTime? decidedAt}) =>
        {
          'id': id,
          'athleteId': athlete,
          'recipientId': recipient,
          'ownerId': owner,
          'requestedById': requestedBy,
          'initiator': initiator,
          'scopes': scopes,
          'mode': mode,
          'durationDays': durationDays,
          'items': items,
          'message': message,
          'status': status,
          'createdAt': createdAt,
          'approvedAt': approvedAt,
          'decidedAt': decidedAt ?? approvedAt,
        };

    _ejShares.addAll([
      // Compartidos con Carla por otros entrenadores (aprobados por el atleta).
      share('ej-share-0001',
          athlete: daniela,
          recipient: demoCoach.id,
          owner: _ejComE4,
          requestedBy: _ejComE4,
          initiator: 'coach',
          scopes: ['evaluations', 'wellness', 'achievements'],
          durationDays: 90,
          message: 'Carla, te comparto a Daniela para el trabajo conjunto antes del Panamericano.',
          status: 'approved',
          createdAt: ago(days: 29, hours: 3),
          approvedAt: ago(days: 28, hours: 20)),
      share('ej-share-0002',
          athlete: julian,
          recipient: demoCoach.id,
          owner: _ejComE1,
          requestedBy: _ejComE1,
          initiator: 'coach',
          scopes: ['evaluations'],
          mode: 'items',
          items: [
            {'kind': 'strength', 'id': 'ej-share-ja-f2'},
            {'kind': 'direction', 'id': 'ej-share-ja-d1'},
          ],
          message: 'Sus últimas evaluaciones, para la concentración regional de enero.',
          status: 'approved',
          createdAt: ago(days: 9, hours: 5),
          approvedAt: ago(days: 8, hours: 22)),
      // Andrés: Carla quiere compartir con Jorge Pineda (pendiente).
      share('ej-share-0003',
          athlete: demoAthlete.id,
          recipient: _ejCoachJorge,
          owner: demoCoach.id,
          requestedBy: demoCoach.id,
          initiator: 'coach',
          scopes: ['evaluations', 'training'],
          durationDays: 90,
          message: 'Jorge está armando la preconvocatoria de la Selección y quiere ver tu progreso.',
          status: 'pending',
          createdAt: ago(hours: 26)),
      // Andrés: ya aprobó que Marta Ruiz vea sus evaluaciones.
      share('ej-share-0004',
          athlete: demoAthlete.id,
          recipient: _ejCoachMarta,
          owner: demoCoach.id,
          requestedBy: demoCoach.id,
          initiator: 'coach',
          scopes: ['evaluations'],
          durationDays: 60,
          status: 'approved',
          createdAt: ago(days: 19, hours: 4),
          approvedAt: ago(days: 18, hours: 21)),
      // Andrés: una solicitud antigua que rechazó (historial).
      share('ej-share-0005',
          athlete: demoAthlete.id,
          recipient: _ejComE1,
          requestedBy: _ejComE1,
          initiator: 'recipient',
          scopes: ['evaluations', 'wellness'],
          durationDays: 30,
          message: 'Hola Andrés, me gustaría ver tus evaluaciones para el intercambio con el Valle.',
          status: 'rejected',
          createdAt: ago(days: 52),
          decidedAt: ago(days: 51, hours: 18)),
    ]);
  }

  // ════════════════════════════════════════════════════════════════════
  // ESTADO
  // ════════════════════════════════════════════════════════════════════

  DateTime? _ejShareExpires(Map<String, dynamic> s) {
    final at = s['approvedAt'] as DateTime?;
    final d = s['durationDays'] as int?;
    if (at == null || d == null || s['mode'] == 'items') return null;
    return at.add(Duration(days: d));
  }

  /// Vencimientos y aprobaciones automáticas de atletas sin usuario demo.
  void _ejShareTick() {
    _ejShareSeed();
    final now = _now;
    for (final s in _ejShares) {
      final auto = s['autoApproveAt'] as DateTime?;
      if (s['status'] == 'pending' && auto != null && now.isAfter(auto)) {
        s['status'] = 'approved';
        s['approvedAt'] = auto;
        s['decidedAt'] = auto;
      }
      final exp = _ejShareExpires(s);
      if (s['status'] == 'approved' && exp != null && now.isAfter(exp)) s['status'] = 'expired';
    }
  }

  Map<String, dynamic> _ejShareJson(Map<String, dynamic> s) {
    final me = _me;
    final status = s['status'] as String;
    final involved = me == s['athleteId'] || me == s['requestedById'] || me == s['ownerId'];
    return {
      'id': s['id'],
      'athlete': _ejSharePerson(s['athleteId'] as String),
      'recipient': _ejSharePerson(s['recipientId'] as String),
      'owner': s['ownerId'] == null ? null : _ejSharePerson(s['ownerId'] as String),
      'requestedBy': _ejSharePerson(s['requestedById'] as String),
      'initiator': s['initiator'],
      'scopes': s['scopes'],
      'mode': s['mode'],
      'durationDays': s['durationDays'],
      'expiresAt': _ejShareExpires(s) == null ? null : _ejShareIso(_ejShareExpires(s)!),
      'itemsCount': (s['items'] as List).length,
      'message': s['message'],
      'status': status,
      'createdAt': _ejShareIso(s['createdAt'] as DateTime),
      'canDecide': status == 'pending' && me == s['athleteId'] && s['initiator'] != 'athlete',
      'canRevoke': (status == 'pending' || status == 'approved') && involved,
    };
  }

  List<Map<String, dynamic>> _ejShareSorted(Iterable<Map<String, dynamic>> l) => l.toList()
    ..sort((a, b) => (b['createdAt'] as DateTime).compareTo(a['createdAt'] as DateTime));

  Map<String, dynamic>? _ejShareById(String id) => _ejShares.where((s) => s['id'] == id).firstOrNull;

  _Status _ejShareErr(int code, String msg) => _Status(code, {'success': false, 'message': msg});

  /// Permisos vigentes con el usuario actual como destinatario, por atleta.
  Map<String, List<Map<String, dynamic>>> _ejShareGrantsToMe() {
    _ejShareTick();
    final out = <String, List<Map<String, dynamic>>>{};
    for (final s in _ejShares) {
      if (s['status'] == 'approved' && s['recipientId'] == _me) {
        out.putIfAbsent(s['athleteId'] as String, () => []).add(s);
      }
    }
    return out;
  }

  /// Lo que el entrenador puede ver de un atleta (sin datos o con ellos).
  Map<String, dynamic> _ejShareSharedAthlete(String aid, List<Map<String, dynamic>> grants, {bool full = false}) {
    final scopes = <String>{};
    final itemKeys = <String>{};
    var periodEvals = false;
    var noExpiry = false;
    DateTime? until;
    final sharedBy = <String>[];
    for (final g in grants) {
      if (g['mode'] == 'items') {
        scopes.add('evaluations');
        for (final i in (g['items'] as List).cast<Map>()) {
          itemKeys.add('${i['kind']}:${i['id']}');
        }
        noExpiry = true;
      } else {
        scopes.addAll((g['scopes'] as List).cast<String>());
        if ((g['scopes'] as List).contains('evaluations')) periodEvals = true;
        final exp = _ejShareExpires(g);
        if (exp == null) {
          noExpiry = true;
        } else if (until == null || exp.isAfter(until)) {
          until = exp;
        }
      }
      final by = g['initiator'] == 'coach'
          ? (g['ownerId'] ?? g['requestedById']) as String
          : g['athleteId'] as String;
      final name = _ejSharePerson(by)['name'] as String;
      if (!sharedBy.contains(name)) sharedBy.add(name);
    }
    final ordered = [for (final s in _ejShareScopeOrder) if (scopes.contains(s)) s];
    final out = <String, dynamic>{
      'athlete': _ejSharePerson(aid),
      'scopes': ordered,
      'sharedBy': sharedBy,
      'until': noExpiry || until == null ? null : _ejShareIso(until),
      'onlyItems': !periodEvals && itemKeys.isNotEmpty,
    };
    if (!full) return out;
    if (scopes.contains('evaluations')) {
      out['evaluations'] = [
        for (final e in _ejShareVisibleEvals(aid, periodEvals, itemKeys)) e['summary'],
      ];
    }
    if (scopes.contains('wellness')) out['wellness'] = _ejShareWellnessOf(aid);
    if (scopes.contains('training')) out['training'] = _ejShareTrainingOf(aid);
    if (scopes.contains('achievements')) {
      out['achievements'] = _ejShareAchievementsOf(aid);
      out['profile'] = _ejShareProfileOf(aid);
    }
    return out;
  }

  List<Map<String, dynamic>> _ejShareVisibleEvals(String aid, bool all, Set<String> keys) => [
        for (final e in _ejShareEvalsOf(aid))
          if (all || keys.contains('${(e['summary'] as Map)['kind']}:${(e['summary'] as Map)['id']}')) e,
      ];

  List<Map<String, dynamic>> _ejShareWellnessOf(String aid) {
    if (_ejShareExtWellness.containsKey(aid)) return _ejShareExtWellness[aid]!;
    final from = _now.subtract(const Duration(days: 183));
    final list = wellness.where((w) => w['athleteId'] == aid).where((w) {
      final d = DateTime.tryParse('${w['assessmentDate']}');
      return d != null && d.isAfter(from);
    }).toList()
      ..sort((a, b) => (b['assessmentDate'] as String).compareTo(a['assessmentDate'] as String));
    return [
      for (final w in list)
        {
          'date': w['assessmentDate'],
          'sleep': w['sleep'],
          'fatigue': w['fatigue'],
          'musclePain': w['musclePain'],
          'stress': w['stress'],
          'mood': w['mood'],
          'averageScore': w['averageScore'],
          'readinessLevel': w['readinessLevel'],
        }
    ];
  }

  List<Map<String, dynamic>> _ejShareTrainingOf(String aid) {
    final micros = <String>{
      for (final m in macrocycles.where((m) => m['athleteId'] == aid))
        for (final mc in (m['microcycles'] as List? ?? const []).cast<Map>()) '${mc['microcycleId']}',
    };
    final now = _now;
    final from = now.subtract(const Duration(days: 183));
    final out = <Map<String, dynamic>>[];
    for (final s in sessions.values) {
      if (!micros.contains('${s['microcycleId']}')) continue;
      final date = DateTime.tryParse('${s['startTime']}');
      if (date == null || date.isAfter(now) || date.isBefore(from)) continue;
      var total = 0, done = 0;
      final blocks = <String>[];
      for (final p in (s['parts'] as List? ?? const []).cast<Map>()) {
        blocks.add('${p['name']}');
        for (final sec in (p['sections'] as List? ?? const []).cast<Map>()) {
          final n = (sec['numberOfThrows'] as num?)?.toInt() ?? 0;
          total += n;
          if (sec['status'] == 'Finalizada') done += n;
        }
      }
      out.add({
        'id': s['trainingSessionId'],
        'date': s['startTime'],
        'status': '${s['status']}'.toLowerCase(),
        'duration': s['duration'],
        'throws': total,
        'doneThrows': done,
        'plannedRpe': null,
        'athleteRpe': null,
        'blocks': blocks,
      });
    }
    out.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return out;
  }

  List<Map<String, dynamic>> _ejShareAchievementsOf(String aid) {
    if (_ejShareExtAchievements.containsKey(aid)) return _ejShareExtAchievements[aid]!;
    return [
      for (final a in _ejAchOf(aid))
        {
          'tournament': a['tournament'],
          'date': a['eventDate'],
          'level': a['level'],
          'medal': a['medal'],
          'position': a['position'],
          'category': a['category'],
          'location': a['placeName'] ?? a['location'],
        }
    ];
  }

  Map<String, dynamic>? _ejShareProfileOf(String aid) {
    if (_ejShareExtProfile.containsKey(aid)) return _ejShareExtProfile[aid];
    final a = athleteById(aid);
    if (a == null) return null;
    final team = teams.where((t) => (members[t['teamId']] ?? const []).contains(aid)).firstOrNull;
    return {
      'category': a.category,
      'club': team?['nameTeam'],
      'dominantHand': null,
      'country': 'Colombia',
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // RUTAS
  // ════════════════════════════════════════════════════════════════════

  Map<String, _Handler> ejCompartirRoutes() => {
        // Entrenadores del atleta (de sus equipos) o, buscando, cualquiera.
        'GET /v1/data-shares/coaches': (req, body, m) {
          _ejShareSeed();
          final aid = _q(req, 'athleteId');
          final q = _ejComFold(_q(req, 'search'));
          final ids = <String>[];
          if (q.length >= 3) {
            for (final id in _ejShareCoachPool) {
              if (id == _me || id == aid) continue;
              if (_ejComFold(_ejSharePerson(id)['name'] as String).contains(q)) ids.add(id);
            }
          } else {
            // Entrenadores de los equipos del atleta. En la demo, los atletas
            // de los equipos de Carla también entrenan con Jorge y Marta.
            final inTeams = teams.where((t) => (members[t['teamId']] ?? const []).contains(aid)).toList();
            for (final t in inTeams) {
              final c = t['coachId'] as String;
              if (!ids.contains(c)) ids.add(c);
            }
            if (inTeams.isNotEmpty) ids.addAll([_ejCoachJorge, _ejCoachMarta]);
            ids.removeWhere((id) => id == _me || id == aid);
          }
          return [for (final id in ids) _ejSharePerson(id)];
        },

        'GET /v1/data-shares/evaluations': (req, body, m) {
          final aid = _q(req, 'athleteId');
          if (aid.isEmpty) return <Object>[];
          return [for (final e in _ejShareEvalsOf(aid)) e['summary']];
        },

        'POST /v1/data-shares': (req, body, m) {
          _ejShareTick();
          final aid = '${body?['athleteId'] ?? ''}';
          final request = body?['request'] == true;
          final byItems = body?['mode'] == 'items';
          final scopes = [
            for (final s in (body?['scopes'] as List? ?? const []))
              if (_ejShareScopeOrder.contains('$s')) '$s',
          ];
          final items = [
            for (final i in (body?['items'] as List? ?? const []).whereType<Map>())
              {'kind': '${i['kind']}', 'id': '${i['id']}'},
          ];
          final athleteIsMe = aid == _me;
          final recipient = request ? _me : '${body?['recipientCoachId'] ?? ''}';
          if (aid.isEmpty) return _ejShareErr(400, 'Falta el atleta.');
          if (!request && (recipient.isEmpty || recipient == aid)) {
            return _ejShareErr(400, 'Elige el entrenador con el que quieres compartir.');
          }
          if (!request && recipient == _me) return _ejShareErr(400, 'No puedes compartir contigo mismo.');
          if (byItems ? items.isEmpty : scopes.isEmpty) return _ejShareErr(400, 'Elige qué quieres compartir.');
          final dup = _ejShares.any((s) =>
              s['athleteId'] == aid && s['recipientId'] == recipient && s['status'] == 'pending');
          if (dup) {
            return _ejShareErr(409, request
                ? 'Ya tienes una solicitud pendiente para este atleta.'
                : 'Ya hay una solicitud pendiente para ese entrenador.');
          }
          final now = _now;
          final initiator = athleteIsMe ? 'athlete' : (request ? 'recipient' : 'coach');
          final msg = '${body?['message'] ?? ''}'.trim();
          final s = <String, dynamic>{
            'id': 'ej-share-${(++_ejShareSeq + 100).toString().padLeft(4, '0')}',
            'athleteId': aid,
            'recipientId': recipient,
            'ownerId': initiator == 'coach' ? _me : null,
            'requestedById': _me,
            'initiator': initiator,
            'scopes': byItems ? ['evaluations'] : scopes,
            'mode': byItems ? 'items' : 'period',
            'durationDays': byItems ? null : (body?['durationDays'] as num?)?.toInt(),
            'items': byItems ? items : <Map<String, String>>[],
            'message': msg.isEmpty ? null : msg,
            'status': athleteIsMe ? 'approved' : 'pending',
            'createdAt': now,
            'approvedAt': athleteIsMe ? now : null,
            'decidedAt': athleteIsMe ? now : null,
            // Los atletas sin usuario demo "aprueban" solos al rato.
            if (!athleteIsMe && !_ejShareIsDemoUser(aid))
              'autoApproveAt': now.add(const Duration(seconds: _ejShareAutoApproveSeconds)),
          };
          _ejShares.add(s);
          return _ejShareJson(s);
        },

        'GET /v1/data-shares/mine': (req, body, m) {
          _ejShareTick();
          final me = _me;
          bool mineInvolved(Map<String, dynamic> s) =>
              s['athleteId'] == me || s['requestedById'] == me || s['ownerId'] == me;
          final pending = _ejShares.where((s) =>
              s['status'] == 'pending' && s['athleteId'] == me && s['initiator'] != 'athlete');
          final sent = _ejShares.where((s) =>
              s['status'] == 'pending' && s['requestedById'] == me && s['athleteId'] != me);
          final active = _ejShares.where((s) => s['status'] == 'approved' && mineInvolved(s));
          final history = _ejShares.where((s) =>
              s['status'] != 'pending' && s['status'] != 'approved' && mineInvolved(s));
          return {
            'pending': _ejShareSorted(pending).map(_ejShareJson).toList(),
            'active': _ejShareSorted(active).map(_ejShareJson).toList(),
            'sent': _ejShareSorted(sent).map(_ejShareJson).toList(),
            'history': _ejShareSorted(history).map(_ejShareJson).toList(),
          };
        },

        'POST /v1/data-shares/([^/]+)/(approve|reject|revoke)': (req, body, m) {
          _ejShareTick();
          final s = _ejShareById(m.group(1)!);
          if (s == null) return _ejShareErr(404, 'No encontramos esa solicitud.');
          final action = m.group(2)!.toLowerCase();
          final me = _me;
          final now = _now;
          if (action == 'revoke') {
            final can = me == s['athleteId'] || me == s['requestedById'] || me == s['ownerId'];
            if (!can) return _ejShareErr(403, 'No puedes quitar este acceso.');
            if (s['status'] == 'pending') {
              s['status'] = me == s['athleteId'] ? 'rejected' : 'cancelled';
            } else if (s['status'] == 'approved') {
              s['status'] = 'revoked';
            } else {
              return _ejShareErr(409, 'Este permiso ya no está activo.');
            }
            s['decidedAt'] = now;
            s.remove('autoApproveAt');
            return _ejShareJson(s);
          }
          if (me != s['athleteId']) return _ejShareErr(403, 'Solo el atleta puede decidir.');
          if (s['status'] != 'pending') return _ejShareErr(409, 'Esta solicitud ya fue respondida.');
          s['status'] = action == 'approve' ? 'approved' : 'rejected';
          s['decidedAt'] = now;
          if (action == 'approve') s['approvedAt'] = now;
          s.remove('autoApproveAt');
          return _ejShareJson(s);
        },

        'GET /v1/data-shares/shared-with-me': (req, body, m) {
          final grants = _ejShareGrantsToMe();
          final list = [for (final e in grants.entries) _ejShareSharedAthlete(e.key, e.value)];
          list.sort((a, b) =>
              ((a['athlete'] as Map)['name'] as String).compareTo((b['athlete'] as Map)['name'] as String));
          return list;
        },

        'GET /v1/data-shares/shared-with-me/([^/]+)': (req, body, m) {
          final aid = m.group(1)!;
          final grants = _ejShareGrantsToMe()[aid];
          if (grants == null || grants.isEmpty) {
            return _ejShareErr(403, 'Ya no tienes acceso a la información de este atleta.');
          }
          return _ejShareSharedAthlete(aid, grants, full: true);
        },

        'GET /v1/data-shares/shared-with-me/([^/]+)/evaluations/([^/]+)/([^/]+)': (req, body, m) {
          final aid = m.group(1)!;
          final kind = m.group(2)!;
          final id = m.group(3)!;
          final grants = _ejShareGrantsToMe()[aid] ?? const [];
          final periodEvals = grants.any((g) => g['mode'] != 'items' && (g['scopes'] as List).contains('evaluations'));
          final keys = <String>{
            for (final g in grants)
              if (g['mode'] == 'items')
                for (final i in (g['items'] as List).cast<Map>()) '${i['kind']}:${i['id']}',
          };
          final e = _ejShareVisibleEvals(aid, periodEvals, keys).where((e) {
            final s = e['summary'] as Map;
            return s['kind'] == kind && s['id'] == id;
          }).firstOrNull;
          if (e == null) return _ejShareErr(403, 'No tienes acceso a esta evaluación.');
          return {'summary': e['summary'], 'throws': e['throws']};
        },
      };
}

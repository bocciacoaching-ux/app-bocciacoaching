// MODO DEMO — datos de ejemplo (Comunidad). No se versiona.
part of 'mock_api.dart';

// ─── Estado en memoria de la comunidad de ejemplo ─────────────────────

const _ejComE1 = 'e7c00000-0000-4000-8000-000000000001';
const _ejComE2 = 'e7c00000-0000-4000-8000-000000000002';
const _ejComE3 = 'e7c00000-0000-4000-8000-000000000003';
const _ejComE4 = 'e7c00000-0000-4000-8000-000000000004';

/// Personas externas (otras ciudades / ligas).
const _ejComExternals = <String, Map<String, Object?>>{
  _ejComE1: {
    'name': 'Héctor Quintero',
    'role': 'coach',
    'category': null,
    'teamName': 'Liga Vallecaucana de Boccia',
    'teamLevel': 'liga',
    'verified': true,
    'location': 'Cali, Valle del Cauca',
    'region': 'Valle del Cauca',
  },
  _ejComE2: {
    'name': 'Daniela Pardo',
    'role': 'athlete',
    'category': 'BC4',
    'teamName': 'Club Paraboccia Bogotá',
    'teamLevel': 'club',
    'verified': false,
    'location': 'Bogotá D.C.',
    'region': 'Bogotá D.C.',
  },
  _ejComE3: {
    'name': 'Julián Arango',
    'role': 'athlete',
    'category': 'BC3',
    'teamName': 'Liga de Boccia de Risaralda',
    'teamLevel': 'liga',
    'verified': false,
    'location': 'Pereira, Risaralda',
    'region': 'Risaralda',
  },
  _ejComE4: {
    'name': 'Marcela Ospina',
    'role': 'coach',
    'category': null,
    'teamName': 'Selección Colombia de Boccia',
    'teamLevel': 'federacion',
    'verified': true,
    'location': 'Bogotá D.C.',
    'region': 'Bogotá D.C.',
  },
};

bool _ejComSeeded = false;
final _ejComPosts = <Map<String, dynamic>>[];

/// Relaciones "a>b": a sigue a b.
final _ejComFollows = <String>{};

/// Bloqueos "a>b": a bloqueó a b (con fecha).
final _ejComBlocks = <String, DateTime>{};

/// Perfil "about" por usuario.
final _ejComAbout = <String, Map<String, dynamic>>{};

/// Seguidores / seguidos "de fuera" (no listados) para que los conteos se vean reales.
const _ejComBaseFollowers = <String, int>{
  _ejComE1: 236,
  _ejComE2: 158,
  _ejComE3: 61,
  _ejComE4: 412,
  '11111111-1111-1111-1111-000000000001': 42,
  '11111111-1111-1111-1111-000000000002': 18,
  '11111111-1111-1111-1111-000000000003': 9,
  '11111111-1111-1111-1111-000000000004': 11,
  '11111111-1111-1111-1111-000000000005': 7,
  '11111111-1111-1111-1111-000000000006': 4,
  '11111111-1111-1111-1111-000000000007': 3,
};
const _ejComBaseFollowing = <String, int>{
  _ejComE1: 140,
  _ejComE2: 87,
  _ejComE3: 52,
  _ejComE4: 64,
  '11111111-1111-1111-1111-000000000001': 18,
  '11111111-1111-1111-1111-000000000002': 9,
};

final _ejComTagRe = RegExp(r'(?<![\p{L}\p{N}_&/#])#([\p{L}\p{N}_]{2,50})(?![\p{L}\p{N}_])', unicode: true);

String _ejComFold(String s) {
  const from = 'áàäâéèëêíìïîóòöôúùüûñÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑ';
  const to = 'aaaaeeeeiiiioooouuuunAAAAEEEEIIIIOOOOUUUUN';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase().trim();
}

/// Etiquetas del texto (como se escribieron), sin repetir.
List<String> _ejComTags(String text) {
  final seen = <String>{};
  final out = <String>[];
  for (final m in _ejComTagRe.allMatches(text)) {
    final t = m.group(1)!;
    if (RegExp(r'^[0-9]+$').hasMatch(t)) continue;
    if (seen.add(_ejComFold(t))) out.add(t);
  }
  return out;
}

String _ejComIsoUtc(DateTime d) => d.toUtc().toIso8601String();

_Status _ejComOk(Object? data, String message) =>
    _Status(200, {'success': true, 'message': message, 'data': data});

_Status _ejComNotFound(String message) => _Status(404, {'success': false, 'message': message});

extension _DemoEjComunidad on _DemoStore {
  // ════════════════════════════════════════════════════════════════════
  // Personas
  // ════════════════════════════════════════════════════════════════════

  bool _ejComHasData(String id) => id == demoCoach.id || athleteById(id) != null;

  List<Map<String, dynamic>> _ejComTeamsOf(String id) => [
        for (final t in teams)
          if (t['coachId'] == id || (members[t['teamId']] ?? const <String>[]).contains(id)) t,
      ];

  bool _ejComShareTeam(String a, String b) {
    final ta = _ejComTeamsOf(a).map((t) => t['teamId']).toSet();
    return _ejComTeamsOf(b).any((t) => ta.contains(t['teamId']));
  }

  String? _ejComRegion(String id) =>
      _ejComExternals[id]?['region'] as String? ?? (_ejComHasData(id) ? 'Antioquia' : null);

  String? _ejComLocation(String id) =>
      _ejComExternals[id]?['location'] as String? ?? (_ejComHasData(id) ? 'Medellín, Antioquia' : null);

  String _ejComName(String id) {
    final ext = _ejComExternals[id];
    if (ext != null) return ext['name']! as String;
    if (_ejComHasData(id)) return nameOf(id);
    for (final u in demoUsers) {
      if (u.id == id) return '${u.firstName} ${u.lastName}';
    }
    return 'Usuario';
  }

  Map<String, dynamic> _ejComAuthor(String id) {
    final ext = _ejComExternals[id];
    if (ext != null) {
      return {
        'userId': id,
        'name': ext['name'],
        'image': null,
        'verified': ext['verified'],
        'role': ext['role'],
        'category': ext['category'],
        'teamName': ext['teamName'],
        'teamLevel': ext['teamLevel'],
      };
    }
    var role = 'athlete';
    for (final u in demoUsers) {
      if (u.id == id) role = u.role == 'Coach' ? 'coach' : 'athlete';
    }
    final myTeams = _ejComTeamsOf(id);
    final team = myTeams.isEmpty ? null : myTeams.first;
    return {
      'userId': id,
      'name': _ejComName(id),
      'image': null,
      'verified': id == demoCoach.id,
      'role': role,
      'category': athleteById(id)?.category,
      'teamName': team?['nameTeam'],
      'teamLevel': team == null ? null : (team['teamId'] == _team1 ? 'regional' : 'club'),
    };
  }

  /// Personas que aparecen en la comunidad (sin los usuarios nuevos del demo).
  List<String> get _ejComPeopleIds => [demoCoach.id, for (final a in athletes) a.id, ..._ejComExternals.keys];

  bool _ejComFollowsId(String a, String b) => _ejComFollows.contains('$a>$b');

  bool _ejComBlockedBetween(String a, String b) =>
      _ejComBlocks.containsKey('$a>$b') || _ejComBlocks.containsKey('$b>$a');

  int _ejComFollowersOf(String id) =>
      (_ejComBaseFollowers[id] ?? 0) + _ejComFollows.where((e) => e.endsWith('>$id')).length;

  int _ejComFollowingOf(String id) =>
      (_ejComBaseFollowing[id] ?? 0) + _ejComFollows.where((e) => e.startsWith('$id>')).length;

  Map<String, dynamic> _ejComPerson(String id) => {
        'person': _ejComAuthor(id),
        'followers': _ejComFollowersOf(id),
        'isFollowing': _ejComFollowsId(_me, id),
        'followsMe': _ejComFollowsId(id, _me),
      };

  bool _ejComPersonMatches(String id, String q) {
    final f = _ejComFold(q.replaceFirst(RegExp(r'^[@#]'), ''));
    if (f.isEmpty) return true;
    final a = _ejComAuthor(id);
    return [a['name'], a['teamName'], a['category'], _ejComLocation(id)]
        .whereType<String>()
        .any((s) => _ejComFold(s).contains(f));
  }

  List<Map<String, dynamic>> _ejComPeople(String q, {int max = 30}) {
    final ids = _ejComPeopleIds
        .where((id) => id != _me && !_ejComBlockedBetween(_me, id) && _ejComPersonMatches(id, q))
        .toList()
      ..sort((a, b) {
        // Sugerencias: primero a quienes aún no sigues, luego por seguidores.
        final fa = _ejComFollowsId(_me, a) ? 1 : 0;
        final fb = _ejComFollowsId(_me, b) ? 1 : 0;
        if (q.trim().isEmpty && fa != fb) return fa - fb;
        return _ejComFollowersOf(b) - _ejComFollowersOf(a);
      });
    return ids.take(max).map(_ejComPerson).toList();
  }

  Map<String, dynamic> _ejComProfile(String id) => {
        'author': _ejComAuthor(id),
        'location': _ejComLocation(id),
        'followers': _ejComFollowersOf(id),
        'following': _ejComFollowingOf(id),
        'posts': _ejComPosts.where((p) => p['authorId'] == id && _ejComCanView(p)).length,
        'isFollowing': _ejComFollowsId(_me, id),
        'isMe': id == _me,
        'blocked': _ejComBlocks.containsKey('$_me>$id'),
        'canBlock': id != _me,
      };

  // ════════════════════════════════════════════════════════════════════
  // Publicaciones
  // ════════════════════════════════════════════════════════════════════

  bool _ejComCanView(Map<String, dynamic> p) {
    final author = p['authorId'] as String;
    if (author == _me) return true;
    if (_ejComBlockedBetween(_me, author)) return false;
    return switch (p['audience']) {
      'global' || 'national' => true,
      'regional' => _ejComRegion(_me) != null && _ejComRegion(_me) == p['region'],
      'team' => _ejComTeamsOf(_me).any((t) => t['teamId'] == p['teamId']),
      _ => _ejComFollowsId(_me, author),
    };
  }

  String _ejComAudienceLabel(Map<String, dynamic> p) => switch (p['audience']) {
        'global' => 'Global',
        'national' => 'Colombia',
        'regional' => (p['region'] as String?) ?? 'Regional',
        'team' => (teamById('${p['teamId']}')?['nameTeam'] as String?) ?? 'Mi equipo',
        _ => 'Seguidores',
      };

  (Map<String, int>, int, String?) _ejComCounts(Map<String, dynamic> x) {
    final counts = Map<String, int>.from(x['base'] as Map);
    final by = x['by'] as Map<String, String>;
    for (final e in by.entries) {
      if (_ejComBlockedBetween(_me, e.key)) continue;
      counts[e.value] = (counts[e.value] ?? 0) + 1;
    }
    counts.removeWhere((_, v) => v <= 0);
    return (counts, counts.values.fold(0, (a, b) => a + b), by[_me]);
  }

  List<Map<String, dynamic>> _ejComVisibleComments(Map<String, dynamic> p) => [
        for (final c in p['comments'] as List<Map<String, dynamic>>)
          if (!_ejComBlockedBetween(_me, c['authorId'] as String)) c,
      ];

  List<Map<String, dynamic>> _ejComMentions(List<String> ids) =>
      [for (final id in ids) {'userId': id, 'name': _ejComName(id)}];

  Map<String, dynamic> _ejComPostJson(Map<String, dynamic> p) {
    final (counts, total, mine) = _ejComCounts(p);
    final author = p['authorId'] as String;
    return {
      'postId': p['id'],
      'author': _ejComAuthor(author),
      'text': p['text'],
      'audience': p['audience'],
      'audienceLabel': _ejComAudienceLabel(p),
      'teamId': p['teamId'],
      'images': <Object>[],
      'reactions': counts,
      'reactionCount': total,
      'myReaction': mine,
      'commentCount': _ejComVisibleComments(p).length,
      'mine': author == _me,
      'hidden': false,
      'hiddenReason': null,
      'followingAuthor': _ejComFollowsId(_me, author),
      'saved': (p['saves'] as Set<String>).contains(_me),
      'mentions': _ejComMentions(p['mentions'] as List<String>),
      'createdAt': _ejComIsoUtc(p['createdAt'] as DateTime),
      'updatedAt': p['updatedAt'] == null ? null : _ejComIsoUtc(p['updatedAt'] as DateTime),
    };
  }

  Map<String, dynamic> _ejComCommentJson(Map<String, dynamic> p, Map<String, dynamic> c) {
    final (counts, total, mine) = _ejComCounts(c);
    final author = c['authorId'] as String;
    return {
      'commentId': c['id'],
      'author': _ejComAuthor(author),
      'text': c['text'],
      'createdAt': _ejComIsoUtc(c['createdAt'] as DateTime),
      'mine': author == _me,
      'canDelete': author == _me || p['authorId'] == _me,
      'reactions': counts,
      'reactionCount': total,
      'myReaction': mine,
      'parentCommentId': c['parentId'],
      'replyToUserId': c['replyToUserId'],
      'replyToName': c['replyToUserId'] == null ? null : _ejComName(c['replyToUserId'] as String),
      'mentions': _ejComMentions(c['mentions'] as List<String>),
    };
  }

  Map<String, dynamic>? _ejComPostById(String id) {
    for (final p in _ejComPosts) {
      if (p['id'] == id) return p;
    }
    return null;
  }

  (Map<String, dynamic>, Map<String, dynamic>)? _ejComCommentById(String id) {
    for (final p in _ejComPosts) {
      for (final c in p['comments'] as List<Map<String, dynamic>>) {
        if (c['id'] == id) return (p, c);
      }
    }
    return null;
  }

  /// Menciones válidas: ids conocidos cuyo "@Nombre" está en el texto.
  List<String> _ejComMentionIds(Object? raw, String text) {
    final ids = raw is List ? raw.map((e) => '$e').toList() : <String>[];
    final lower = text.toLowerCase();
    return ids.where((id) => lower.contains('@${_ejComName(id).toLowerCase()}')).toSet().toList();
  }

  bool _ejComHasTag(Map<String, dynamic> p, String tag) {
    final f = _ejComFold(tag.replaceFirst('#', ''));
    return _ejComTags(p['text'] as String).any((t) => _ejComFold(t) == f);
  }

  /// Ordena (más recientes primero), aplica "before" y "limit", y arma la página.
  Map<String, dynamic> _ejComPage(Iterable<Map<String, dynamic>> source, http.BaseRequest req,
      {String itemsKey = 'items'}) {
    final before = DateTime.tryParse(_q(req, 'before'));
    final limit = int.tryParse(_q(req, 'limit')) ?? 15;
    final list = source
        .where((p) => before == null || (p['createdAt'] as DateTime).isBefore(before))
        .toList()
      ..sort((a, b) => (b['createdAt'] as DateTime).compareTo(a['createdAt'] as DateTime));
    final page = list.take(limit).toList();
    final more = list.length > limit;
    return {
      itemsKey: page.map(_ejComPostJson).toList(),
      'nextBefore': more && page.isNotEmpty ? _ejComIsoUtc(page.last['createdAt'] as DateTime) : null,
    };
  }

  List<Map<String, dynamic>> _ejComTagStats(bool Function(String key) keep) {
    final weekAgo = _now.subtract(const Duration(days: 7));
    final stats = <String, Map<String, dynamic>>{};
    for (final p in _ejComPosts.where(_ejComCanView)) {
      for (final t in _ejComTags(p['text'] as String)) {
        final key = _ejComFold(t);
        if (!keep(key)) continue;
        final s = stats.putIfAbsent(key, () => {'tag': t, 'key': key, 'posts': 0, 'week': 0});
        s['posts'] = (s['posts'] as int) + 1;
        if ((p['createdAt'] as DateTime).isAfter(weekAgo)) s['week'] = (s['week'] as int) + 1;
      }
    }
    return stats.values.toList()
      ..sort((a, b) {
        final w = (b['week'] as int) - (a['week'] as int);
        return w != 0 ? w : (b['posts'] as int) - (a['posts'] as int);
      });
  }

  // ════════════════════════════════════════════════════════════════════
  // Perfil "about"
  // ════════════════════════════════════════════════════════════════════

  bool _ejComCanSee(String owner, Object? vis) {
    if (owner == _me) return true;
    if (_ejComBlockedBetween(_me, owner)) return false;
    return switch (vis) {
      'followers' => _ejComFollowsId(_me, owner),
      'team' => _ejComShareTeam(owner, _me),
      'private' => false,
      _ => true,
    };
  }

  Map<String, dynamic> _ejComAboutOf(String id) => _ejComAbout.putIfAbsent(
      id,
      () => {
            'intro': <String, dynamic>{'visibility': 'public'},
            'items': <Map<String, dynamic>>[],
          });

  Map<String, dynamic> _ejComAboutJson(String id) {
    final isMe = id == _me;
    final a = _ejComAbout[id] ?? _ejComAboutOf(id);
    final intro = Map<String, dynamic>.from(a['intro'] as Map);
    final vis = intro['visibility'] ?? 'public';
    Map<String, dynamic>? introOut;
    if (isMe) {
      introOut = intro;
    } else if (_ejComCanSee(id, vis)) {
      introOut = Map.of(intro)..remove('visibility');
    }
    List<Map<String, dynamic>> items(String kind) => [
          for (final it in a['items'] as List<Map<String, dynamic>>)
            if (it['kind'] == kind && _ejComCanSee(id, it['visibility']))
              isMe ? it : (Map.of(it)..remove('visibility')),
        ];
    Map<String, dynamic>? athletesOut;
    final ath = a['athletes'] as Map<String, dynamic>?;
    if (ath != null && (isMe || _ejComCanSee(id, ath['visibility']))) {
      final all = ath['items'] as List<Map<String, dynamic>>;
      final hidden = ath['hidden'] as Set<String>;
      final shown = all.where((x) => !hidden.contains(x['achievementId'])).toList();
      int count(String medal) => shown.where((x) => x['medal'] == medal).length;
      athletesOut = {
        if (isMe) 'visibility': ath['visibility'],
        'gold': count('oro'),
        'silver': count('plata'),
        'bronze': count('bronce'),
        'tournaments': shown.map((x) => x['tournament']).toSet().length,
        'items': [
          for (final x in isMe ? all : shown) {...x, 'hidden': hidden.contains(x['achievementId'])},
        ],
      };
    }
    return {
      'userId': id,
      'isMe': isMe,
      'intro': introOut,
      'achievements': items('achievement'),
      'experience': items('experience'),
      'athletes': athletesOut,
    };
  }

  Map<String, dynamic> _ejComItemFromBody(String id, Map<String, dynamic>? b) {
    final kind = '${b?['kind'] ?? 'achievement'}';
    return {
      'itemId': id,
      'kind': kind,
      'category': kind == 'achievement' ? (b?['category'] ?? 'title') : null,
      'title': '${b?['title'] ?? ''}'.trim(),
      'organization': b?['organization'],
      'place': b?['place'],
      'description': b?['description'],
      'startYear': b?['startYear'],
      'endYear': kind == 'achievement' ? null : b?['endYear'],
      'visibility': b?['visibility'] ?? 'public',
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // Semilla
  // ════════════════════════════════════════════════════════════════════

  void _ejComSeed() {
    if (_ejComSeeded) return;
    _ejComSeeded = true;

    final c = demoCoach.id;
    final a = demoAthlete.id;
    final v = athletes[1].id; // Valentina Ríos BC2
    final mt = athletes[2].id; // Mateo Gómez BC3
    final l = athletes[3].id; // Lucía Herrera BC4
    final s = athletes[4].id; // Santiago Morales BC2
    final ca = athletes[5].id; // Camila Torres BC1

    // ── Seguidores ────────────────────────────────────────────────────
    for (final (x, y) in [
      (c, _ejComE1), (c, _ejComE4), (c, a), (c, v), (c, mt), (c, l), (c, s), (c, ca), //
      (a, c), (a, _ejComE2), (a, _ejComE3), (a, v), (a, mt),
      (v, c), (v, a), (mt, c), (mt, _ejComE3), (l, c), (s, c), (ca, c), (ca, a),
      (_ejComE1, c), (_ejComE2, a), (_ejComE3, c), (_ejComE3, mt), (_ejComE4, c),
    ]) {
      _ejComFollows.add('$x>$y');
    }

    // ── Publicaciones ─────────────────────────────────────────────────
    var cn = 0;
    Map<String, dynamic> com(String author, Duration ago, String text,
            {String? parent, String? replyTo, List<String> mentions = const [], Map<String, int> base = const {}, Map<String, String> by = const {}}) =>
        {
          'id': 'ejcom-c-${(++cn).toString().padLeft(3, '0')}',
          'authorId': author,
          'text': text,
          'parentId': parent,
          'replyToUserId': replyTo,
          'mentions': [...mentions],
          'base': {...base},
          'by': <String, String>{...by},
          'createdAt': _now.subtract(ago),
        };
    var pn = 0;
    void post(String author, Duration ago, String audience, String text,
        {String? teamId,
        List<String> mentions = const [],
        Map<String, int> base = const {},
        Map<String, String> by = const {},
        Set<String> saves = const {},
        List<Map<String, dynamic>> Function(String id)? comments}) {
      final id = 'ejcom-post-${(++pn).toString().padLeft(2, '0')}';
      _ejComPosts.add({
        'id': id,
        'authorId': author,
        'text': text,
        'audience': audience,
        'teamId': teamId,
        'region': _ejComRegion(author),
        'mentions': [...mentions],
        'base': {...base},
        'by': <String, String>{...by},
        'saves': <String>{...saves},
        'comments': comments == null ? <Map<String, dynamic>>[] : comments(id),
        'createdAt': _now.subtract(ago),
        'updatedAt': null,
      });
    }

    const h = Duration(hours: 1);
    const d = Duration(days: 1);

    post(c, h * 2, 'team',
        'Recordatorio para el equipo: el sábado concentración a las 7:30 a. m. en el coliseo de la Unidad Deportiva. '
        'Traigan rampas y canaletas revisadas. Trabajaremos parciales de cierre y bola blanca a 8 m. 💪 #BocciaAntioquia #Concentración',
        teamId: _team1,
        base: {'like': 2, 'strength': 1},
        by: {a: 'strength', v: 'like', l: 'like'},
        comments: (_) => [
              com(l, const Duration(hours: 1, minutes: 20), '¡Listo profe! Ya revisé la canaleta.'),
              com(mt, const Duration(minutes: 40), '¿Llevamos también las bolas de entreno o solo las de competencia?'),
            ]);

    post(a, h * 5, 'national',
        '¡Medalla de oro en el Campeonato Nacional en BC1! 🥇 Gracias a @Carla Entrenadora por cada sesión de las 6 a. m. '
        'y a mi familia por acompañarme en todo el proceso. Esto apenas empieza. #Nacional2026 #BC1',
        mentions: [c],
        base: {'like': 31, 'clap': 18, 'fire': 9, 'strength': 6},
        by: {c: 'clap', v: 'fire', _ejComE1: 'clap', _ejComE2: 'like'},
        saves: {c},
        comments: (id) {
          final c1 = com(_ejComE1, h * 4, '¡Felicitaciones, Andrés! Gran trabajo de todo el proceso de Antioquia.', base: {'like': 3});
          final c2 = com(c, h * 4 - const Duration(minutes: 30), 'Orgullosa de ti. Ahora a preparar el Panamericano 🎯',
              base: {'like': 5}, by: {a: 'like'});
          final c3 = com(a, h * 3, '¡Gracias profe! Vamos con toda.', parent: c2['id'] as String, replyTo: c);
          final c4 = com(_ejComE2, h * 2, '¡Qué final tan buena! Felicitaciones 👏');
          return [c1, c2, c3, c4];
        });

    post(_ejComE4, h * 9, 'global',
        'Convocatoria abierta: concentración de la Selección Colombia de Boccia rumbo a los Parapanamericanos Juveniles. '
        'Las ligas pueden postular deportistas BC1 a BC4 hasta el 20 de diciembre. Requisitos: clasificación funcional vigente '
        'y estar en el ranking nacional 2026. #Convocatoria #SeleccionColombia #Boccia',
        base: {'like': 54, 'clap': 22, 'fire': 11},
        by: {_ejComE1: 'clap', _ejComE3: 'fire'},
        saves: {c},
        comments: (_) {
          final q = com(c, h * 8, '¿La postulación se hace por la liga o directamente con la federación?');
          return [
            q,
            com(_ejComE4, h * 7, 'Por la liga, @Carla Entrenadora. Cada liga envía el formulario con el aval de su presidente.',
                parent: q['id'] as String, replyTo: c, mentions: [c], base: {'like': 4}),
            com(_ejComE3, h * 6, 'Ya hablé con mi liga, ¡ojalá quede! 🤞'),
          ];
        });

    post(_ejComE1, d + h * 3, 'national',
        'Ejercicio de la semana para BC3: «reloj de precisión». Coloquen 6 objetivos a 3, 5 y 7 m formando un reloj. '
        'El deportista indica la hora y el operador de rampa solo puede ajustar sin hablar. Registren efectividad por distancia '
        'y comparen la semana siguiente. ¿Alguien lo ha probado con canaleta corta? #EjercicioDeLaSemana #BC3 #Precisión',
        base: {'like': 19, 'precision': 14, 'clap': 4},
        by: {c: 'precision', mt: 'precision'},
        saves: {c, mt},
        comments: (_) => [
              com(mt, d, 'Lo probé ayer: a 7 m me cuesta más, pero se nota la mejora en la comunicación con mi operadora.'),
              com(c, h * 20, 'Lo vamos a meter en el microciclo de la próxima semana. ¡Gracias por compartir, Héctor!',
                  by: {_ejComE1: 'like'}),
            ]);

    post(v, d + h * 6, 'regional',
        'Primer entreno después del Nacional. Bajé la tensión en el agarre y por fin la bola de aproximación se queda donde quiero 🎯 #BC2 #Entrenamiento',
        base: {'like': 8, 'precision': 3},
        by: {c: 'like', a: 'fire'});

    post(_ejComE2, d * 2, 'global',
        'Resultados de la Copa Bogotá BC4 🏆\n1.º Daniela Pardo (Club Paraboccia Bogotá)\n2.º Felipe Rincón (Liga de Cundinamarca)\n'
        '3.º Laura Becerra (Liga de Boyacá)\nLa final terminó 4-3 con el último lanzamiento pegado al jack. ¡Gracias a todos los que vinieron a apoyar! '
        '#CopaBogota #BC4 #Resultados',
        base: {'like': 41, 'clap': 17, 'fire': 8},
        by: {a: 'clap', l: 'like'},
        comments: (_) => [
              com(a, d + h * 20, '¡Felicitaciones, Daniela! Qué final.'),
              com(l, d + h * 18, 'Te vi en el streaming, ¡tremendo último lanzamiento! Nos vemos en el Nacional BC4 💪'),
            ]);

    post(c, d * 2 + h * 4, 'global',
        'Consejo para entrenadores: antes de una evaluación de fuerza, hagan 10 minutos de calentamiento con lanzamientos libres a '
        'distintas distancias. En nuestro grupo la dispersión bajó casi un 15 % cuando el deportista calienta bien. '
        '¿Ustedes cómo estructuran el calentamiento? #ConsejoDeEntrenador #Boccia',
        base: {'like': 27, 'clap': 9, 'precision': 5},
        by: {_ejComE1: 'clap', _ejComE4: 'like', v: 'like'},
        saves: {_ejComE1},
        comments: (_) => [
              com(_ejComE1, d * 2, 'Nosotros: 5 min de movilidad, 10 lanzamientos libres y 6 a objetivo. Coincido totalmente.',
                  base: {'like': 2}),
              com(_ejComE4, d * 2 - h * 2, 'Excelente dato. Si lo tienen registrado en la app, sería bueno presentarlo en el próximo clínic.'),
            ]);

    post(mt, d * 3, 'followers',
        'Practicando señales nuevas con mi operadora de rampa. Menos palabras, más precisión. #BC3 #Rampa',
        base: {'like': 6, 'strength': 2},
        by: {c: 'strength', _ejComE3: 'like'});

    post(_ejComE3, d * 4, 'national',
        'Reto de precisión: 10 lanzamientos al cuadro de 50 cm a 6 m. Yo hice 7/10. ¿Quién lo supera? '
        'Publiquen su resultado con #RetoBoccia. @Mateo Gómez te reto 😄 #BC3',
        mentions: [mt],
        base: {'like': 22, 'precision': 12, 'fire': 6},
        by: {mt: 'fire', a: 'precision'},
        saves: {a},
        comments: (_) => [
              com(mt, d * 4 - h * 2, 'Acepto el reto 😤 Mañana subo mi resultado.', base: {'fire': 3}),
              com(a, d * 3, 'Yo hice 6/10 en BC1 con lanzamiento a mano. ¡Buen reto!'),
            ]);

    post(l, d * 5, 'team',
        'Gracias, equipo, por la paciencia en la sesión de hoy. La silla nueva ya quedó ajustada y lista para el regional ♿💪 #BC4',
        teamId: _team1,
        base: {'like': 4},
        by: {c: 'like', a: 'strength', v: 'like'});

    post(_ejComE1, d * 6, 'global',
        'Taller virtual gratuito para entrenadores: «Planificación del microciclo competitivo en boccia». Jueves 7:00 p. m. '
        'Veremos cargas, VPM y cómo ajustar la semana según el bienestar del deportista. Cupos limitados. '
        '#FormacionEntrenadores #Planificación',
        base: {'like': 38, 'clap': 6},
        by: {c: 'like', _ejComE4: 'clap'},
        saves: {c},
        comments: (_) => [com(c, d * 6 - h * 3, '¡Inscrita! Llevo preguntas sobre la semana de tapering.')]);

    post(c, d * 8, 'national',
        'Orgullosa del equipo Boccia Antioquia en el Campeonato Nacional 2026: 2 oros, 1 plata y 2 bronces 🏆 '
        'Felicitaciones a @Andrés Atleta, @Valentina Ríos, @Mateo Gómez y @Lucía Herrera. ¡Gracias a las familias y a los operadores de rampa! '
        '#Nacional2026 #BocciaAntioquia',
        mentions: [a, v, mt, l],
        base: {'like': 63, 'clap': 29, 'fire': 12, 'strength': 7},
        by: {a: 'clap', v: 'like', mt: 'fire', l: 'clap', _ejComE1: 'clap', _ejComE4: 'like'},
        comments: (_) => [
              com(_ejComE4, d * 8 - h * 2, 'Gran trabajo, Carla. Antioquia sigue creciendo.', base: {'like': 6}),
              com(v, d * 7, '¡Gracias profe! Vamos por más en 2027.'),
              com(s, d * 7 - h * 5, 'El próximo año quiero estar en esa lista 💪', by: {c: 'strength'}),
            ]);

    post(ca, d * 10, 'global',
        'Mi primer torneo regional en BC1. No gané, pero aprendí muchísimo sobre manejar los nervios en el último parcial. '
        '¡Gracias a todos por los mensajes! #BC1 #PrimerTorneo',
        base: {'like': 15, 'strength': 8, 'clap': 5},
        by: {c: 'strength', a: 'clap', _ejComE2: 'like'},
        comments: (_) => [
              com(_ejComE2, d * 9, 'El primero es el más difícil. ¡Sigue así, Camila!'),
            ]);

    post(_ejComE2, d * 12, 'regional',
        'Entreno abierto el domingo en el coliseo El Salitre para deportistas BC4 de Bogotá. ¡Los esperamos! #BC4',
        base: {'like': 9});

    // ── Perfiles "about" ──────────────────────────────────────────────
    var itn = 0;
    Map<String, dynamic> item(String kind, String title,
            {String category = 'title', String? org, String? place, String? desc, int? start, int? end, String vis = 'public'}) =>
        {
          'itemId': 'ejcom-item-${(++itn).toString().padLeft(3, '0')}',
          'kind': kind,
          'category': kind == 'achievement' ? category : null,
          'title': title,
          'organization': org,
          'place': place,
          'description': desc,
          'startYear': start,
          'endYear': end,
          'visibility': vis,
        };

    _ejComAbout[c] = {
      'intro': <String, dynamic>{
        'headline': 'Entrenadora de boccia de alto rendimiento · Boccia Antioquia',
        'bio': 'Acompaño a deportistas BC1 a BC4 desde la iniciación hasta la selección nacional. '
            'Me apasiona la planificación por microciclos y medir para decidir: fuerza, dirección y bienestar.',
        'yearsExperience': 9,
        'education': 'Licenciada en Educación Física · Universidad de Antioquia',
        'languages': 'Español, inglés',
        'otherRoles': 'Clasificadora funcional nacional en formación',
        'visibility': 'public',
      },
      'items': <Map<String, dynamic>>[
        item('achievement', 'Campeonato Nacional por equipos — Boccia Antioquia',
            category: 'title', org: 'Federación Colombiana de Boccia', place: 'Bogotá', start: 2026),
        item('achievement', 'Entrenadora del año',
            category: 'award', org: 'Liga de Boccia de Antioquia', place: 'Medellín', start: 2025),
        item('achievement', 'Curso de entrenadores nivel 2',
            category: 'certification', org: 'BISFed', place: 'Virtual', start: 2024),
        item('experience', 'Entrenadora principal',
            org: 'Boccia Antioquia', place: 'Medellín', start: 2019,
            desc: 'Dirección técnica del equipo departamental: planificación anual, evaluaciones y competencias nacionales.'),
        item('experience', 'Entrenadora asistente', org: 'Selección Colombia de Boccia', place: 'Bogotá', start: 2022, end: 2023),
        item('experience', 'Preparadora física', org: 'Indeportes Antioquia', place: 'Medellín', start: 2016, end: 2019,
            vis: 'followers'),
      ],
      'athletes': <String, dynamic>{
        'visibility': 'public',
        'hidden': <String>{'ejcom-ath-06'},
        'items': <Map<String, dynamic>>[
          for (final (i, x) in [
            (a, 'Campeonato Nacional de Boccia 2026', 'nacional', 'oro', 1, 'BC1', 'Individual', 'Bogotá', d * 9),
            (v, 'Campeonato Nacional de Boccia 2026', 'nacional', 'plata', 2, 'BC2', 'Individual', 'Bogotá', d * 9),
            (mt, 'Campeonato Nacional de Boccia 2026', 'nacional', 'bronce', 3, 'BC3', 'Parejas', 'Bogotá', d * 9),
            (l, 'Juegos Departamentales de Antioquia', 'regional', 'oro', 1, 'BC4', 'Individual', 'Rionegro', d * 60),
            (s, 'Copa Antioquia de Boccia', 'regional', 'bronce', 3, 'BC2', 'Individual', 'Medellín', d * 120),
            (ca, 'Torneo Regional Paisa', 'regional', 'participacion', null, 'BC1', 'Individual', 'Envigado', d * 10),
          ].indexed)
            {
              'achievementId': 'ejcom-ath-${(i + 1).toString().padLeft(2, '0')}',
              'athleteId': x.$1,
              'athleteName': _ejComName(x.$1),
              'athleteImage': null,
              'tournament': x.$2,
              'eventDate': _iso(_day(_now.subtract(x.$9))),
              'level': x.$3,
              'medal': x.$4,
              'position': x.$5,
              'category': x.$6,
              'modality': x.$7,
              'location': x.$8,
              'teamName': 'Boccia Antioquia',
              'otherCoaches': <String>[],
            },
        ],
      },
    };

    _ejComAbout[a] = {
      'intro': <String, dynamic>{
        'headline': 'Atleta BC1 · Boccia Antioquia · Campeón nacional 2026',
        'bio': 'Juego boccia desde 2022. Me gusta el lanzamiento largo y las jugadas de cierre. '
            'Mi meta: representar a Colombia en los Parapanamericanos.',
        'yearsExperience': 4,
        'languages': 'Español',
        'visibility': 'public',
      },
      'items': <Map<String, dynamic>>[
        item('achievement', 'Campeón nacional BC1 individual',
            category: 'gold', org: 'Campeonato Nacional de Boccia', place: 'Bogotá', start: 2026),
        item('achievement', 'Subcampeón BC1', category: 'silver', org: 'Juegos Departamentales', place: 'Rionegro', start: 2025),
        item('achievement', 'Tercer puesto BC1', category: 'bronze', org: 'Copa Antioquia', place: 'Medellín', start: 2024),
        item('experience', 'Atleta BC1', org: 'Boccia Antioquia', place: 'Medellín', start: 2022),
      ],
    };

    _ejComAbout[v] = {
      'intro': <String, dynamic>{
        'headline': 'Atleta BC2 · Boccia Antioquia y Selección Juvenil',
        'bio': 'Estudiante de psicología y deportista BC2. Trabajo la concentración tanto como la técnica.',
        'yearsExperience': 3,
        'visibility': 'public',
      },
      'items': <Map<String, dynamic>>[
        item('achievement', 'Subcampeona nacional BC2', category: 'silver', org: 'Campeonato Nacional de Boccia', place: 'Bogotá', start: 2026),
        item('experience', 'Atleta BC2', org: 'Selección Juvenil de Antioquia', place: 'Medellín', start: 2024),
      ],
    };

    _ejComAbout[_ejComE1] = {
      'intro': <String, dynamic>{
        'headline': 'Entrenador · Liga Vallecaucana de Boccia',
        'bio': 'Formador de entrenadores y deportistas en el Valle del Cauca. Comparto ejercicios cada semana.',
        'yearsExperience': 14,
        'education': 'Especialista en Entrenamiento Deportivo · Universidad del Valle',
        'otherRoles': 'Instructor de cursos de entrenadores',
        'visibility': 'public',
      },
      'items': <Map<String, dynamic>>[
        item('achievement', 'Entrenador de la Selección Colombia en el Mundial', category: 'award', org: 'BISFed', place: 'Póvoa de Varzim', start: 2022),
        item('experience', 'Entrenador principal', org: 'Liga Vallecaucana de Boccia', place: 'Cali', start: 2012),
      ],
    };

    _ejComAbout[_ejComE4] = {
      'intro': <String, dynamic>{
        'headline': 'Entrenadora nacional · Selección Colombia de Boccia',
        'bio': 'Coordino las concentraciones de la selección y el programa de talentos juveniles.',
        'yearsExperience': 18,
        'languages': 'Español, inglés, portugués',
        'visibility': 'public',
      },
      'items': <Map<String, dynamic>>[
        item('achievement', 'Entrenadora certificada nivel 3', category: 'certification', org: 'BISFed', start: 2019),
        item('experience', 'Entrenadora nacional', org: 'Federación Colombiana de Boccia', place: 'Bogotá', start: 2018),
      ],
    };

    _ejComAbout[_ejComE2] = {
      'intro': <String, dynamic>{
        'headline': 'Atleta BC4 · Club Paraboccia Bogotá',
        'bio': 'Campeona de la Copa Bogotá 2026. Ingeniera de sistemas y amante del boccia.',
        'yearsExperience': 6,
        'visibility': 'public',
      },
      'items': <Map<String, dynamic>>[
        item('achievement', 'Campeona Copa Bogotá BC4', category: 'gold', org: 'Liga de Boccia de Bogotá', place: 'Bogotá', start: 2026),
      ],
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // Rutas
  // ════════════════════════════════════════════════════════════════════

  Map<String, _Handler> ejComunidadRoutes() {
    _ejComSeed();
    return {
      // ── Feed ──
      'GET /v1/feed': (req, body, m) {
        final filter = _q(req, 'filter');
        final authorId = _q(req, 'authorId');
        final tag = _q(req, 'tag');
        final teamId = _q(req, 'teamId');
        final src = _ejComPosts.where((p) {
          if (!_ejComCanView(p)) return false;
          if (authorId.isNotEmpty) return p['authorId'] == authorId;
          if (tag.isNotEmpty) return _ejComHasTag(p, tag);
          return switch (filter) {
            'following' => _ejComFollowsId(_me, p['authorId'] as String),
            'saved' => (p['saves'] as Set<String>).contains(_me),
            'team' => p['audience'] == 'team' && (teamId.isEmpty || p['teamId'] == teamId),
            'regional' => p['audience'] == 'regional',
            'national' => p['audience'] == 'national',
            'global' => p['audience'] == 'global',
            _ => true,
          };
        });
        return _ejComPage(src, req);
      },
      'GET /v1/feed/posts/([^/]+)': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null || !_ejComCanView(p)) return _ejComNotFound('La publicación no existe o no la puedes ver.');
        return _ejComPostJson(p);
      },
      'GET /v1/feed/compose-options': (req, body, m) {
        final hasData = _ejComHasData(_me);
        return {
          'countryCode': hasData ? 'CO' : null,
          'countryName': hasData ? 'Colombia' : null,
          'subdivisionCode': hasData ? 'CO-ANT' : null,
          'subdivisionName': hasData ? 'Antioquia' : null,
          'followers': _ejComFollowersOf(_me),
          'teams': [
            for (final t in _ejComTeamsOf(_me))
              {
                'teamId': t['teamId'],
                'name': t['nameTeam'],
                'level': t['teamId'] == _team1 ? 'regional' : 'club',
                'members': (members[t['teamId']]?.length ?? 0) + 1,
              },
          ],
        };
      },
      'POST /v1/feed/posts': (req, body, m) {
        final text = '${body?['text'] ?? ''}'.trim();
        if (text.isEmpty) return _Status(400, {'success': false, 'message': 'Escribe algo para publicar.'});
        final audience = '${body?['audience'] ?? 'followers'}';
        var teamId = body?['teamId'] as String?;
        if (audience == 'team') {
          final mine = _ejComTeamsOf(_me);
          if (mine.isEmpty) return _Status(400, {'success': false, 'message': 'No perteneces a ningún equipo.'});
          if (teamId == null || !mine.any((t) => t['teamId'] == teamId)) teamId = mine.first['teamId'] as String;
        } else {
          teamId = null;
        }
        final p = <String, dynamic>{
          'id': _newId('ejcom0p'),
          'authorId': _me,
          'text': text,
          'audience': audience,
          'teamId': teamId,
          'region': _ejComRegion(_me),
          'mentions': _ejComMentionIds(body?['mentions'], text),
          'base': <String, int>{},
          'by': <String, String>{},
          'saves': <String>{},
          'comments': <Map<String, dynamic>>[],
          'createdAt': DateTime.now(),
          'updatedAt': null,
        };
        _ejComPosts.add(p);
        return _ejComPostJson(p);
      },
      'PUT /v1/feed/posts/([^/]+)': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null || p['authorId'] != _me) return _ejComNotFound('No puedes editar esta publicación.');
        final text = '${body?['text'] ?? p['text']}'.trim();
        p['text'] = text;
        final audience = body?['audience'] as String?;
        if (audience != null) {
          p['audience'] = audience;
          if (audience == 'team') {
            final mine = _ejComTeamsOf(_me);
            final want = body?['teamId'] as String?;
            p['teamId'] = want != null && mine.any((t) => t['teamId'] == want)
                ? want
                : (p['teamId'] ?? (mine.isEmpty ? null : mine.first['teamId']));
          } else {
            p['teamId'] = null;
          }
        }
        p['mentions'] = _ejComMentionIds(body?['mentions'], text);
        p['updatedAt'] = DateTime.now();
        return _ejComPostJson(p);
      },
      'DELETE /v1/feed/posts/([^/]+)': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null || p['authorId'] != _me) return _ejComNotFound('No puedes borrar esta publicación.');
        _ejComPosts.remove(p);
        return true;
      },
      'POST /v1/feed/posts/([^/]+)/reaction': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null) return _ejComNotFound('La publicación ya no existe.');
        final by = p['by'] as Map<String, String>;
        final kind = body?['kind'] as String?;
        kind == null ? by.remove(_me) : by[_me] = kind;
        final (counts, total, mine) = _ejComCounts(p);
        return {'myReaction': mine, 'reactionCount': total, 'reactions': counts};
      },
      'POST /v1/feed/posts/([^/]+)/report': (req, body, m) => _ejComOk(true, 'Gracias por avisarnos. Lo revisaremos.'),
      'POST /v1/feed/posts/([^/]+)/save': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null) return _ejComNotFound('La publicación ya no existe.');
        (p['saves'] as Set<String>).add(_me);
        return _ejComOk(true, 'Publicación guardada.');
      },
      'DELETE /v1/feed/posts/([^/]+)/save': (req, body, m) {
        (_ejComPostById(m.group(1)!)?['saves'] as Set<String>?)?.remove(_me);
        return _ejComOk(false, 'Se quitó de guardados.');
      },

      // ── Comentarios ──
      'GET /v1/feed/posts/([^/]+)/comments': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null) return <Object>[];
        final list = _ejComVisibleComments(p)
          ..sort((a, b) => (a['createdAt'] as DateTime).compareTo(b['createdAt'] as DateTime));
        return [for (final c in list) _ejComCommentJson(p, c)];
      },
      'POST /v1/feed/posts/([^/]+)/comments': (req, body, m) {
        final p = _ejComPostById(m.group(1)!);
        if (p == null) return _ejComNotFound('La publicación ya no existe.');
        final text = '${body?['text'] ?? ''}'.trim();
        if (text.isEmpty) return _Status(400, {'success': false, 'message': 'Escribe un comentario.'});
        String? parentId;
        String? replyTo;
        final asked = body?['parentCommentId'] as String?;
        if (asked != null) {
          final hit = _ejComCommentById(asked);
          if (hit != null) {
            final target = hit.$2;
            parentId = (target['parentId'] as String?) ?? target['id'] as String;
            replyTo = target['authorId'] as String;
          }
        }
        final c = <String, dynamic>{
          'id': _newId('ejcom0c'),
          'authorId': _me,
          'text': text,
          'parentId': parentId,
          'replyToUserId': replyTo,
          'mentions': _ejComMentionIds(body?['mentions'], text),
          'base': <String, int>{},
          'by': <String, String>{},
          'createdAt': DateTime.now(),
        };
        (p['comments'] as List<Map<String, dynamic>>).add(c);
        return _ejComCommentJson(p, c);
      },
      'DELETE /v1/feed/comments/([^/]+)': (req, body, m) {
        final hit = _ejComCommentById(m.group(1)!);
        if (hit == null) return true;
        final (p, c) = hit;
        if (c['authorId'] != _me && p['authorId'] != _me) return _ejComNotFound('No puedes borrar este comentario.');
        (p['comments'] as List<Map<String, dynamic>>).removeWhere((x) => x['id'] == c['id'] || x['parentId'] == c['id']);
        return true;
      },
      'POST /v1/feed/comments/([^/]+)/reaction': (req, body, m) {
        final hit = _ejComCommentById(m.group(1)!);
        if (hit == null) return _ejComNotFound('El comentario ya no existe.');
        final c = hit.$2;
        final by = c['by'] as Map<String, String>;
        final kind = body?['kind'] as String?;
        kind == null ? by.remove(_me) : by[_me] = kind;
        final (counts, total, mine) = _ejComCounts(c);
        return {'myReaction': mine, 'reactionCount': total, 'reactions': counts};
      },
      'POST /v1/feed/comments/([^/]+)/report': (req, body, m) => _ejComOk(true, 'Gracias por avisarnos. Lo revisaremos.'),

      // ── Etiquetas, menciones y búsqueda ──
      'GET /v1/feed/tags': (req, body, m) {
        final q = _ejComFold(_q(req, 'q').replaceFirst('#', ''));
        final exact = _q(req, 'exact') == 'true';
        if (q.isEmpty) return _ejComTagStats((_) => true).take(8).toList();
        return _ejComTagStats((k) => exact ? k == q : k.startsWith(q)).take(exact ? 1 : 10).toList();
      },
      'GET /v1/feed/mention-suggestions': (req, body, m) {
        final q = _q(req, 'q');
        final list = _ejComPeople(q, max: 50)
          ..sort((a, b) {
            final fa = a['isFollowing'] == true ? 0 : 1;
            final fb = b['isFollowing'] == true ? 0 : 1;
            return fa - fb;
          });
        return list.take(8).toList();
      },
      'GET /v1/feed/search': (req, body, m) {
        final raw = _q(req, 'q').trim();
        final q = _ejComFold(raw.replaceFirst(RegExp(r'^[@#]'), ''));
        final withPosts = _q(req, 'posts') != 'false';
        final out = <String, dynamic>{
          'query': raw,
          'tags': q.isEmpty ? <Object>[] : _ejComTagStats((k) => k.contains(q)).take(6).toList(),
          'people': q.isEmpty ? <Object>[] : _ejComPeople(q, max: 8),
          'posts': <Object>[],
          'nextBefore': null,
        };
        if (withPosts && q.isNotEmpty) {
          final src = _ejComPosts.where((p) =>
              _ejComCanView(p) &&
              (_ejComFold(p['text'] as String).contains(q) ||
                  _ejComFold(_ejComName(p['authorId'] as String)).contains(q)));
          final page = _ejComPage(src, req, itemsKey: 'posts');
          out['posts'] = page['posts'];
          out['nextBefore'] = page['nextBefore'];
        }
        return out;
      },

      // ── Personas, perfil y seguidores ──
      'GET /v1/feed/people': (req, body, m) => _ejComPeople(_q(req, 'q')),
      'GET /v1/feed/users/([^/]+)': (req, body, m) => _ejComProfile(m.group(1)!),
      'POST /v1/feed/users/([^/]+)/follow': (req, body, m) {
        final id = m.group(1)!;
        if (id != _me && !_ejComBlockedBetween(_me, id)) _ejComFollows.add('$_me>$id');
        return _ejComProfile(id);
      },
      'DELETE /v1/feed/users/([^/]+)/follow': (req, body, m) {
        final id = m.group(1)!;
        _ejComFollows.remove('$_me>$id');
        return _ejComProfile(id);
      },
      'GET /v1/feed/users/([^/]+)/(followers|following)': (req, body, m) {
        final id = m.group(1)!;
        final followers = m.group(2) == 'followers';
        final ids = <String>[
          for (final e in _ejComFollows)
            if (followers && e.endsWith('>$id'))
              e.split('>').first
            else if (!followers && e.startsWith('$id>'))
              e.split('>').last,
        ].where((x) => !_ejComBlockedBetween(_me, x)).toList();
        return ids.map(_ejComPerson).toList();
      },
      'POST /v1/feed/users/([^/]+)/block': (req, body, m) {
        final id = m.group(1)!;
        if (id == _me) return _Status(400, {'success': false, 'message': 'No puedes bloquearte.'});
        _ejComBlocks['$_me>$id'] = DateTime.now();
        _ejComFollows
          ..remove('$_me>$id')
          ..remove('$id>$_me');
        return _ejComOk(true, 'Bloqueaste a ${_ejComName(id)}. Ya no verás sus publicaciones.');
      },
      'DELETE /v1/feed/users/([^/]+)/block': (req, body, m) {
        final id = m.group(1)!;
        _ejComBlocks.remove('$_me>$id');
        return _ejComOk(false, 'Desbloqueaste a ${_ejComName(id)}.');
      },
      'GET /v1/feed/blocks': (req, body, m) => [
            for (final e in _ejComBlocks.entries)
              if (e.key.startsWith('$_me>'))
                {'person': _ejComAuthor(e.key.split('>').last), 'blockedAt': _ejComIsoUtc(e.value)},
          ],

      // ── Perfil "about" ──
      'GET /v1/feed/users/([^/]+)/about': (req, body, m) => _ejComAboutJson(m.group(1)!),
      'GET /v1/feed/me/about': (req, body, m) => _ejComAboutJson(_me),
      'PUT /v1/feed/me/about': (req, body, m) {
        final a = _ejComAboutOf(_me);
        String? s(String k) {
          final t = '${body?[k] ?? ''}'.trim();
          return t.isEmpty ? null : t;
        }

        final years = body?['yearsExperience'];
        a['intro'] = <String, dynamic>{
          'headline': s('headline'),
          'bio': s('bio'),
          'yearsExperience': years is num ? years.toInt() : int.tryParse('${years ?? ''}'),
          'education': s('education'),
          'languages': s('languages'),
          'otherRoles': s('otherRoles'),
          'visibility': s('visibility') ?? 'public',
        };
        return _ejComAboutJson(_me);
      },
      'POST /v1/feed/me/about/items': (req, body, m) {
        final it = _ejComItemFromBody(_newId('ejcom0i'), body);
        if ((it['title'] as String).isEmpty) return _Status(400, {'success': false, 'message': 'Escribe un título.'});
        (_ejComAboutOf(_me)['items'] as List<Map<String, dynamic>>).add(it);
        return _ejComAboutJson(_me);
      },
      'PUT /v1/feed/me/about/items/([^/]+)': (req, body, m) {
        final list = _ejComAboutOf(_me)['items'] as List<Map<String, dynamic>>;
        final i = list.indexWhere((x) => x['itemId'] == m.group(1));
        final it = _ejComItemFromBody(m.group(1)!, body);
        i < 0 ? list.add(it) : list[i] = it;
        return _ejComAboutJson(_me);
      },
      'DELETE /v1/feed/me/about/items/([^/]+)': (req, body, m) {
        (_ejComAboutOf(_me)['items'] as List<Map<String, dynamic>>).removeWhere((x) => x['itemId'] == m.group(1));
        return _ejComAboutJson(_me);
      },
      'PUT /v1/feed/me/about/athletes': (req, body, m) {
        final ath = _ejComAboutOf(_me)['athletes'] as Map<String, dynamic>?;
        if (ath != null) ath['visibility'] = body?['visibility'] ?? 'public';
        return _ejComAboutJson(_me);
      },
      'PUT /v1/feed/me/about/athletes/([^/]+)': (req, body, m) {
        final ath = _ejComAboutOf(_me)['athletes'] as Map<String, dynamic>?;
        if (ath != null) {
          final hidden = ath['hidden'] as Set<String>;
          body?['show'] == true ? hidden.remove(m.group(1)) : hidden.add(m.group(1)!);
        }
        return _ejComAboutJson(_me);
      },
    };
  }
}

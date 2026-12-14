// MODO DEMO — datos de ejemplo (LogrosBoccias). No se versiona.
//
// Palmarés (logros) de los atletas de la entrenadora demo y sus boccias
// (ficha, selección de 6 por color, cambios de juego, rendimiento y, en BC3,
// calibración en la rampa). Los usuarios nuevos no tienen datos.
part of 'mock_api.dart';

// ─── Estado ─────────────────────────────────────────────────────────────
bool _ejLbSeeded = false;

/// Logros (cada uno con su `athleteId`).
final _ejAch = <Map<String, dynamic>>[];

/// Bolas por atleta (bocciaBallId → bola, con `points` crudos).
final _ejBalls = <String, List<Map<String, dynamic>>>{};

/// Juego inicial (antes del primer cambio registrado) por atleta.
final _ejInitialSet = <String, Set<String>>{};

/// Cambios de bolas por atleta: {date (DateTime, día), ballId, kind entra|sale}.
final _ejBallLog = <String, List<Map<String, dynamic>>>{};

int _ejLbSeq = 0;
String _ejLbId(String prefix) => _uid(prefix, ++_ejLbSeq);

/// Entrenador anterior (club de Envigado), sin cuenta activa en el demo.
const _ejPrevCoachId = '11111111-1111-1111-1111-0000000000c2';
const _ejPrevCoachName = 'Jorge Mejía';
const _ejPrevClub = 'Club Paraboccia Envigado';

/// Ciudades del catálogo (DIVIPOLA o país) usadas en los ejemplos.
const _ejPlaces = {
  '05001': 'Medellín, Antioquia',
  '05266': 'Envigado, Antioquia',
  '05615': 'Rionegro, Antioquia',
  '11001': 'Bogotá, D.C.',
  '66001': 'Pereira, Risaralda',
  '17001': 'Manizales, Caldas',
  '76001': 'Cali, Valle del Cauca',
  '68001': 'Bucaramanga, Santander',
  '08001': 'Barranquilla, Atlántico',
  'BR': 'São Paulo, Brasil',
  'PT': 'Póvoa de Varzim, Portugal',
  'AR': 'Buenos Aires, Argentina',
};

String _ejYmd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _ejDm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

const _ejHardnessLabel = {
  'muy_blanda': 'Muy blanda',
  'blanda': 'Blanda',
  'media': 'Media',
  'dura': 'Dura',
  'muy_dura': 'Muy dura',
};

const _ejAreaLabel = {
  'fuerza': 'control de fuerza',
  'direccion': 'control de dirección',
  'saremas': 'SAREMAS+',
};

extension _DemoEjLogrosBoccias on _DemoStore {
  DateTime get _ejToday => _day(_now);
  DateTime _ejAgo(int days) => _ejToday.subtract(Duration(days: days));

  // ════════════════════════════════════════════════════════════════════
  // SEED
  // ════════════════════════════════════════════════════════════════════
  void _ejSeed() {
    if (_ejLbSeeded) return;
    _ejLbSeeded = true;
    _ejSeedAchievements();
    for (final a in athletes.take(6)) {
      _ejSeedBalls(a);
    }
  }

  Map<String, dynamic> _ejCoachRef(String id, String name, String? team) =>
      {'coachId': id, 'name': name, 'image': null, 'teamName': team};

  void _ejAddAch(
    String aid, {
    required String tournament,
    required int daysAgo,
    required String level,
    required String placeCode,
    String? location,
    required String category,
    required String modality,
    required String medal,
    int? position,
    String? teamId,
    required String teamName,
    List<Map<String, dynamic>>? coaches,
    String? notes,
  }) {
    final cs = coaches ?? [_ejCoachRef(demoCoach.id, nameOf(demoCoach.id), teamName)];
    _ejAch.add({
      'achievementId': _ejLbId('a7a7a7a7'),
      'athleteId': aid,
      'tournament': tournament,
      'eventDate': _ejYmd(_ejAgo(daysAgo)),
      'level': level,
      'location': location,
      'placeCode': placeCode,
      'placeName': _ejPlaces[placeCode],
      'category': category,
      'modality': modality,
      'medal': medal,
      'position': position,
      'coachId': cs.isEmpty ? null : cs.first['coachId'],
      'coachName': cs.isEmpty ? null : cs.first['name'],
      'coachImage': null,
      'teamId': teamId,
      'teamName': teamName,
      'notes': notes,
      'coaches': cs,
    });
  }

  void _ejSeedAchievements() {
    final carla = _ejCoachRef(demoCoach.id, nameOf(demoCoach.id), 'Boccia Antioquia');
    final carlaSel = _ejCoachRef(demoCoach.id, nameOf(demoCoach.id), 'Selección Colombia');
    final jorge = _ejCoachRef(_ejPrevCoachId, _ejPrevCoachName, _ejPrevClub);
    const antioquia = 'Boccia Antioquia';
    const juvenil = 'Selección Juvenil';

    // ── Andrés (atleta demo, BC1): palmarés completo ──────────────────
    final andres = athletes[0].id;
    _ejAddAch(andres,
        tournament: 'Copa Antioquia de Boccia',
        daysAgo: 38,
        level: 'regional',
        placeCode: '05001',
        location: 'Coliseo Iván de Bedout',
        category: 'BC1',
        modality: 'individual',
        medal: 'oro',
        position: 1,
        teamId: _team1,
        teamName: antioquia,
        coaches: [carla],
        notes: 'Final 6-2. Invicto en la fase de grupos.');
    _ejAddAch(andres,
        tournament: 'Campeonato Nacional de Boccia',
        daysAgo: 118,
        level: 'nacional',
        placeCode: '11001',
        location: 'Coliseo El Salitre',
        category: 'BC1',
        modality: 'individual',
        medal: 'plata',
        position: 2,
        teamId: _team1,
        teamName: antioquia,
        coaches: [carla],
        notes: 'Perdió la final por un punto en el último parcial.');
    _ejAddAch(andres,
        tournament: 'Open Regional del Eje Cafetero',
        daysAgo: 196,
        level: 'regional',
        placeCode: '66001',
        location: 'Coliseo Mayor de Pereira',
        category: 'BC1',
        modality: 'individual',
        medal: 'oro',
        position: 1,
        teamId: _team1,
        teamName: antioquia,
        coaches: [carla]);
    _ejAddAch(andres,
        tournament: 'World Boccia Challenger São Paulo',
        daysAgo: 262,
        level: 'internacional',
        placeCode: 'BR',
        location: 'Centro de Treinamento Paralímpico',
        category: 'BC1',
        modality: 'individual',
        medal: 'participacion',
        position: 5,
        teamName: 'Selección Colombia',
        coaches: [carlaSel],
        notes: 'Primer torneo internacional. Clasificó a cuartos de final.');
    _ejAddAch(andres,
        tournament: 'Juegos Nacionales',
        daysAgo: 334,
        level: 'nacional',
        placeCode: '76001',
        location: 'Coliseo El Pueblo',
        category: 'BC1',
        modality: 'equipos',
        medal: 'bronce',
        position: 3,
        teamId: _team1,
        teamName: antioquia,
        coaches: [carla, jorge],
        notes: 'Equipo BC1/BC2 con Valentina Ríos y Santiago Morales.');
    _ejAddAch(andres,
        tournament: 'Copa Antioquia de Boccia',
        daysAgo: 404,
        level: 'regional',
        placeCode: '05615',
        category: 'BC1',
        modality: 'individual',
        medal: 'plata',
        position: 2,
        teamName: _ejPrevClub,
        coaches: [jorge]);
    _ejAddAch(andres,
        tournament: 'Campeonato Nacional de Boccia',
        daysAgo: 497,
        level: 'nacional',
        placeCode: '68001',
        location: 'Coliseo Bicentenario',
        category: 'BC1',
        modality: 'equipos',
        medal: 'oro',
        position: 1,
        teamName: _ejPrevClub,
        coaches: [jorge],
        notes: 'Equipo BC1/BC2 del club.');
    _ejAddAch(andres,
        tournament: 'Festival Municipal de Boccia',
        daysAgo: 596,
        level: 'local',
        placeCode: '05266',
        location: 'Polideportivo Sur',
        category: 'BC1',
        modality: 'individual',
        medal: 'bronce',
        position: 3,
        teamName: _ejPrevClub,
        coaches: [jorge]);
    _ejAddAch(andres,
        tournament: 'Liga Antioqueña — Válida departamental',
        daysAgo: 668,
        level: 'local',
        placeCode: '05001',
        category: 'BC1',
        modality: 'individual',
        medal: 'participacion',
        position: 4,
        teamName: _ejPrevClub,
        coaches: [jorge]);

    // ── Valentina (BC2) ───────────────────────────────────────────────
    final vale = athletes[1].id;
    _ejAddAch(vale,
        tournament: 'Copa Antioquia de Boccia',
        daysAgo: 38,
        level: 'regional',
        placeCode: '05001',
        category: 'BC2',
        modality: 'individual',
        medal: 'oro',
        position: 1,
        teamId: _team1,
        teamName: antioquia);
    _ejAddAch(vale,
        tournament: 'World Boccia Challenger Póvoa de Varzim',
        daysAgo: 150,
        level: 'internacional',
        placeCode: 'PT',
        category: 'BC2',
        modality: 'individual',
        medal: 'bronce',
        position: 3,
        teamName: 'Selección Colombia',
        coaches: [carlaSel],
        notes: 'Primera medalla internacional de la selección en BC2.');
    _ejAddAch(vale,
        tournament: 'Campeonato Nacional de Boccia',
        daysAgo: 118,
        level: 'nacional',
        placeCode: '11001',
        category: 'BC2',
        modality: 'individual',
        medal: 'oro',
        position: 1,
        teamId: _team1,
        teamName: antioquia);
    _ejAddAch(vale,
        tournament: 'Juegos Nacionales',
        daysAgo: 334,
        level: 'nacional',
        placeCode: '76001',
        category: 'BC2',
        modality: 'equipos',
        medal: 'bronce',
        position: 3,
        teamId: _team1,
        teamName: antioquia);

    // ── Mateo (BC3) ───────────────────────────────────────────────────
    final mateo = athletes[2].id;
    _ejAddAch(mateo,
        tournament: 'Open Regional del Eje Cafetero',
        daysAgo: 196,
        level: 'regional',
        placeCode: '17001',
        category: 'BC3',
        modality: 'parejas',
        medal: 'plata',
        position: 2,
        teamId: _team2,
        teamName: juvenil,
        notes: 'Pareja BC3 con su asistente de rampa.');
    _ejAddAch(mateo,
        tournament: 'Campeonato Nacional de Boccia',
        daysAgo: 118,
        level: 'nacional',
        placeCode: '11001',
        category: 'BC3',
        modality: 'individual',
        medal: 'bronce',
        position: 3,
        teamId: _team2,
        teamName: juvenil);
    _ejAddAch(mateo,
        tournament: 'Copa Antioquia de Boccia',
        daysAgo: 38,
        level: 'regional',
        placeCode: '05001',
        category: 'BC3',
        modality: 'individual',
        medal: 'participacion',
        position: 5,
        teamId: _team1,
        teamName: antioquia);

    // ── Lucía (BC4) ───────────────────────────────────────────────────
    final lucia = athletes[3].id;
    _ejAddAch(lucia,
        tournament: 'Campeonato Nacional de Boccia',
        daysAgo: 118,
        level: 'nacional',
        placeCode: '11001',
        category: 'BC4',
        modality: 'parejas',
        medal: 'oro',
        position: 1,
        teamId: _team1,
        teamName: antioquia);
    _ejAddAch(lucia,
        tournament: 'Torneo Sudamericano de Boccia',
        daysAgo: 300,
        level: 'internacional',
        placeCode: 'AR',
        category: 'BC4',
        modality: 'parejas',
        medal: 'plata',
        position: 2,
        teamName: 'Selección Colombia',
        coaches: [carlaSel]);
    _ejAddAch(lucia,
        tournament: 'Copa Antioquia de Boccia',
        daysAgo: 38,
        level: 'regional',
        placeCode: '05001',
        category: 'BC4',
        modality: 'individual',
        medal: 'plata',
        position: 2,
        teamId: _team1,
        teamName: antioquia);

    // ── Santiago (BC2) y Camila (BC1) ────────────────────────────────
    _ejAddAch(athletes[4].id,
        tournament: 'Juegos Nacionales',
        daysAgo: 334,
        level: 'nacional',
        placeCode: '76001',
        category: 'BC2',
        modality: 'equipos',
        medal: 'bronce',
        position: 3,
        teamId: _team1,
        teamName: antioquia);
    _ejAddAch(athletes[4].id,
        tournament: 'Festival Municipal de Boccia',
        daysAgo: 230,
        level: 'local',
        placeCode: '05266',
        category: 'BC2',
        modality: 'individual',
        medal: 'oro',
        position: 1,
        teamId: _team2,
        teamName: juvenil);
    _ejAddAch(athletes[5].id,
        tournament: 'Open Regional del Eje Cafetero',
        daysAgo: 196,
        level: 'regional',
        placeCode: '66001',
        category: 'BC1',
        modality: 'individual',
        medal: 'bronce',
        position: 3,
        teamId: _team1,
        teamName: antioquia);
    _ejAddAch(athletes[5].id,
        tournament: 'Copa Antioquia de Boccia',
        daysAgo: 38,
        level: 'regional',
        placeCode: '05001',
        category: 'BC1',
        modality: 'individual',
        medal: 'participacion',
        position: 6,
        teamId: _team1,
        teamName: antioquia);
  }

  // ════════════════════════════════════════════════════════════════════
  // LOGROS
  // ════════════════════════════════════════════════════════════════════
  List<Map<String, dynamic>> _ejAchOf(String aid) {
    _ejSeed();
    return _ejAch.where((a) => a['athleteId'] == aid).toList()
      ..sort((a, b) => (b['eventDate'] as String).compareTo(a['eventDate'] as String));
  }

  /// Equipos actuales del atleta en la app.
  List<Map<String, dynamic>> _ejTeamsOf(String aid) =>
      teams.where((t) => (members[t['teamId']] ?? const <String>[]).contains(aid)).toList();

  Map<String, int> _ejTally(Iterable<Map<String, dynamic>> l) => {
        'gold': l.where((a) => a['medal'] == 'oro').length,
        'silver': l.where((a) => a['medal'] == 'plata').length,
        'bronze': l.where((a) => a['medal'] == 'bronce').length,
        'tournaments': l.length,
      };

  Map<String, dynamic> _ejSummary(String aid) {
    final items = _ejAchOf(aid);
    final byLevel = <String, int>{};
    for (final a in items) {
      byLevel[a['level'] as String] = (byLevel[a['level']] ?? 0) + 1;
    }
    final currentIds = _ejTeamsOf(aid).map((t) => t['teamId']).toSet();
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final a in items) {
      final name = (a['teamName'] as String?)?.trim();
      groups.putIfAbsent(name == null || name.isEmpty ? '' : name, () => []).add(a);
    }
    final byTeam = [
      for (final e in groups.entries)
        {
          'teamId': e.key.isEmpty ? null : e.value.map((a) => a['teamId']).whereType<String>().firstOrNull,
          'name': e.key.isEmpty ? 'Sin equipo registrado' : e.key,
          'current': e.value.any((a) => currentIds.contains(a['teamId'])),
          ..._ejTally(e.value),
        }
    ]..sort((a, b) => (b['gold'] as int).compareTo(a['gold'] as int) != 0
        ? (b['gold'] as int).compareTo(a['gold'] as int)
        : (b['tournaments'] as int).compareTo(a['tournaments'] as int));
    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      ..._ejTally(items),
      'byLevel': byLevel,
      'byTeam': byTeam,
      'items': items,
    };
  }

  Map<String, dynamic> _ejAchFromBody(Map<String, dynamic>? body, Map<String, dynamic>? prev) {
    final b = body ?? const <String, dynamic>{};
    final coaches = [
      for (final c in (b['coaches'] as List? ?? const []).whereType<Map>())
        {
          'coachId': (c['coachId']?.toString() ?? '').isEmpty ? null : c['coachId'].toString(),
          'name': (c['name'] ?? '').toString(),
          'image': null,
          'teamName': c['teamName'],
        }
    ];
    if (coaches.isEmpty && (b['coachName']?.toString() ?? '').isNotEmpty) {
      coaches.add({'coachId': b['coachId'], 'name': b['coachName'], 'image': null, 'teamName': b['teamName']});
    }
    for (final c in coaches) {
      if ((c['name'] as String).isEmpty && c['coachId'] != null) {
        c['name'] = c['coachId'] == _ejPrevCoachId ? _ejPrevCoachName : nameOf(c['coachId'] as String);
      }
    }
    final code = b['placeCode']?.toString();
    var teamName = (b['teamName']?.toString() ?? '').trim();
    final teamId = (b['teamId']?.toString() ?? '').isEmpty ? null : b['teamId'].toString();
    if (teamName.isEmpty && teamId != null) teamName = (teamById(teamId)?['nameTeam'] ?? '').toString();
    return {
      ...?prev,
      'tournament': (b['tournament'] ?? '').toString(),
      'eventDate': (b['eventDate'] ?? _ejYmd(_ejToday)).toString(),
      'level': (b['level'] ?? 'local').toString(),
      'location': b['location'],
      'placeCode': code,
      'placeName': code == null ? null : (_ejPlaces[code] ?? (prev != null && code == prev['placeCode'] ? prev['placeName'] : null)),
      'category': b['category'],
      'modality': b['modality'],
      'medal': (b['medal'] ?? 'participacion').toString(),
      'position': b['position'],
      'coachId': coaches.isEmpty ? null : coaches.first['coachId'],
      'coachName': coaches.isEmpty ? null : coaches.first['name'],
      'coachImage': null,
      'teamId': teamId,
      'teamName': teamName.isEmpty ? null : teamName,
      'notes': b['notes'],
      'coaches': coaches,
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // BOCCIAS
  // ════════════════════════════════════════════════════════════════════

  /// (color, nombre, marca, modelo, dureza, peso, cubierta, notas).
  static const _ejBallSpecs = [
    ('roja', 'Roja 1 · Ancla', 'Handi Life Sport', 'Pro Soft', 'blanda', 276.0, 'sintetico',
        'Se queda donde cae: la de arrimar al blanco.'),
    ('roja', 'Roja 2 · Lince', 'Handi Life Sport', 'Pro Medium', 'media', 275.0, 'sintetico',
        'Entró por la Roja 7: rueda más recto en taraflex.'),
    ('roja', 'Roja 3 · Gota', 'BOCCASBALLS', 'Comfort', 'muy_blanda', 274.0, 'cuero',
        'Para bloquear delante del blanco.'),
    ('roja', 'Roja 4 · Martillo', 'Ree Sports', 'Hitter', 'dura', 279.0, 'sintetico',
        'Para golpear y sacar bolas rivales.'),
    ('roja', 'Roja 5', 'PolySports', 'Classic', 'media', 273.0, 'cuero', null),
    ('roja', 'Roja 6 · Bala', 'Ree Sports', 'Hitter', 'muy_dura', 281.0, 'sintetico',
        'Solo para el último tiro del parcial.'),
    ('roja', 'Roja 7 · Vieja', 'Bocha Brasil', 'Tradicional', 'media', 270.0, 'cuero',
        'Cuero gastado: rebota irregular. Queda de repuesto.'),
    ('azul', 'Azul 1 · Ancla', 'Handi Life Sport', 'Pro Soft', 'blanda', 275.0, 'sintetico',
        'Gemela de la Roja 1.'),
    ('azul', 'Azul 2', 'Handi Life Sport', 'Pro Medium', 'media', 276.0, 'sintetico', null),
    ('azul', 'Azul 3 · Pluma', 'Tutti per Tutti / Prodigy Frontier', 'Frontier Soft', 'muy_blanda', 272.0,
        'sintetico', 'Nueva: se frena mucho, sirve para jugar corto.'),
    ('azul', 'Azul 4 · Martillo', 'Ree Sports', 'Hitter', 'dura', 280.0, 'sintetico', null),
    ('azul', 'Azul 5', 'PolySports', 'Classic', 'media', 274.0, 'cuero', null),
    ('azul', 'Azul 6 · Bala', 'Ree Sports', 'Hitter', 'muy_dura', 282.0, 'sintetico', null),
    ('azul', 'Azul 7 · Genérica', 'Genérica', null, 'media', 268.0, 'cuero',
        'Comprada en tienda deportiva, sin licencia World Boccia: solo para entrenar.'),
  ];

  /// Marca alternativa por atleta (para que cada juego se vea distinto).
  static const _ejAltBrands = [
    null,
    ('Victory Sports', 'Elite'),
    ('Tutti per Tutti / Prodigy Frontier', 'Frontier'),
    ('BOCCASBALLS', 'Precision'),
    ('PolySports', 'Classic'),
    ('Apowatec', 'Comfort'),
  ];

  void _ejSeedBalls(_DemoAthlete a) {
    final idx = athletes.indexOf(a);
    final alt = idx >= 0 && idx < _ejAltBrands.length ? _ejAltBrands[idx] : null;
    final bc3 = a.category.toUpperCase().contains('BC3');
    final rnd = Random(77 + idx);
    final list = <Map<String, dynamic>>[];
    final ids = <String>[];
    for (final (i, s) in _ejBallSpecs.indexed) {
      final id = _uid('b0cc1a00', (idx + 1) * 100 + i + 1);
      ids.add(id);
      final useAlt = alt != null && i % 7 != 6 && i % 3 != 0;
      list.add({
        'bocciaBallId': id,
        'athleteId': a.id,
        'color': s.$1,
        'name': s.$2,
        'notes': s.$8,
        'brand': useAlt ? alt.$1 : s.$3,
        'model': useAlt ? alt.$2 : s.$4,
        'hardness': s.$5,
        'weightG': s.$6 + (rnd.nextInt(3) - 1),
        'cover': s.$7,
        'selected': i % 7 != 6,
        'inGameSince': _iso(_ejAgo(i == 1 ? 47 : i == 9 ? 22 : 300)),
        'points': <Map<String, dynamic>>[],
      });
    }
    // BC3: mediciones en la rampa (baldosa y taraflex) de las bolas en juego.
    if (bc3) {
      for (final b in list.where((b) => b['selected'] == true)) {
        final k = switch (b['hardness']) {
          'muy_blanda' => 0.86,
          'blanda' => 0.93,
          'dura' => 1.06,
          'muy_dura' => 1.1,
          _ => 1.0,
        };
        for (final (floor, slope, base, heights) in [
          ('baldosa', 8.6, 25.0, [18.0, 30.0, 45.0, 60.0, 75.0, 90.0, 105.0]),
          ('taraflex', 7.1, 12.0, [25.0, 50.0, 75.0, 100.0, 125.0]),
        ]) {
          for (final (j, h) in heights.indexed) {
            final d = _r1(slope * k * h + base + (rnd.nextDouble() * 24 - 12));
            (b['points'] as List).add({
              'bocciaBallCalibrationId': _ejLbId('ca11b000'),
              'rampHeightCm': h,
              'distanceCm': d,
              'measuredAt': _iso(_ejAgo(60 - j * 3).add(const Duration(hours: 10))),
              'floor': floor,
              'isOut': false,
            });
          }
          // Desde lo más alto de la rampa, las bolas duras se salen de la cancha.
          if (k >= 1.0) {
            (b['points'] as List).add({
              'bocciaBallCalibrationId': _ejLbId('ca11b000'),
              'rampHeightCm': floor == 'baldosa' ? 120.0 : 140.0,
              'distanceCm': 0.0,
              'measuredAt': _iso(_ejAgo(40).add(const Duration(hours: 11))),
              'floor': floor,
              'isOut': true,
            });
          }
        }
      }
    }
    _ejBalls[a.id] = list;
    // Juego inicial: en lugar de Roja 2 estaba la Roja 7; en lugar de Azul 3, la Azul 7.
    _ejInitialSet[a.id] = {
      for (final (i, id) in ids.indexed)
        if (i % 7 != 6 && i != 1 && i != 9) id,
      ids[6],
      ids[13],
    };
    _ejBallLog[a.id] = [
      {'date': _ejAgo(47), 'ballId': ids[1], 'kind': 'entra'},
      {'date': _ejAgo(47), 'ballId': ids[6], 'kind': 'sale'},
      {'date': _ejAgo(22), 'ballId': ids[9], 'kind': 'entra'},
      {'date': _ejAgo(22), 'ballId': ids[13], 'kind': 'sale'},
    ];
  }

  List<Map<String, dynamic>> _ejBallsOf(String aid) {
    _ejSeed();
    return _ejBalls[aid] ?? const [];
  }

  Map<String, dynamic>? _ejFindBall(String id) {
    _ejSeed();
    for (final l in _ejBalls.values) {
      for (final b in l) {
        if (b['bocciaBallId'] == id) return b;
      }
    }
    return null;
  }

  /// Recta distancia = slope·altura + intercept de las mediciones de un piso.
  Map<String, dynamic> _ejFit(String floor, List<Map<String, dynamic>> pts) {
    final ins = pts.where((p) => p['isOut'] != true).toList();
    final outs = pts.where((p) => p['isOut'] == true).toList();
    double? slope, intercept, r2, minD, maxD;
    final estimates = <Map<String, dynamic>>[];
    if (ins.length >= 2) {
      final xs = ins.map((p) => (p['rampHeightCm'] as num).toDouble()).toList();
      final ys = ins.map((p) => (p['distanceCm'] as num).toDouble()).toList();
      final n = xs.length;
      final mx = xs.reduce((a, b) => a + b) / n;
      final my = ys.reduce((a, b) => a + b) / n;
      var sxy = 0.0, sxx = 0.0, syy = 0.0;
      for (var i = 0; i < n; i++) {
        sxy += (xs[i] - mx) * (ys[i] - my);
        sxx += (xs[i] - mx) * (xs[i] - mx);
        syy += (ys[i] - my) * (ys[i] - my);
      }
      if (sxx > 0 && sxy > 0) {
        slope = sxy / sxx;
        intercept = my - slope * mx;
        r2 = syy == 0 ? 1.0 : (sxy * sxy) / (sxx * syy);
        minD = ys.reduce(min);
        maxD = ys.reduce(max);
        for (var i = 3; i <= 20; i++) {
          final d = i * 50.0;
          final h = (d - intercept) / slope;
          if (h <= 0) continue;
          estimates.add({'distanceCm': d, 'heightCm': _r1(h), 'extrapolated': d < minD || d > maxD});
        }
        slope = (slope * 1000).round() / 1000;
        intercept = _r1(intercept);
        r2 = (r2 * 1000).round() / 1000;
      }
    }
    return {
      'floor': floor,
      'count': pts.length,
      'slope': slope,
      'intercept': intercept,
      'r2': r2,
      'minDistanceCm': minD,
      'maxDistanceCm': maxD,
      'estimates': estimates,
      'outCount': outs.length,
      'outFromHeightCm':
          outs.isEmpty ? null : outs.map((p) => (p['rampHeightCm'] as num).toDouble()).reduce(min),
    };
  }

  Map<String, dynamic> _ejBallJson(Map<String, dynamic> b) {
    final pts = (b['points'] as List).cast<Map<String, dynamic>>();
    final floors = <Map<String, dynamic>>[
      for (final f in const ['baldosa', 'taraflex', 'madera'])
        if (pts.any((p) => p['floor'] == f)) _ejFit(f, pts.where((p) => p['floor'] == f).toList()),
    ];
    // Recta general: la del piso con más mediciones.
    final main = floors.isEmpty ? null : floors.reduce((a, c) => (c['count'] as int) > (a['count'] as int) ? c : a);
    final out = Map<String, dynamic>.from(b)..remove('athleteId');
    return {
      ...out,
      'points': pts,
      'slope': main?['slope'],
      'intercept': main?['intercept'],
      'r2': main?['r2'],
      'minDistanceCm': main?['minDistanceCm'],
      'maxDistanceCm': main?['maxDistanceCm'],
      'estimates': main?['estimates'] ?? const <Object>[],
      'floors': floors,
    };
  }

  List<Map<String, dynamic>> _ejBallList(String aid) {
    final l = [..._ejBallsOf(aid)]..sort((a, b) {
        final c = (a['color'] as String).compareTo(b['color'] as String);
        if (c != 0) return -c; // rojas primero
        return (a['name'] as String).compareTo(b['name'] as String);
      });
    return l.map(_ejBallJson).toList();
  }

  String? _ejBallDetail(Map<String, dynamic>? b) {
    if (b == null) return null;
    final parts = [
      if (b['hardness'] != null) _ejHardnessLabel[b['hardness']] ?? b['hardness'],
      if (b['weightG'] != null) '${(b['weightG'] as num).round()} g',
      if ((b['brand']?.toString() ?? '').isNotEmpty) b['brand'],
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Map<String, dynamic> _ejChangeItem(String aid, Map<String, dynamic> e) {
    final b = _ejBallsOf(aid).where((x) => x['bocciaBallId'] == e['ballId']).firstOrNull;
    return {
      'bocciaBallId': e['ballId'],
      'kind': e['kind'],
      'ballName': b?['name'] ?? 'Bola eliminada',
      'color': b?['color'] ?? 'roja',
      'detail': _ejBallDetail(b),
    };
  }

  /// Registra que [ballId] entra o sale del juego hoy (anula el cambio
  /// contrario del mismo día).
  void _ejLogChange(String aid, String ballId, bool entered) {
    final log = _ejBallLog.putIfAbsent(aid, () => []);
    final today = _ejToday;
    final opposite = log.indexWhere((e) =>
        e['ballId'] == ballId && e['date'] == today && e['kind'] == (entered ? 'sale' : 'entra'));
    if (opposite >= 0) {
      log.removeAt(opposite);
    } else {
      log.add({'date': today, 'ballId': ballId, 'kind': entered ? 'entra' : 'sale'});
    }
  }

  /// Evaluaciones del atleta (efectividad %) por área, de las pruebas del demo.
  List<Map<String, dynamic>> _ejEvalPoints(String aid) {
    final out = <Map<String, dynamic>>[];
    for (final ev in strength) {
      final p = effOf(ev, aid);
      if (p != null) out.add({'date': ev['evaluationDate'], 'area': 'fuerza', 'percent': p});
    }
    for (final ev in direction) {
      final p = dirEffOf(ev, aid);
      if (p != null) out.add({'date': ev['evaluationDate'], 'area': 'direccion', 'percent': p});
    }
    for (final ev in saremas) {
      final t = sarTotalOf(ev, aid);
      if (t != null) out.add({'date': ev['evaluationDate'], 'area': 'saremas', 'percent': _r1(t / 140 * 100)});
    }
    out.sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
    return out;
  }

  Map<String, dynamic> _ejPerformance(String aid) {
    final balls = _ejBallsOf(aid);
    if (balls.isEmpty) {
      return {'changes': <Object>[], 'evaluations': <Object>[], 'periods': <Object>[], 'insights': <Object>[]};
    }
    final evals = _ejEvalPoints(aid);
    final log = _ejBallLog[aid] ?? const <Map<String, dynamic>>[];
    final days = log.map((e) => e['date'] as DateTime).toSet().toList()..sort();
    Map<String, dynamic> ballById(String id) => balls.firstWhere((b) => b['bocciaBallId'] == id,
        orElse: () => {'bocciaBallId': id, 'name': 'Bola eliminada', 'color': 'roja'});

    Set<String> setAt(DateTime? start) {
      final s = {...?_ejInitialSet[aid]};
      if (start == null) return s;
      for (final e in [...log]..sort((a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime))) {
        if ((e['date'] as DateTime).isAfter(start)) break;
        if (e['kind'] == 'entra') {
          s.add(e['ballId'] as String);
        } else {
          s.remove(e['ballId']);
        }
      }
      return s;
    }

    // Períodos en orden cronológico; luego se devuelven del más nuevo al más viejo.
    final bounds = <DateTime?>[null, ...days];
    final periods = <Map<String, dynamic>>[];
    Map<String, double?> prevAvg = {};
    final insights = <Map<String, dynamic>>[];
    for (var i = 0; i < bounds.length; i++) {
      final from = bounds[i];
      final to = i + 1 < bounds.length ? bounds[i + 1] : null;
      final inPeriod = evals.where((e) {
        final d = DateTime.parse(e['date'] as String);
        return (from == null || !d.isBefore(from)) && (to == null || d.isBefore(to));
      }).toList();
      final current = to == null;
      final setIds = current
          ? balls.where((b) => b['selected'] == true).map((b) => b['bocciaBallId'] as String).toSet()
          : setAt(from);
      final changes = [
        for (final e in log.where((e) => e['date'] == from)) _ejChangeItem(aid, e),
      ];
      final areas = <Map<String, dynamic>>[];
      final avgNow = <String, double?>{};
      for (final area in const ['fuerza', 'direccion', 'saremas']) {
        final v = inPeriod.where((e) => e['area'] == area).map((e) => (e['percent'] as num).toDouble()).toList();
        final avg = v.isEmpty ? null : _r1(v.reduce((a, b) => a + b) / v.length);
        avgNow[area] = avg;
        final prev = prevAvg[area];
        final change = avg != null && prev != null ? _r1(avg - prev) : null;
        areas.add({'area': area, 'average': avg, 'count': v.length, 'change': change});
        if (from != null && change != null && change.abs() >= 3) {
          final entered = changes.where((c) => c['kind'] == 'entra').map((c) => c['ballName']).join(', ');
          insights.add({
            'kind': change > 0 ? 'sube' : 'baja',
            'date': _ejYmd(from),
            'text': 'Desde el cambio del ${_ejDm(from)}${entered.isEmpty ? '' : ' (entró $entered)'}, '
                'la efectividad en ${_ejAreaLabel[area]} ${change > 0 ? 'subió' : 'bajó'} '
                '${change.abs().round()} puntos.',
          });
        }
      }
      if (current && from != null && inPeriod.isEmpty) {
        insights.add({
          'kind': 'sin_datos',
          'date': _ejYmd(from),
          'text': 'Aún no hay evaluaciones con el juego actual: haz una para comparar el cambio del ${_ejDm(from)}.',
        });
      }
      for (final e in avgNow.entries) {
        if (e.value != null) prevAvg[e.key] = e.value;
      }
      final setBalls = [for (final id in setIds) ballById(id)]
        ..sort((a, b) {
          final c = (b['color'] as String).compareTo(a['color'] as String);
          return c != 0 ? c : (a['name'] as String).compareTo(b['name'] as String);
        });
      periods.add({
        'from': from == null ? null : _ejYmd(from),
        'to': to == null ? null : _ejYmd(to),
        'current': current,
        'balls': [
          for (final b in setBalls)
            {'bocciaBallId': b['bocciaBallId'], 'name': b['name'], 'color': b['color'], 'detail': _ejBallDetail(b)}
        ],
        'changes': changes,
        'areas': areas,
        'evaluations': inPeriod.length,
      });
    }
    return {
      'changes': [
        for (final d in days.reversed)
          {
            'date': _ejYmd(d),
            'items': [for (final e in log.where((e) => e['date'] == d)) _ejChangeItem(aid, e)],
          }
      ],
      'evaluations': evals,
      'periods': periods.reversed.toList(),
      'insights': insights.reversed.toList(),
    };
  }

  Map<String, dynamic> _ejBallFromBody(Map<String, dynamic>? body) {
    final b = body ?? const <String, dynamic>{};
    String? s(String k) => (b[k]?.toString() ?? '').trim().isEmpty ? null : b[k].toString().trim();
    return {
      'color': s('color') == 'azul' ? 'azul' : 'roja',
      'name': s('name') ?? 'Bola',
      'notes': s('notes'),
      'brand': s('brand'),
      'model': s('model'),
      'hardness': s('hardness'),
      'weightG': (b['weightG'] as num?)?.toDouble(),
      'cover': s('cover'),
    };
  }

  /// Bola dueña de una medición (y la medición).
  (Map<String, dynamic>, Map<String, dynamic>)? _ejFindPoint(String pid) {
    _ejSeed();
    for (final l in _ejBalls.values) {
      for (final b in l) {
        for (final p in (b['points'] as List).cast<Map<String, dynamic>>()) {
          if (p['bocciaBallCalibrationId'] == pid) return (b, p);
        }
      }
    }
    return null;
  }

  Map<String, dynamic> _ejPointFields(Map<String, dynamic>? body) {
    final b = body ?? const <String, dynamic>{};
    return {
      'rampHeightCm': (b['rampHeightCm'] as num?)?.toDouble() ?? 0.0,
      'distanceCm': (b['distanceCm'] as num?)?.toDouble() ?? 0.0,
      'floor': (b['floor'] ?? 'baldosa').toString(),
      'isOut': b['isOut'] == true,
    };
  }

  _Status _ejNotFound(String what) => _Status(404, {'success': false, 'message': '$what no encontrada.'});

  Map<String, _Handler> ejLogrosBocciasRoutes() => {
        // ── Logros / palmarés ─────────────────────────────────────────
        'GET /v1/me/achievements': (req, body, m) => _ejSummary(_me),
        'GET /v1/athletes/([^/]+)/achievements': (req, body, m) => _ejSummary(m.group(1)!),
        'GET /v1/achievements/medals': (req, body, m) => [
              for (final id in _q(req, 'athleteIds').split(',').where((e) => e.isNotEmpty))
                {'athleteId': id, ..._ejTally(_ejAchOf(id))}
            ],
        'GET /v1/me/achievements/coaches': (req, body, m) {
          final out = <Map<String, dynamic>>[];
          final seen = <String>{};
          for (final t in _ejTeamsOf(_me)) {
            final cid = t['coachId'] as String;
            if (seen.add(cid)) {
              out.add({'coachId': cid, 'name': nameOf(cid), 'image': null, 'teamName': t['nameTeam'], 'current': true});
            }
          }
          for (final a in _ejAchOf(_me)) {
            for (final c in (a['coaches'] as List).cast<Map<String, dynamic>>()) {
              final cid = c['coachId'] as String?;
              if (cid != null && seen.add(cid)) {
                out.add({'coachId': cid, 'name': c['name'], 'image': null, 'teamName': c['teamName'], 'current': false});
              }
            }
          }
          return out;
        },
        'GET /v1/me/achievements/teams': (req, body, m) {
          final out = <Map<String, dynamic>>[
            for (final t in _ejTeamsOf(_me)) {'teamId': t['teamId'], 'name': t['nameTeam'], 'current': true},
          ];
          final names = out.map((t) => t['name']).toSet();
          for (final a in _ejAchOf(_me)) {
            final n = (a['teamName'] as String?)?.trim();
            if (n != null && n.isNotEmpty && names.add(n)) {
              out.add({'teamId': a['teamId'], 'name': n, 'current': false});
            }
          }
          return out;
        },
        'POST /v1/me/achievements': (req, body, m) {
          _ejSeed();
          if ((body?['tournament']?.toString() ?? '').trim().isEmpty) {
            return _Status(400, {'success': false, 'message': 'Escribe el nombre del torneo.'});
          }
          final a = {'achievementId': _ejLbId('a7a7a7a7'), 'athleteId': _me, ..._ejAchFromBody(body, null)};
          _ejAch.add(a);
          return a;
        },
        'PUT /v1/me/achievements/([^/]+)': (req, body, m) {
          _ejSeed();
          final i = _ejAch.indexWhere((a) => a['achievementId'] == m.group(1) && a['athleteId'] == _me);
          if (i < 0) return _Status(404, {'success': false, 'message': 'Logro no encontrado.'});
          return _ejAch[i] = _ejAchFromBody(body, _ejAch[i]);
        },
        'DELETE /v1/me/achievements/([^/]+)': (req, body, m) {
          _ejSeed();
          _ejAch.removeWhere((a) => a['achievementId'] == m.group(1) && a['athleteId'] == _me);
          return true;
        },

        // ── Boccias ───────────────────────────────────────────────────
        'GET /v1/me/boccia-balls': (req, body, m) => _ejBallList(_me),
        'GET /v1/coach/athletes/([^/]+)/boccia-balls': (req, body, m) => _ejBallList(m.group(1)!),
        'GET /v1/me/boccia-balls/performance': (req, body, m) => _ejPerformance(_me),
        'GET /v1/coach/athletes/([^/]+)/boccia-balls/performance': (req, body, m) => _ejPerformance(m.group(1)!),
        'POST /v1/me/boccia-balls': (req, body, m) {
          _ejSeed();
          final b = {
            'bocciaBallId': _ejLbId('b0cc1a00'),
            'athleteId': _me,
            ..._ejBallFromBody(body),
            'selected': false,
            'inGameSince': null,
            'points': <Map<String, dynamic>>[],
          };
          _ejBalls.putIfAbsent(_me, () => []).add(b);
          return _ejBallJson(b);
        },
        'PUT /v1/me/boccia-balls/points/([^/]+)': (req, body, m) {
          final f = _ejFindPoint(m.group(1)!);
          if (f == null) return _ejNotFound('Medición');
          f.$2.addAll(_ejPointFields(body));
          return _ejBallJson(f.$1);
        },
        'DELETE /v1/me/boccia-balls/points/([^/]+)': (req, body, m) {
          final f = _ejFindPoint(m.group(1)!);
          if (f == null) return _ejNotFound('Medición');
          (f.$1['points'] as List).remove(f.$2);
          return _ejBallJson(f.$1);
        },
        'PUT /v1/me/boccia-balls/([^/]+)/selected': (req, body, m) {
          final b = _ejFindBall(m.group(1)!);
          if (b == null || b['athleteId'] != _me) return _ejNotFound('Bola');
          final sel = body?['selected'] == true;
          if (sel == (b['selected'] == true)) return _ejBallJson(b);
          if (sel) {
            final n = _ejBallsOf(_me).where((x) => x['color'] == b['color'] && x['selected'] == true).length;
            if (n >= 6) {
              return _Status(400, {
                'success': false,
                'message': 'Ya tienes 6 bolas ${b['color'] == 'azul' ? 'azules' : 'rojas'} para jugar. Quita una primero.',
              });
            }
          }
          b['selected'] = sel;
          if (sel) b['inGameSince'] = _iso(_now);
          _ejLogChange(_me, b['bocciaBallId'] as String, sel);
          return _ejBallJson(b);
        },
        'POST /v1/me/boccia-balls/([^/]+)/points': (req, body, m) {
          final b = _ejFindBall(m.group(1)!);
          if (b == null || b['athleteId'] != _me) return _ejNotFound('Bola');
          (b['points'] as List).add({
            'bocciaBallCalibrationId': _ejLbId('ca11b000'),
            ..._ejPointFields(body),
            'measuredAt': _iso(_now),
          });
          return _ejBallJson(b);
        },
        'PUT /v1/me/boccia-balls/([^/]+)': (req, body, m) {
          final b = _ejFindBall(m.group(1)!);
          if (b == null || b['athleteId'] != _me) return _ejNotFound('Bola');
          final wasSelected = b['selected'] == true;
          final oldColor = b['color'];
          b.addAll(_ejBallFromBody(body));
          // Si cambió de color y ya hay 6 en juego de ese color, sale del juego.
          if (wasSelected && oldColor != b['color']) {
            final n = _ejBallsOf(_me).where((x) => x['color'] == b['color'] && x['selected'] == true).length;
            if (n > 6) {
              b['selected'] = false;
              _ejLogChange(_me, b['bocciaBallId'] as String, false);
            }
          }
          return _ejBallJson(b);
        },
        'DELETE /v1/me/boccia-balls/([^/]+)': (req, body, m) {
          final b = _ejFindBall(m.group(1)!);
          if (b == null || b['athleteId'] != _me) return _ejNotFound('Bola');
          if (b['selected'] == true) _ejLogChange(_me, b['bocciaBallId'] as String, false);
          _ejBalls[_me]?.remove(b);
          return true;
        },
      };
}

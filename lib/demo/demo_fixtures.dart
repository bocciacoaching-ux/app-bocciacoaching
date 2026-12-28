// MODO DEMO — datos simulados en memoria. No se versiona.
part of 'mock_api.dart';

// ─── Helpers ──────────────────────────────────────────────────────────
String _uid(String prefix, int n) =>
    '$prefix-0000-4000-8000-${n.toString().padLeft(12, '0')}';

String _iso(DateTime d) => d.toIso8601String();

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

String _ddmmyyyy(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

double _r1(num v) => (v * 10).round() / 10;

const _team1 = '22222222-2222-2222-2222-000000000001';
const _team2 = '22222222-2222-2222-2222-000000000002';

/// Orden de cajones de la prueba de fuerza (assets/data/test.force.json).
const _forceBoxes = [
  8, 3, 16, 11, 4, 15, 12, 1, 18, 7, 2, 13, 10, 5, 14, 9, 6, 17, //
  12, 5, 18, 11, 2, 17, 8, 1, 14, 7, 4, 15, 10, 3, 16, 9, 6, 13,
];

const _dayPct = {
  'Lunes': 20,
  'Martes': 20,
  'Miercoles': 15,
  'Jueves': 20,
  'Viernes': 20,
  'Sabado': 5,
  'Domingo': 0,
};

class _DemoAthlete {
  final String id, firstName, lastName, email, category, dni;
  final double skill; // 0..1
  const _DemoAthlete(this.id, this.firstName, this.lastName, this.email,
      this.category, this.dni, this.skill);
  String get name => '$firstName $lastName';
  Map<String, dynamic> toJson() => {
        'userId': id,
        'dni': dni,
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'address': 'Medellín, Antioquia',
        'country': 'Colombia',
        'image': null,
        'category': category,
        'seniority': '2022-02-01T00:00:00.000',
        'status': true,
        'createdAt': '2026-01-15T10:00:00.000',
        'updatedAt': '2026-01-15T10:00:00.000',
      };
}

class _DemoStore {
  final MockApiClient client;
  _DemoStore(this.client) {
    _seed();
  }

  final _rnd = Random(2026);
  int _seq = 1000;
  String _newId(String prefix) => _uid(prefix, ++_seq);

  final athletes = <_DemoAthlete>[
    _DemoAthlete(demoAthlete.id, demoAthlete.firstName, demoAthlete.lastName,
        demoAthlete.email, 'BC1', '10203040', 0.72),
    const _DemoAthlete('11111111-1111-1111-1111-000000000003', 'Valentina',
        'Ríos', 'valentina.rios@demo.com', 'BC2', '10203041', 0.80),
    const _DemoAthlete('11111111-1111-1111-1111-000000000004', 'Mateo',
        'Gómez', 'mateo.gomez@demo.com', 'BC3', '10203042', 0.62),
    const _DemoAthlete('11111111-1111-1111-1111-000000000005', 'Lucía',
        'Herrera', 'lucia.herrera@demo.com', 'BC4', '10203043', 0.68),
    const _DemoAthlete('11111111-1111-1111-1111-000000000006', 'Santiago',
        'Morales', 'santiago.morales@demo.com', 'BC2', '10203044', 0.55),
    const _DemoAthlete('11111111-1111-1111-1111-000000000007', 'Camila',
        'Torres', 'camila.torres@demo.com', 'BC1', '10203045', 0.66),
  ];

  late final List<Map<String, dynamic>> teams;
  final members = <String, List<String>>{};
  final strength = <Map<String, dynamic>>[];
  final direction = <Map<String, dynamic>>[];
  final saremas = <Map<String, dynamic>>[];
  final macrocycles = <Map<String, dynamic>>[];
  final sessions = <String, Map<String, dynamic>>{};

  /// Bloques propios del banco de ejercicios.
  final bankBlocks = <Map<String, dynamic>>[];
  final notifications = <Map<String, dynamic>>[];
  final profileEdits = <String, Map<String, dynamic>>{};

  /// VPM base definido por el entrenador (atleta → lanzamientos).
  final vpmBase = <String, int>{};

  /// Plantillas propias de microciclo (tipo → plantilla).
  final customTemplates = <String, Map<String, dynamic>>{};

  /// Firma del usuario (data URL).
  final signatures = <String, String>{};

  /// Modo entrenamiento: estado de cada ejercicio, inicio y duración de
  /// las sesiones y XP ganada en la demo.
  final sectionStatus = <String, String>{};
  final trainingStarted = <String, DateTime>{};
  final trainingSeconds = <String, int>{};
  final trainingXpBonus = <String, int>{};

  /// Distribución por tipo de mesociclo definida por el entrenador.
  final mesoCustom = <String, Map<String, dynamic>>{};

  DateTime get _now => DateTime.now();

  _DemoAthlete? athleteById(String id) {
    for (final a in athletes) {
      if (a.id == id) return a;
    }
    return null;
  }

  String nameOf(String id) {
    if (id == demoCoach.id) return '${demoCoach.firstName} ${demoCoach.lastName}';
    return athleteById(id)?.name ?? 'Atleta';
  }

  Map<String, dynamic>? teamById(String id) {
    for (final t in teams) {
      if (t['teamId'] == id) return t;
    }
    return null;
  }

  Map<String, dynamic> teamJson(Map<String, dynamic> t) =>
      {...t, 'memberCount': members[t['teamId']]?.length ?? 0};

  // ════════════════════════════════════════════════════════════════════
  // SEED
  // ════════════════════════════════════════════════════════════════════
  void _seed() {
    teams = [
      {
        'teamId': _team1,
        'nameTeam': 'Boccia Antioquia',
        'description': 'Equipo departamental de boccia — alto rendimiento.',
        'coachId': demoCoach.id,
        'status': true,
        'image': null,
        'bc1': true,
        'bc2': true,
        'bc3': true,
        'bc4': true,
        'pairs': true,
        'teams': false,
        'country': 'Colombia',
        'region': 'Antioquia',
        'countryCode': 'CO',
        'subdivisionCode': 'CO-ANT',
        'createdAt': '2026-01-10T09:00:00.000',
        'updatedAt': '2026-06-01T09:00:00.000',
      },
      {
        'teamId': _team2,
        'nameTeam': 'Selección Juvenil',
        'description': 'Promesas sub-23 en proceso de formación.',
        'coachId': demoCoach.id,
        'status': true,
        'image': null,
        'bc1': false,
        'bc2': true,
        'bc3': true,
        'bc4': false,
        'pairs': false,
        'teams': true,
        'country': 'Colombia',
        'region': 'Antioquia',
        'countryCode': 'CO',
        'subdivisionCode': 'CO-ANT',
        'createdAt': '2026-03-02T09:00:00.000',
        'updatedAt': '2026-03-02T09:00:00.000',
      },
    ];
    members[_team1] = athletes.map((a) => a.id).toList();
    members[_team2] = [athletes[1].id, athletes[2].id, athletes[4].id];

    // ── Evaluaciones de fuerza ──────────────────────────────────────
    final t1 = members[_team1]!;
    _seedStrength(_team1, 'Evaluación inicial de temporada', 82, t1, 0);
    _seedStrength(_team1, 'Control de fuerza — mes 2', 54,
        t1.where((id) => id != athletes[4].id).toList(), 1);
    _seedStrength(_team1, 'Control de fuerza — mes 3', 26, t1, 2);
    _seedStrength(_team1, 'Control mensual noviembre', 6,
        t1.where((id) => id != athletes[5].id).toList(), 3);
    _seedStrength(_team2, 'Diagnóstico juvenil', 30, members[_team2]!, 1);

    // ── Dirección / SAREMAS+ (resúmenes) ────────────────────────────
    for (final (i, d) in [(0, 64), (1, 18)].indexed) {
      direction.add({
        'assessDirectionId': _uid('44444444', i + 1),
        'evaluationDate': _iso(_now.subtract(Duration(days: d.$2))),
        'description': i == 0
            ? 'Control de dirección — pretemporada'
            : 'Control de dirección — mitad de temporada',
        'state': 'Completada',
        'stateName': 'Completada',
        'teamId': _team1,
        'teamName': 'Boccia Antioquia',
        'coachId': demoCoach.id,
        'coachName': nameOf(demoCoach.id),
        'athleteCount': 6,
        'throwCount': 6 * 36,
        'athletesCount': 6,
        'throwsCount': 6 * 36,
        'athletes': t1,
      });
      _seedDirectionThrows(direction.last, i);
    }
    for (final (i, d) in [(0, 40), (1, 12)].indexed) {
      saremas.add({
        'saremasEvalId': _uid('55555555', i + 1),
        // El informe de estadísticas lee la clave `saremasEvaluationId`.
        'saremasEvaluationId': _uid('55555555', i + 1),
        'evaluationDate': _iso(_now.subtract(Duration(days: d.$2))),
        'description': i == 0 ? 'SAREMAS+ octubre' : 'SAREMAS+ noviembre',
        'teamId': _team1,
        'teamName': 'Boccia Antioquia',
        'coachId': demoCoach.id,
        'coachName': nameOf(demoCoach.id),
        'state': 'Finalizado',
        'athleteCount': 6,
        'throwCount': 6 * 28,
        'athletesCount': 6,
        'throwsCount': 6 * 28,
        'athletes': t1,
      });
      _seedSaremasThrows(saremas.last, i);
    }

    // ── Macrociclos + sesiones ──────────────────────────────────────
    _seedMacrocycle(athletes[0], 1, 'Temporada 2026-2027');
    _seedMacrocycle(athletes[1], 2, 'Ciclo Nacional 2027');

    // ── Notificaciones ──────────────────────────────────────────────
    _notif(1, demoAthlete.id, demoCoach.id, 'Entrenamiento',
        'Andrés Atleta completó la sesión de entrenamiento de hoy.', 2,
        read: false);
    _notif(2, demoCoach.id, demoCoach.id, 'Evaluación',
        'Se guardaron los resultados de «Control mensual noviembre» (5 atletas).',
        26, read: false);
    _notif(3, athletes[2].id, demoCoach.id, 'Equipo',
        'Mateo Gómez se unió al equipo Boccia Antioquia.', 72);
    _notif(4, demoCoach.id, demoCoach.id, 'Rendimiento',
        'Lucía Herrera mejoró su efectividad un 12 % en el último control.',
        120);
    _notif(5, demoCoach.id, demoCoach.id, 'Alerta',
        'Camila Torres no ha sido evaluada en los últimos 25 días.', 200);
    _notif(10, demoCoach.id, demoAthlete.id, 'Invitación a equipo',
        'Carla Entrenadora te invitó a unirte al equipo Selección Juvenil.',
        5,
        read: false, ref: _team2);
    // La atleta nueva solo tiene una invitación pendiente.
    _notif(20, demoCoach.id, demoAthleteNew.id, 'Invitación a equipo',
        'Carla Entrenadora te invitó a unirte al equipo Boccia Antioquia.',
        1,
        read: false, ref: _team1);
    _notif(11, demoCoach.id, demoAthlete.id, 'Sesión de entrenamiento',
        'Tienes una sesión programada mañana a las 15:00.', 1, read: false);
    _notif(12, demoCoach.id, demoAthlete.id, 'Evaluación',
        'Ya puedes ver los resultados de tu evaluación de fuerza.', 140);

    // ── Bienestar ───────────────────────────────────────────────────
    _seedWellness();
  }

  // ════════════════════════════════════════════════════════════════════
  // BIENESTAR (cuestionario diario McLean 2010)
  // ════════════════════════════════════════════════════════════════════
  static const _wFields = ['fatigue', 'sleep', 'musclePain', 'stress', 'mood'];
  static const _wQuestionnaire = <String, Object?>{
    'scaleVersion': 2,
    'name': 'Cuestionario de Bienestar de McLean (2010)',
    'source':
        'McLean, B. D., Coutts, A. J., Kelly, V., McGuigan, M. R., & Cormack, S. J. (2010).',
    'minScore': 1,
    'maxScore': 5,
    'items': [
      {
        'field': 'fatigue',
        'dimension': 'Fatiga',
        'question': '¿Qué tan fatigado te sientes hoy?',
        'options': ['Siempre cansado', 'Muy cansado', 'Normal', 'Fresco', 'Muy fresco'],
      },
      {
        'field': 'sleep',
        'dimension': 'Calidad de Sueño',
        'question': '¿Cómo dormiste anoche?',
        'options': ['Insomnio / Pésimo', 'Sueño agitado', 'Dificultad media', 'Buen sueño', 'Muy reparador'],
      },
      {
        'field': 'musclePain',
        'dimension': 'Dolor Muscular',
        'question': '¿Sientes dolor muscular general?',
        'options': ['Muy adolorido', 'Adolorido', 'Normal', 'Poco dolor', 'Sin dolor / Genial'],
      },
      {
        'field': 'stress',
        'dimension': 'Niveles de Estrés',
        'question': '¿Qué tan estresado te sientes?',
        'options': ['Muy estresado', 'Estresado', 'Normal', 'Relajado', 'Muy relajado'],
      },
      {
        'field': 'mood',
        'dimension': 'Estado de Ánimo',
        'question': '¿Cuál es tu estado de ánimo?',
        'options': ['Muy molesto/Irritable', 'Molesto', 'Normal', 'Buen humor', 'Muy positivo'],
      },
    ],
  };
  static const _wAlertMsg = {
    'fatigue': 'Atención: fatiga muy alta. Prioriza la recuperación.',
    'sleep': 'Atención: dormiste mal. Evita cargas intensas hoy.',
    'musclePain': 'Atención: dolor muscular agudo. Consulta con tu entrenador.',
    'stress': 'Atención: estrés elevado. Incluye ejercicios de respiración.',
    'mood': 'Atención: estado de ánimo bajo. Habla con tu entrenador.',
  };

  /// Registros de bienestar (formato `WellnessAssessment` de la API).
  final wellness = <Map<String, dynamic>>[];

  String _wDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _wName(String id) {
    for (final u in demoUsers) {
      if (u.id == id) return '${u.firstName} ${u.lastName}';
    }
    return nameOf(id);
  }

  bool _wIsAthlete(String id) =>
      athleteById(id) != null ||
      demoUsers.any((u) => u.id == id && u.role == 'Athlete');

  Map<String, dynamic>? _wFind(String athleteId, String day) {
    for (final w in wellness) {
      if (w['athleteId'] == athleteId &&
          (w['assessmentDate'] as String).startsWith(day)) {
        return w;
      }
    }
    return null;
  }

  Map<String, dynamic>? _wById(String id) {
    for (final w in wellness) {
      if (w['dailyWellnessId'] == id) return w;
    }
    return null;
  }

  /// Calcula puntajes, semáforo y retroalimentación a partir de las
  /// respuestas (1..5 por item). Regla demo: promedio ≥ 3,8 verde, ≥ 2,6
  /// amarillo, si no rojo; un item en 1 limita a amarillo (veto) y dos o
  /// más items en 1 dan rojo.
  void _wCompute(Map<String, dynamic> w) {
    final scores = [for (final f in _wFields) w[f] as int];
    final total = scores.fold<int>(0, (a, b) => a + b);
    final avg = total / scores.length;
    final ones = scores.where((s) => s == 1).length;
    var level = avg >= 3.8 ? 'Green' : (avg >= 2.6 ? 'Yellow' : 'Red');
    var veto = false;
    if (ones >= 2 && level != 'Red') {
      level = 'Red';
      veto = true;
    } else if (ones == 1 && level == 'Green') {
      level = 'Yellow';
      veto = true;
    }
    final alerts = [
      for (final f in _wFields)
        if ((w[f] as int) <= 2)
          {
            'item': f[0].toUpperCase() + f.substring(1),
            'score': w[f],
            'message': _wAlertMsg[f],
          },
    ];
    final feedback = switch (level) {
      'Green' => {
          'level': 'Green',
          'status': 'Óptimo',
          'title': 'Listo para entrenar',
          'diagnosis':
              'Tu bienestar general es bueno. Puedes entrenar con la carga planificada.',
          'trainingActions': [
            'Realiza la sesión según lo planificado.',
            'Aprovecha para trabajar la precisión en lanzamientos largos.',
          ],
          'lifestyleActions': [
            'Mantén tu rutina de sueño e hidratación.',
          ],
        },
      'Yellow' => {
          'level': 'Yellow',
          'status': 'Precaución',
          'title': 'Modificación Inteligente',
          'diagnosis': veto
              ? 'Tu puntaje general es bueno, pero reportaste un indicador crítico.'
              : 'Tu bienestar está por debajo de lo ideal. Ajusta la carga de hoy.',
          'trainingActions': [
            'Reduce la intensidad de tu sesión de hoy un 20%.',
            'Prioriza trabajo técnico de baja exigencia física.',
          ],
          'lifestyleActions': [
            'Intenta dormir 30 minutos extra esta noche.',
            'Hidrátate bien durante el día.',
          ],
        },
      _ => {
          'level': 'Red',
          'status': 'Alerta',
          'title': 'Recuperación prioritaria',
          'diagnosis':
              'Tus indicadores de bienestar son bajos. Hoy conviene priorizar la recuperación.',
          'trainingActions': [
            'Sustituye la sesión por trabajo de movilidad y estiramientos suaves.',
            'Comenta con tu entrenador cómo te sientes antes de entrenar.',
          ],
          'lifestyleActions': [
            'Descansa y duerme al menos 8 horas esta noche.',
            'Realiza 10 minutos de respiración o relajación.',
          ],
        },
    };
    w
      ..['totalScore'] = total
      ..['averageScore'] = _r1(avg)
      ..['readinessLevel'] = level
      ..['vetoApplied'] = veto
      ..['feedback'] = {...feedback, 'itemAlerts': alerts};
  }

  Map<String, dynamic> _wNew(String athleteId, DateTime day,
      Map<String, int> scores,
      {String? teamId,
      String? observations,
      DateTime? createdAt,
      Map<String, dynamic>? followUp}) {
    final created = (createdAt ?? DateTime.now()).toUtc();
    final w = <String, dynamic>{
      'dailyWellnessId': _newId('99999999'),
      'athleteId': athleteId,
      'athleteName': _wName(athleteId),
      'teamId': teamId,
      'assessmentDate': '${_wDay(day)}T00:00:00',
      'scaleVersion': 2,
      ...scores,
      'observations': observations,
      'createdAt': created.toIso8601String(),
      'updatedAt': null,
      // Ramificaciones del cuestionario (campo nuevo; el backend real aún
      // no lo tiene).
      if (followUp != null) 'followUp': followUp,
    };
    _wCompute(w);
    return w;
  }

  /// Valida las respuestas del cuerpo; devuelve el 400 o las respuestas.
  Object _wAnswers(Map<String, dynamic>? body) {
    final errors = <String, List<String>>{};
    final scores = <String, int>{};
    for (final f in _wFields) {
      final v = body?[f];
      final n = v is num ? v.toInt() : int.tryParse('$v');
      if (n == null || n < 1 || n > 5) {
        errors[f[0].toUpperCase() + f.substring(1)] = [
          'El valor debe estar entre 1 y 5.'
        ];
      } else {
        scores[f] = n;
      }
    }
    if (errors.isNotEmpty) {
      return _Status(400, {
        'success': false,
        'message': 'Revisa las respuestas: hay datos inválidos.',
        'data': errors,
      });
    }
    return scores;
  }

  /// `followUp` del cuerpo, si es un objeto con datos.
  Map<String, dynamic>? _wFollowUp(Map<String, dynamic>? body) {
    final f = body?['followUp'];
    if (f is! Map || f.isEmpty) return null;
    return Map<String, dynamic>.from(f);
  }

  String? _wObs(Map<String, dynamic>? body) {
    final o = body?['observations']?.toString().trim();
    return (o == null || o.isEmpty) ? null : o;
  }

  String? _wTeamOf(String athleteId, Object? requested) {
    final r = requested?.toString();
    if (r != null && r.isNotEmpty) return r;
    for (final e in members.entries) {
      if (e.value.contains(athleteId)) return e.key;
    }
    return null;
  }

  _Status _wNotFound(String msg) =>
      _Status(404, {'success': false, 'message': msg, 'data': null});

  void _seedWellness() {
    final rnd = Random(2010);
    final today = _day(_now);
    // Perfil de bienestar base por atleta (1..5).
    const base = [4.1, 4.4, 3.4, 3.9, 3.0, 3.7];
    for (final (i, a) in athletes.indexed) {
      final b = base[i % base.length];
      for (var d = 14; d >= 1; d--) {
        // Algunos días sin registro (sobre todo fines de semana).
        final day = today.subtract(Duration(days: d));
        if (day.weekday == DateTime.sunday && rnd.nextInt(3) > 0) continue;
        if (rnd.nextInt(10) == 0) continue;
        // Ondas suaves de carga + ruido.
        final wave = sin((d + i) / 2.2) * 0.7;
        final scores = <String, int>{
          for (final f in _wFields)
            f: (b + wave + (rnd.nextDouble() - 0.5) * 1.6).round().clamp(1, 5),
        };
        // De vez en cuando, un item crítico (veto).
        if (rnd.nextInt(9) == 0) {
          scores[_wFields[rnd.nextInt(_wFields.length)]] = 1;
        }
        wellness.add(_wNew(a.id, day, scores,
            teamId: _wTeamOf(a.id, null),
            observations: rnd.nextInt(6) == 0
                ? 'Entrenamiento exigente el día anterior.'
                : null,
            createdAt: day.add(Duration(hours: 7, minutes: rnd.nextInt(90)))));
      }
    }
    // Hoy: ya respondieron todos menos Andrés (atleta demo, que debe
    // responder) y Santiago (pendiente).
    final todayScores = <String, Map<String, int>>{
      athletes[1].id: {'fatigue': 5, 'sleep': 4, 'musclePain': 4, 'stress': 4, 'mood': 5},
      athletes[2].id: {'fatigue': 3, 'sleep': 3, 'musclePain': 2, 'stress': 3, 'mood': 3},
      athletes[3].id: {'fatigue': 2, 'sleep': 1, 'musclePain': 2, 'stress': 2, 'mood': 3},
      athletes[5].id: {'fatigue': 4, 'sleep': 5, 'musclePain': 1, 'stress': 4, 'mood': 4},
    };
    // Ramificaciones de hoy: Camila con dolor de ruta roja y Lucía con
    // estrés (y dolor leve en ambos gemelos, ruta verde).
    final todayFollowUp = <String, Map<String, dynamic>>{
      athletes[5].id: {
        'painAreas': [
          {
            'id': 'deltoides_f',
            'name': 'Deltoides anterior',
            'side': 'right',
            'muscleIds': ['deltoides_der_f'],
          },
        ],
        'painIntensity': 6,
        'painNote': 'Me duele al lanzar por arriba',
        'painNature': ['sharp'],
        'painBehavior': 'duringMovement',
      },
      athletes[3].id: {
        'painAreas': [
          {
            'id': 'gemelo',
            'name': 'Gemelo',
            'side': 'both',
            'muscleIds': ['gemelo_izq', 'gemelo_der'],
          },
        ],
        'painIntensity': 3,
        'painNature': ['heaviness'],
        'painBehavior': 'coldImproves',
        'stressSources': ['sport', 'workStudy'],
      },
    };
    var k = 0;
    todayScores.forEach((id, s) {
      k++;
      wellness.add(_wNew(id, today, s,
          teamId: _wTeamOf(id, null),
          observations: id == athletes[3].id ? 'Dormí muy poco por viaje.' : null,
          createdAt: _now.subtract(Duration(minutes: 25 + k * 17)),
          followUp: todayFollowUp[id]));
    });
  }

  Map<String, dynamic> _wHistory(String athleteId) {
    final recs = wellness.where((w) => w['athleteId'] == athleteId).toList()
      ..sort((a, b) =>
          (b['assessmentDate'] as String).compareTo(a['assessmentDate'] as String));
    double avgOf(String k) => recs.isEmpty
        ? 0.0
        : _r1(recs.map((w) => w[k] as num).reduce((a, b) => a + b) / recs.length);
    int count(String l) => recs.where((w) => w['readinessLevel'] == l).length;
    return {
      'athleteId': athleteId,
      'athleteName': _wName(athleteId),
      'totalRecords': recs.length,
      'averageTotalScore': avgOf('totalScore'),
      'overallAverageScore': avgOf('averageScore'),
      'greenDays': count('Green'),
      'yellowDays': count('Yellow'),
      'redDays': count('Red'),
      'records': recs,
    };
  }

  Map<String, dynamic> _wTeamSummary(String teamId, String day) {
    final ids = members[teamId] ?? const <String>[];
    final done = <Map<String, dynamic>>[];
    final pending = <Map<String, dynamic>>[];
    for (final id in ids) {
      final w = _wFind(id, day);
      if (w != null) {
        done.add(w);
      } else {
        pending.add({'athleteId': id, 'athleteName': _wName(id)});
      }
    }
    const order = {'Red': 0, 'Yellow': 1, 'Green': 2};
    done.sort((a, b) {
      final c = (order[a['readinessLevel']] ?? 3)
          .compareTo(order[b['readinessLevel']] ?? 3);
      return c != 0 ? c : (a['averageScore'] as num).compareTo(b['averageScore'] as num);
    });
    int count(String l) => done.where((w) => w['readinessLevel'] == l).length;
    return {
      'teamId': teamId,
      'date': '${day}T00:00:00',
      'totalAthletes': ids.length,
      'completed': done.length,
      'pending': pending.length,
      'green': count('Green'),
      'yellow': count('Yellow'),
      'red': count('Red'),
      'assessments': done,
      'pendingAthletes': pending,
    };
  }

  void _notif(int n, String sender, String receiver, String type, String msg,
      int hoursAgo,
      {bool read = true, String? ref}) {
    notifications.add({
      'notificationMessageId': _uid('66666666', n),
      'message': msg,
      'image': null,
      'senderId': sender,
      'receiverId': receiver,
      'notificationTypeId': _uid('77777777', type.length),
      'notificationTypeName': type,
      'status': read,
      'referenceId': ref,
      'createdAt': _iso(_now.subtract(Duration(hours: hoursAgo))),
    });
  }

  int _strengthSeq = 0;
  void _seedStrength(
      String teamId, String desc, int daysAgo, List<String> ids, int round) {
    final id = '${100 + ++_strengthSeq}';
    final date = _now.subtract(Duration(days: daysAgo));
    final throws = <Map<String, dynamic>>[];
    for (final aid in ids) {
      final a = athleteById(aid)!;
      final skill = (a.skill + round * 0.035).clamp(0.0, 0.95);
      for (var i = 0; i < _forceBoxes.length; i++) {
        final box = _forceBoxes[i];
        final difficulty = box / 18 * 1.6;
        final raw = skill * 5.0 - difficulty + (_rnd.nextDouble() * 2.8 - 1.4);
        final score = raw.round().clamp(0, 5);
        final r = (5 - score) * 8 + _rnd.nextDouble() * 6;
        final ang = _rnd.nextDouble() * pi * 2;
        throws.add({
          'evaluationDetailStrengthId': _uid('3333aaaa', throws.length + _strengthSeq * 1000),
          'athleteId': aid,
          'athleteName': a.name,
          'boxNumber': box,
          'throwOrder': i + 1,
          'targetDistance': 1.0 + box * 0.5,
          'scoreObtained': score,
          'status': score >= 3,
          'coordinateX': _r1(50 + r * cos(ang)),
          'coordinateY': _r1(50 + r * sin(ang)),
          'observations': null,
        });
      }
    }
    strength.add({
      'id': id,
      'assessStrengthId': id,
      'description': desc,
      'evaluationDate': _iso(date),
      'createdAt': _iso(date),
      'teamId': teamId,
      'coachId': demoCoach.id,
      'athleteIds': ids,
      'throws': throws,
    });
  }

  // ─── Macrociclo ─────────────────────────────────────────────────────
  void _seedMacrocycle(_DemoAthlete a, int n, String name) {
    final macroId = _uid('88888888', n);
    final today = _day(_now);
    final start = today.subtract(Duration(days: today.weekday - 1 + 7 * 8));
    const weeks = 24;
    final end = start.add(const Duration(days: weeks * 7 - 1));
    DateTime wk(int w) => start.add(Duration(days: 7 * (w - 1)));
    DateTime wkEnd(int w) => wk(w).add(const Duration(days: 6));

    final periods = [
      ('Preparatorio General', 'preparatorioGeneral', 1, 8),
      ('Preparatorio Especial', 'preparatorioEspecial', 9, 14),
      ('Competitivo', 'competitivo', 15, 21),
      ('Transición', 'transicion', 22, 24),
    ];
    final mesos = [
      ('Introductorio', 'introductorio', 1, 4, 'Adaptación y técnica base'),
      ('Desarrollador', 'desarrollador', 5, 8, 'Aumentar volumen de lanzamientos'),
      ('Estabilizador', 'estabilizador', 9, 14, 'Consolidar precisión en distancia larga'),
      ('Pre-competitivo', 'precompetitivo', 15, 17, 'Simulación de partidos'),
      ('Competitivo', 'competitivo', 18, 21, 'Máximo rendimiento en campeonato'),
      ('Recuperación', 'recuperacion', 22, 24, 'Descarga y evaluación'),
    ];
    String periodOf(int w) => periods.firstWhere((p) => w >= p.$3 && w <= p.$4).$1;
    String mesoOf(int w) => mesos.firstWhere((m) => w >= m.$3 && w <= m.$4).$1;
    String typeOf(int w) {
      if (w <= 8) return w % 4 == 0 ? 'recuperacion' : (w.isEven ? 'choque' : 'ordinario');
      if (w <= 14) return w % 3 == 0 ? 'activacion' : (w.isEven ? 'choque' : 'ordinario');
      if (w <= 21) return w == 18 || w == 21 ? 'competitivo' : 'activacion';
      return w == 22 ? 'recuperacion' : 'transitorio';
    }

    const dists = {
      'ordinario': [0.15, 0.15, 0.20, 0.20, 0.15, 0.15],
      'choque': [0.20, 0.20, 0.25, 0.15, 0.10, 0.10],
      'recuperacion': [0.25, 0.10, 0.15, 0.15, 0.20, 0.15],
      'activacion': [0.10, 0.15, 0.25, 0.25, 0.10, 0.15],
      'competitivo': [0.05, 0.10, 0.25, 0.30, 0.10, 0.20],
      'transitorio': [0.30, 0.10, 0.10, 0.10, 0.20, 0.20],
    };

    final micros = <Map<String, dynamic>>[];
    for (var w = 1; w <= weeks; w++) {
      final type = typeOf(w);
      final d = dists[type]!;
      final microId = _uid('9999${n.toString().padLeft(4, '0')}', w);
      micros.add({
        'microcycleId': microId,
        'number': w,
        'startDate': _iso(wk(w)),
        'endDate': _iso(wkEnd(w)),
        'weekNumber': w,
        'type': type,
        'mesocycleName': mesoOf(w),
        'periodName': periodOf(w),
        'notes': w == 18 ? 'Semana del Campeonato Nacional' : null,
        'hasPeakPerformance': w == 18,
        'macrocycleId': macroId,
        'trainingDistribution': {
          'fisicaGeneral': d[0],
          'fisicaEspecial': d[1],
          'tecnica': d[2],
          'tactica': d[3],
          'teorica': d[4],
          'psicologica': d[5],
        },
        'microcycleTypeId': type,
        'days': [
          for (final e in _dayPct.entries)
            {'dayOfWeek': e.key, 'throwPercentage': e.value, 'isCustom': false}
        ],
      });
      // Sesiones: lunes, miércoles y viernes.
      for (final (i, dow) in ['Lunes', 'Miercoles', 'Viernes'].indexed) {
        final date = wk(w).add(Duration(days: i * 2));
        final sid = '${n * 1000 + w * 10 + i + 1}';
        final status = date.isBefore(today)
            ? (w % 5 == 0 && i == 2 ? 'Terminada' : 'Finalizada')
            : 'Programada';
        sessions[sid] = _buildSession(sid, microId, dow, date, status, w);
      }
    }

    macrocycles.add({
      'macrocycleId': macroId,
      'athleteId': a.id,
      'athleteName': a.name,
      'name': '$name — ${a.firstName}',
      'startDate': _iso(start),
      'endDate': _iso(end),
      'coachId': demoCoach.id,
      'coachName': nameOf(demoCoach.id),
      'teamId': _team1,
      'teamName': 'Boccia Antioquia',
      'notes': 'Objetivo: podio en el Campeonato Nacional.',
      'createdAt': _iso(start.subtract(const Duration(days: 10))),
      'updatedAt': _iso(start),
      'periods': [
        for (final (i, p) in periods.indexed)
          {
            'macrocyclePeriodId': _uid('8888aaaa', n * 10 + i),
            'name': p.$1,
            'type': p.$2,
            'startDate': _iso(wk(p.$3)),
            'endDate': _iso(wkEnd(p.$4)),
            'weeks': p.$4 - p.$3 + 1,
            'macrocycleId': macroId,
          }
      ],
      'mesocycles': [
        for (final (i, m) in mesos.indexed)
          {
            'mesocycleId': _uid('8888bbbb', n * 10 + i),
            'number': i + 1,
            'name': m.$1,
            'type': m.$2,
            'startDate': _iso(wk(m.$3)),
            'endDate': _iso(wkEnd(m.$4)),
            'weeks': m.$4 - m.$3 + 1,
            'objective': m.$5,
            'macrocycleId': macroId,
          }
      ],
      'events': [
        _event(n, 1, 'Evaluación de control', 'evaluacion', wk(7), wk(7), 'Coliseo de Medellín', macroId),
        _event(n, 2, 'Concentración selección', 'concentracion', wk(10), wk(10).add(const Duration(days: 4)), 'Rionegro', macroId),
        _event(n, 3, 'Campeonato Nacional de Boccia', 'competencia', wk(18), wk(18).add(const Duration(days: 5)), 'Bogotá', macroId),
        _event(n, 4, 'Descanso de fin de temporada', 'descanso', wk(23), wkEnd(24), null, macroId),
      ],
      'microcycles': micros,
    });
  }

  Map<String, dynamic> _event(int n, int i, String name, String type,
          DateTime s, DateTime e, String? loc, String macroId) =>
      {
        'macrocycleEventId': _uid('8888cccc', n * 10 + i),
        'name': name,
        'type': type,
        'startDate': _iso(s),
        'endDate': _iso(e),
        'location': loc,
        'notes': null,
        'macrocycleId': macroId,
      };

  Map<String, dynamic> _buildSession(String sid, String microId, String dow,
      DateTime date, String status, int week) {
    final pct = _dayPct[dow]!;
    const base = 300;
    final st = date.add(const Duration(hours: 15));
    final done = status != 'Programada';
    final secStatus = done ? 'Finalizada' : 'Programada';
    final partsDef = [
      ('Propulsion', [('Calentamiento con lanzamientos cortos', 12), ('Bloque de fuerza a cajones', 18)]),
      ('Saremas', [('Diagonal propia', 14), ('Diagonal contraria', 14)]),
      ('2x1', [('Situaciones de ventaja', 10)]),
      ('Escenarios de juego', [('Final de parcial 3-2', 8), ('Bola de tie-break', 6)]),
    ];
    final maxThrows = (base * pct / 100).round();
    final f = maxThrows * 0.9 / 82;
    var k = 0;
    return {
      'trainingSessionId': sid,
      'microcycleId': microId,
      'dayOfWeek': dow,
      'duration': 120,
      'status': status,
      'startTime': _iso(st),
      'endTime': _iso(st.add(const Duration(hours: 2))),
      'photoEvidence1': null,
      'photoEvidence2': null,
      'photoEvidence3': null,
      'photoEvidence4': null,
      'throwPercentage': pct.toDouble(),
      'totalThrowsBase': base,
      'maxThrows': maxThrows,
      'createdAt': _iso(date.subtract(const Duration(days: 14))),
      'updatedAt': _iso(date.subtract(const Duration(days: 14))),
      'parts': [
        for (final (pi, p) in partsDef.indexed)
          {
            'sessionPartId': '$sid-p$pi',
            'name': p.$1,
            'order': pi + 1,
            'createdAt': _iso(date.subtract(const Duration(days: 14))),
            'sections': [
              for (final s in p.$2)
                {
                  'sessionSectionId': '$sid-s${k++}',
                  'sessionPartId': '$sid-p$pi',
                  'name': s.$1,
                  'numberOfThrows': max(2, (s.$2 * f).round()),
                  'status': secStatus,
                  'isOwnDiagonal': k.isEven,
                  'startTime': null,
                  'endTime': null,
                  'observation': done && k == 2
                      ? 'Buena consistencia en la semana $week.'
                      : null,
                  'createdAt': _iso(date.subtract(const Duration(days: 14))),
                  'updatedAt': null,
                }
            ],
          }
      ],
    };
  }

  // ════════════════════════════════════════════════════════════════════
  // ESTADÍSTICAS DE FUERZA
  // ════════════════════════════════════════════════════════════════════
  List<Map<String, dynamic>> strengthForTeam(String? teamId) => strength
      .where((e) => teamId == null || teamId.isEmpty || e['teamId'] == teamId)
      .toList()
    ..sort((a, b) =>
        (b['evaluationDate'] as String).compareTo(a['evaluationDate'] as String));

  List<Map<String, dynamic>> throwsOf(Map<String, dynamic> ev, [String? athleteId]) =>
      (ev['throws'] as List)
          .cast<Map<String, dynamic>>()
          .where((t) => athleteId == null || t['athleteId'] == athleteId)
          .toList();

  String stateOf(Map<String, dynamic> ev) =>
      (ev['throws'] as List).length >= 36 ? 'Completada' : 'En curso';

  Map<String, dynamic> strengthSummary(Map<String, dynamic> ev) => {
        'id': ev['id'],
        'assessStrengthId': ev['id'],
        'description': ev['description'],
        'evaluationDate': ev['evaluationDate'],
        'createdAt': ev['createdAt'],
        'state': stateOf(ev),
        'stateName': stateOf(ev),
        'teamId': ev['teamId'],
        'teamName': teamById(ev['teamId'] as String)?['nameTeam'],
        'coachId': ev['coachId'],
        'coachName': nameOf(ev['coachId'] as String),
        'athleteCount': (ev['athleteIds'] as List).length,
      };

  Map<String, dynamic> athleteStats(Map<String, dynamic> ev, String aid) {
    final ts = throwsOf(ev, aid);
    Map<String, num> range(int lo, int hi) {
      final r = ts.where((t) {
        final b = t['boxNumber'] as int;
        return b >= lo && b <= hi;
      }).toList();
      final hits = r.where((t) => t['status'] == true).length;
      final pts = r.fold<num>(0, (s, t) => s + (t['scoreObtained'] as num));
      return {
        'n': r.length,
        'eff': r.isEmpty ? 0 : hits / r.length,
        'acc': r.isEmpty ? 0 : pts / (r.length * 5),
        'avg': r.isEmpty ? 0 : pts / r.length,
      };
    }

    final eff = ts.where((t) => t['status'] == true).length;
    final pts = ts.fold<num>(0, (s, t) => s + (t['scoreObtained'] as num));
    final s = range(1, 6), m = range(7, 12), l = range(13, 18);
    // Porcentajes en escala 0-100 (como la API).
    double r3(num v) => (v * 1000).round() / 10;
    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'assessStrengthId': ev['id'],
      'effectivenessPercentage': ts.isEmpty ? 0.0 : r3(eff / ts.length),
      'accuracyPercentage': ts.isEmpty ? 0.0 : r3(pts / (ts.length * 5)),
      'effectiveThrow': eff,
      'failedThrow': ts.length - eff,
      'shortThrow': s['n'],
      'mediumThrow': m['n'],
      'longThrow': l['n'],
      'shortEffectivenessPercentage': r3(s['eff']!),
      'mediumEffectivenessPercentage': r3(m['eff']!),
      'longEffectivenessPercentage': r3(l['eff']!),
      'shortAccuracyPercentage': r3(s['acc']!),
      'mediumAccuracyPercentage': r3(m['acc']!),
      'longAccuracyPercentage': r3(l['acc']!),
      'shortThrowAccuracy': _r1(s['avg']!),
      'mediumThrowAccuracy': _r1(m['avg']!),
      'longThrowAccuracy': _r1(l['avg']!),
    };
  }

  /// Efectividad (%) de un atleta en una evaluación, o null si no participó.
  double? effOf(Map<String, dynamic> ev, String aid) {
    final ts = throwsOf(ev, aid);
    if (ts.isEmpty) return null;
    return _r1(ts.where((t) => t['status'] == true).length / ts.length * 100);
  }

  List<double> effHistory(String aid, String? teamId) => strengthForTeam(teamId)
      .reversed
      .map((e) => effOf(e, aid))
      .whereType<double>()
      .toList();

  // ════════════════════════════════════════════════════════════════════
  // DIRECCIÓN Y SAREMAS+ (lanzamientos simulados para las estadísticas)
  // ════════════════════════════════════════════════════════════════════
  final _rndEval = Random(4242);

  /// evalId → atleta → lanzamientos.
  final dirThrows = <String, Map<String, List<Map<String, dynamic>>>>{};
  final sarThrows = <String, Map<String, List<Map<String, dynamic>>>>{};

  static const _dirDistances = ['short', 'medium', 'long'];
  static const _dirDifficulty = {'short': 0.2, 'medium': 0.7, 'long': 1.2};

  void _seedDirectionThrows(Map<String, dynamic> ev, int round) {
    final byAthlete = <String, List<Map<String, dynamic>>>{};
    for (final aid in (ev['athletes'] as List).cast<String>()) {
      final a = athleteById(aid);
      if (a == null) continue;
      final idx = athletes.indexOf(a);
      final skill = (a.skill + round * 0.04).clamp(0.0, 0.95);
      final leftBias = 0.25 + (idx % 3) * 0.25; // tendencia lateral propia
      final list = <Map<String, dynamic>>[];
      for (var n = 0; n < 36; n++) {
        final dist = _dirDistances[n ~/ 12];
        final raw = skill * 5.0 -
            _dirDifficulty[dist]! +
            (_rndEval.nextDouble() * 2.8 - 1.4);
        final score = raw.round().clamp(0, 5);
        String? dev;
        if (score < 3 && _rndEval.nextDouble() < 0.85) {
          dev = _rndEval.nextDouble() < leftBias ? 'left' : 'right';
        }
        list.add({'distance': dist, 'score': score, 'deviation': dev});
      }
      byAthlete[aid] = list;
    }
    dirThrows[ev['assessDirectionId'] as String] = byAthlete;
  }

  /// Formato `DirectionStatistics` / `AthleteStrength` (porcentajes 0-100).
  Map<String, dynamic> directionStats(Map<String, dynamic> ev, String aid) {
    final ts = dirThrows[ev['assessDirectionId']]?[aid] ?? const [];
    double p(num part, num whole) => whole == 0 ? 0.0 : _r1(part / whole * 100);
    final out = <String, dynamic>{
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'assessDirectionId': ev['assessDirectionId'],
      'evaluationDate': ev['evaluationDate'],
    };
    var eff = 0, pts = 0, right = 0, left = 0;
    const names = {'short': 'short', 'medium': 'medium', 'long': 'long'};
    for (final d in _dirDistances) {
      final r = ts.where((t) => t['distance'] == d).toList();
      final e = r.where((t) => (t['score'] as int) >= 3).length;
      final sc = r.fold<int>(0, (s, t) => s + (t['score'] as int));
      final rr = r.where((t) => t['deviation'] == 'right').length;
      final ll = r.where((t) => t['deviation'] == 'left').length;
      eff += e;
      pts += sc;
      right += rr;
      left += ll;
      final k = names[d]!;
      out['${k}Throw'] = r.length;
      out['${k}EffectivenessPercentage'] = p(e, r.length);
      out['${k}AccuracyPercentage'] = p(sc, r.length * 5);
      out['${k}ThrowAccuracy'] = r.isEmpty ? 0.0 : _r1(sc / r.length);
      out['${k}DeviatedRight'] = rr;
      out['${k}DeviatedLeft'] = ll;
    }
    return out
      ..['effectivenessPercentage'] = p(eff, ts.length)
      ..['accuracyPercentage'] = p(pts, ts.length * 5)
      ..['effectiveThrow'] = eff
      ..['failedThrow'] = ts.length - eff
      ..['totalDeviatedRight'] = right
      ..['totalDeviatedLeft'] = left
      ..['deviatedRightPercentage'] = p(right, ts.length)
      ..['deviatedLeftPercentage'] = p(left, ts.length);
  }

  /// Efectividad (%) de un atleta en una evaluación de dirección.
  double? dirEffOf(Map<String, dynamic> ev, String aid) {
    final ts = dirThrows[ev['assessDirectionId']]?[aid];
    if (ts == null || ts.isEmpty) return null;
    return _r1(ts.where((t) => (t['score'] as int) >= 3).length / ts.length * 100);
  }

  /// Componente técnico de cada lanzamiento (como `kSaremasComponentPerThrow`).
  static const _sarComponents = [
    'Salida', 'Romper', 'Arrimar', 'Empujar A', 'Sapito Ras', 'Montar', 'Penal', //
    'Romper', 'Arrimar', 'Empujar F', 'Romper AE', 'Apoyar', 'Empujar A', 'Penal',
    'Romper', 'Arrimar', 'Empujar A', 'Empujar LA', 'Sapito AE', 'Arrimar', 'Penal',
    'Salida', 'Romper', 'Arrimar', 'Empujar A', 'Arrima R Zona', 'Libre Entrega', 'Penal',
  ];
  static const _sarDifficulty = {
    'Salida': 0.6,
    'Romper': 1.0,
    'Arrimar': 0.4,
    'Empujar A': 0.9,
    'Empujar F': 1.0,
    'Empujar LA': 1.1,
    'Sapito Ras': 1.3,
    'Sapito AE': 1.4,
    'Montar': 1.5,
    'Apoyar': 0.7,
    'Romper AE': 1.2,
    'Arrima R Zona': 0.8,
    'Libre Entrega': 0.5,
    'Penal': 0.2,
  };
  static const _sarTags = ['Fuerza', 'Dirección', 'Cadencia'];

  void _seedSaremasThrows(Map<String, dynamic> ev, int round) {
    final byAthlete = <String, List<Map<String, dynamic>>>{};
    for (final aid in (ev['athletes'] as List).cast<String>()) {
      final a = athleteById(aid);
      if (a == null) continue;
      final skill = (a.skill + round * 0.04).clamp(0.0, 0.95);
      final list = <Map<String, dynamic>>[];
      for (var n = 1; n <= 28; n++) {
        final comp = _sarComponents[n - 1];
        final block = (n - 1) ~/ 7 + 1;
        final raw = skill * 5.2 -
            _sarDifficulty[comp]! +
            (_rndEval.nextDouble() * 3.0 - 1.5);
        final score = raw.round().clamp(0, 5);
        final tags = <String>{
          if (score <= 2) _sarTags[_rndEval.nextInt(_sarTags.length)],
          if (score <= 1 && _rndEval.nextBool()) _sarTags[_rndEval.nextInt(_sarTags.length)],
        }.toList();
        list.add({
          'throwNumber': n,
          'diagonal': block.isOdd ? 'Roja' : 'Azul',
          'block': block,
          'technicalComponent': comp,
          'scoreObtained': score,
          'failureTags': tags,
          if (comp == 'Salida') ...{
            'estimatedDistance':
                _r2(0.12 + (5 - score) * 0.11 + _rndEval.nextDouble() * 0.1),
            'distanceToLaunchPoint': _r2(4.2 + _rndEval.nextDouble() * 2.6),
          },
        });
      }
      byAthlete[aid] = list;
    }
    sarThrows[ev['saremasEvalId'] as String] = byAthlete;
  }

  double _r2(num v) => (v * 100).round() / 100;

  /// Puntaje total SAREMAS+ (sobre 140) de un atleta, o null.
  int? sarTotalOf(Map<String, dynamic> ev, String aid) {
    final ts = sarThrows[ev['saremasEvalId']]?[aid];
    if (ts == null || ts.isEmpty) return null;
    return ts.fold<int>(0, (s, t) => s + (t['scoreObtained'] as int));
  }

  /// `GetEvaluationStatistics` de SAREMAS+ (formato del informe).
  Map<String, dynamic> saremasEvalStats(Map<String, dynamic> ev) {
    final all = [
      for (final l in (sarThrows[ev['saremasEvalId']] ?? const {}).values) ...l
    ];
    Map<String, dynamic> bucket(Iterable<Map<String, dynamic>> ts) {
      final total = ts.fold<int>(0, (s, t) => s + (t['scoreObtained'] as int));
      return {
        'total': total,
        'average': ts.isEmpty ? 0.0 : _r2(total / ts.length),
        'count': ts.length,
      };
    }

    Map<String, dynamic> group(String Function(Map<String, dynamic>) key) {
      final keys = <String>[];
      for (final t in all) {
        if (!keys.contains(key(t))) keys.add(key(t));
      }
      return {for (final k in keys) k: bucket(all.where((t) => key(t) == k))};
    }

    final tags = <String, int>{};
    for (final t in all) {
      for (final tag in (t['failureTags'] as List).cast<String>()) {
        tags[tag] = (tags[tag] ?? 0) + 1;
      }
    }
    final salida = all.where((t) => t['estimatedDistance'] != null).toList();
    final dists = salida.map((t) => t['estimatedDistance'] as double).toList();
    final launch = salida.map((t) => t['distanceToLaunchPoint'] as double).toList();
    final total = all.fold<int>(0, (s, t) => s + (t['scoreObtained'] as int));
    final n = (sarThrows[ev['saremasEvalId']] ?? const {}).length;
    return {
      'saremasEvalId': ev['saremasEvalId'],
      'totalScore': total,
      'maxPossibleScore': 140 * (n == 0 ? 1 : n),
      'averageScore': all.isEmpty ? 0.0 : _r2(total / all.length),
      'throwsCompleted': all.length,
      'athletesEvaluated': n,
      'scoreByDiagonal': group((t) => 'Diagonal ${t['diagonal']}'),
      'scoreByComponent': group((t) => t['technicalComponent'] as String),
      'scoreByBlock': group((t) => 'Bloque ${t['block']}'),
      'failureTagFrequency': tags,
      'salidaMetrics': salida.isEmpty
          ? null
          : {
              'averageDistance': _r2(dists.reduce((a, b) => a + b) / dists.length),
              'minDistance': dists.reduce(min),
              'maxDistance': dists.reduce(max),
              'averageLaunchDistance':
                  _r2(launch.reduce((a, b) => a + b) / launch.length),
              'averageDistanceToLaunchPoint':
                  _r2(launch.reduce((a, b) => a + b) / launch.length),
              'totalMeasurements': salida.length,
            },
    };
  }

  List<Map<String, dynamic>> _saremasForTeam(String teamId) => saremas
      .where((e) => e['teamId'] == teamId)
      .toList()
    ..sort((a, b) =>
        (a['evaluationDate'] as String).compareTo(b['evaluationDate'] as String));

  /// `Statistics/SaremasTeamStats/{teamId}`.
  Map<String, dynamic> saremasTeamStats(String teamId) {
    final evs = _saremasForTeam(teamId);
    final rows = <Map<String, dynamic>>[];
    for (final aid in members[teamId] ?? const <String>[]) {
      final mine = [
        for (final e in evs)
          if (sarTotalOf(e, aid) != null) (e, sarTotalOf(e, aid)!)
      ];
      if (mine.isEmpty) continue;
      rows.add({
        'athleteId': aid,
        'athleteName': nameOf(aid),
        'evaluationsCompleted': mine.length,
        'averageScore':
            _r1(mine.map((x) => x.$2).reduce((a, b) => a + b) / mine.length),
        'bestScore': mine.map((x) => x.$2).reduce(max),
        'lastEvaluationDate': mine.last.$1['evaluationDate'],
      });
    }
    final avgs = rows.map((r) => r['averageScore'] as double).toList();
    return {
      'teamId': teamId,
      'teamName': teamById(teamId)?['nameTeam'],
      'totalEvaluations': evs.length,
      'completedEvaluations': evs.where((e) => sarThrows[e['saremasEvalId']]?.isNotEmpty ?? false).length,
      'averageTeamScore':
          avgs.isEmpty ? 0.0 : _r1(avgs.reduce((a, b) => a + b) / avgs.length),
      'athleteStats': rows,
    };
  }

  /// `Statistics/SaremasAthleteStats/{athleteId}`.
  Map<String, dynamic> saremasAthleteStats(String aid) {
    final evs = [...saremas]..sort((a, b) =>
        (a['evaluationDate'] as String).compareTo(b['evaluationDate'] as String));
    final pts = <Map<String, dynamic>>[
      for (final e in evs)
        if (sarTotalOf(e, aid) != null)
          {
            'saremasEvalId': e['saremasEvalId'],
            'evaluationDate': e['evaluationDate'],
            'description': e['description'],
            'totalScore': sarTotalOf(e, aid),
            'averageScore': _r2(sarTotalOf(e, aid)! / 28),
          }
    ];
    final totals = pts.map((p) => p['totalScore'] as int).toList();
    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'totalEvaluations': pts.length,
      'evolutionPoints': pts,
      'overallAverage':
          totals.isEmpty ? 0.0 : _r1(totals.reduce((a, b) => a + b) / totals.length),
      // Variación del promedio por lanzamiento entre la primera y la última.
      'trend': totals.length < 2 ? 0.0 : _r2((totals.last - totals.first) / 28),
    };
  }

  /// `Statistics/TeamStrengthStats/{teamId}`: último resultado de fuerza de
  /// cada atleta del equipo y promedios.
  Map<String, dynamic> teamStrengthStats(String teamId) {
    final evs = strengthForTeam(teamId);
    final rows = <Map<String, dynamic>>[];
    for (final aid in members[teamId] ?? const <String>[]) {
      final ev = evs.where((e) => throwsOf(e, aid).isNotEmpty).firstOrNull;
      if (ev == null) continue;
      rows.add({...athleteStats(ev, aid), 'evaluationDate': ev['evaluationDate']});
    }
    double avg(String k) => rows.isEmpty
        ? 0.0
        : _r1(rows.map((r) => r[k] as num).reduce((a, b) => a + b) / rows.length);
    String cap(String k) => k[0].toUpperCase() + k.substring(1);
    return {
      'teamId': teamId,
      'teamName': teamById(teamId)?['nameTeam'],
      'athletes': rows,
      'teamAverages': {
        for (final k in [
          'effectivenessPercentage',
          'accuracyPercentage',
          'effectiveThrow',
          'failedThrow',
          'shortThrow',
          'mediumThrow',
          'longThrow',
          'shortEffectivenessPercentage',
          'mediumEffectivenessPercentage',
          'longEffectivenessPercentage',
          'shortAccuracyPercentage',
          'mediumAccuracyPercentage',
          'longAccuracyPercentage',
        ])
          'average${cap(k)}': avg(k),
        'totalAthletes': rows.length,
      },
    };
  }

  /// Resultados (%) de todas las pruebas de un equipo, con fecha y tipo.
  List<Map<String, dynamic>> _teamTestResults(String teamId) {
    final out = <Map<String, dynamic>>[];
    bool inTeam(Map<String, dynamic> e) => teamId.isEmpty || e['teamId'] == teamId;
    for (final ev in strengthForTeam(teamId)) {
      for (final id in (ev['athleteIds'] as List).cast<String>()) {
        final eff = effOf(ev, id);
        if (eff != null) out.add(_testRow(ev['id'], 'Fuerza', id, eff, ev));
      }
    }
    for (final ev in direction.where(inTeam)) {
      for (final id in (ev['athletes'] as List).cast<String>()) {
        final eff = dirEffOf(ev, id);
        if (eff != null) {
          out.add(_testRow(ev['assessDirectionId'], 'Dirección', id, eff, ev));
        }
      }
    }
    for (final ev in saremas.where(inTeam)) {
      for (final id in (ev['athletes'] as List).cast<String>()) {
        final t = sarTotalOf(ev, id);
        if (t != null) {
          out.add(_testRow(ev['saremasEvalId'], 'SAREMAS+', id, _r1(t / 140 * 100), ev));
        }
      }
    }
    out.sort((a, b) => (b['testDate'] as String).compareTo(a['testDate'] as String));
    return out;
  }

  Map<String, dynamic> _testRow(Object? evalId, String type, String aid,
          double score, Map<String, dynamic> ev) =>
      {
        'evaluationId': evalId,
        'testType': type,
        'athleteId': aid,
        'athleteName': nameOf(aid),
        'effectiveness': score,
        'score': score,
        'status': 'Completada',
        'date': _ddmmyyyy(DateTime.parse(ev['evaluationDate'] as String)),
        'testDate': ev['evaluationDate'],
      };

  // ════════════════════════════════════════════════════════════════════
  // RUTAS
  // ════════════════════════════════════════════════════════════════════
  String _q(http.BaseRequest req, String k) =>
      req.url.queryParameters[k] ?? '';

  String get _me => client._current?.id ?? demoCoach.id;

  /// El usuario actual no tiene equipos (usuarios nuevos del demo).
  bool get _meHasNoTeams => !teams.any((t) =>
      t['coachId'] == _me || (members[t['teamId']] ?? const []).contains(_me));

  /// Para usuarios sin equipo, las estadísticas generales salen vacías
  /// (si no, los cálculos sin teamId devolverían los datos de todos).
  Map<String, _Handler> routes() {
    final raw = {...planningRoutes(), ...trainingRoutes(), ...notificationRoutes(), ...oscarNewRoutes(), ...ejBancoRoutes(), ...ejComunidadRoutes(), ...ejLogrosBocciasRoutes(), ...ejVivoDispoRoutes(), ...ejCompartirRoutes(), ...equipoRoutes(),
        ...competenciasRoutes(), ...entidadRoutes(), ..._routesRaw()};
    const empty = <String, Object>{
      'GET /Statistics/DashboardIndicators': {
        'totalAthletes': 0,
        'totalEvaluations': 0,
        'avgEffectiveness': 0.0,
        'pendingEvaluations': 0,
        'totalTeams': 0,
      },
      'GET /Statistics/TopPerformanceAthletes': <Object>[],
      'GET /Statistics/RecentTests': <Object>[],
      'GET /Statistics/MonthlyEvolution': <Object>[],
    };
    return {
      for (final e in raw.entries)
        e.key: empty.containsKey(e.key)
            ? (req, body, m) => _q(req, 'teamId').isEmpty && _meHasNoTeams
                ? empty[e.key]
                : e.value(req, body, m)
            : e.value,
    };
  }

  Map<String, _Handler> _routesRaw() => {
        // ── Bienestar (v1, McLean 2010) ───────────────────────────────
        'GET /v1/wellness/questionnaire': (req, body, m) => _wQuestionnaire,
        'GET /v1/wellness/me/today': (req, body, m) {
          final today = _wDay(_now);
          final isAthlete = _wIsAthlete(_me);
          final w = isAthlete ? _wFind(_me, today) : null;
          return {
            'date': '${today}T00:00:00',
            'timeZone': req.headers['X-Time-Zone'] ??
                req.headers['x-time-zone'] ??
                'America/Bogota',
            'required': isAthlete,
            'completed': w != null,
            'mustComplete': isAthlete && w == null,
            'assessment': w,
          };
        },
        'POST /v1/wellness/me': (req, body, m) {
          if (!_wIsAthlete(_me)) {
            return _Status(403, {
              'success': false,
              'message': 'Solo los atletas responden el cuestionario.',
            });
          }
          final today = _day(_now);
          final existing = _wFind(_me, _wDay(today));
          if (existing != null) {
            return _Status(409, {
              'success': false,
              'message': 'Ya respondiste el cuestionario de hoy.',
              'data': existing,
            });
          }
          final scores = _wAnswers(body);
          if (scores is _Status) return scores;
          final w = _wNew(_me, today, scores as Map<String, int>,
              teamId: _wTeamOf(_me, body?['teamId']),
              observations: _wObs(body),
              followUp: _wFollowUp(body));
          wellness.add(w);
          return _Status(201, {'success': true, 'message': 'Registro creado', 'data': w});
        },
        'POST /v1/wellness': (req, body, m) {
          final athleteId = body?['athleteId']?.toString() ?? '';
          if (!_wIsAthlete(athleteId)) {
            return _Status(400, {
              'success': false,
              'message': 'El atleta no existe.',
              'data': {'AthleteId': ['El atleta no existe.']},
            });
          }
          final today = _day(_now);
          final day = body?['assessmentDate'] == null
              ? today
              : (DateTime.tryParse(body!['assessmentDate'].toString()) ?? today);
          if (_day(day).isAfter(today)) {
            return _Status(400, {
              'success': false,
              'message': 'No se puede registrar un día futuro.',
              'data': {'AssessmentDate': ['No se puede registrar un día futuro.']},
            });
          }
          if (_wFind(athleteId, _wDay(day)) != null) {
            return _Status(409, {
              'success': false,
              'message': 'El atleta ya tiene un registro para ese día.',
            });
          }
          final scores = _wAnswers(body);
          if (scores is _Status) return scores;
          final w = _wNew(athleteId, _day(day), scores as Map<String, int>,
              teamId: _wTeamOf(athleteId, body?['teamId']),
              observations: _wObs(body));
          wellness.add(w);
          return _Status(201, {'success': true, 'message': 'Registro creado', 'data': w});
        },
        'GET /v1/wellness/([^/]+)': (req, body, m) =>
            _wById(m.group(1)!) ?? _wNotFound('No se encontró el registro.'),
        'PUT /v1/wellness/([^/]+)': (req, body, m) {
          final w = _wById(m.group(1)!);
          if (w == null) return _wNotFound('No se encontró el registro.');
          final scores = _wAnswers(body);
          if (scores is _Status) return scores;
          final followUp = _wFollowUp(body);
          if (followUp == null) {
            w.remove('followUp');
          } else {
            w['followUp'] = followUp;
          }
          w
            ..addAll(scores as Map<String, int>)
            ..['observations'] = _wObs(body)
            ..['updatedAt'] = DateTime.now().toUtc().toIso8601String();
          _wCompute(w);
          return w;
        },
        'GET /v1/athletes/([^/]+)/wellness': (req, body, m) =>
            _wHistory(m.group(1)!),
        'GET /v1/athletes/([^/]+)/wellness/today': (req, body, m) =>
            _wFind(m.group(1)!, _wDay(_now)) ??
            _wNotFound('El atleta aún no ha respondido el cuestionario de hoy.'),
        'GET /v1/athletes/([^/]+)/wellness/(\\d{4}-\\d{2}-\\d{2})': (req, body, m) =>
            _wFind(m.group(1)!, m.group(2)!) ??
            _wNotFound('No hay registro de bienestar para ese día.'),
        'GET /v1/teams/([^/]+)/wellness/summary': (req, body, m) {
          final teamId = m.group(1)!;
          if (teamById(teamId) == null) {
            return _wNotFound('No se encontró el equipo.');
          }
          final date = _q(req, 'date');
          return _wTeamSummary(
              teamId,
              RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)
                  ? date
                  : _wDay(_now));
        },
        // ── Usuario ───────────────────────────────────────────────────
        'GET /User': (req, body, m) {
          final u = client._current ?? demoCoach;
          return {...u.toJson(), ...?profileEdits[u.id]};
        },
        'PUT /User/UpdateUserInfo': (req, body, m) {
          final u = client._current ?? demoCoach;
          final edits = profileEdits.putIfAbsent(u.id, () => {});
          body?.forEach((k, v) {
            if (v != null && k != 'userId') edits[k] = v;
          });
          return {...u.toJson(), ...edits};
        },
        'POST /User/ValidateEmail': (req, body, m) => {'exists': false},
        'POST /User/AddAthlete': (req, body, m) {
          final id = _newId('11111111');
          final a = _DemoAthlete(
              id,
              body?['firstName'] as String? ?? 'Nuevo',
              body?['lastName'] as String? ?? 'Atleta',
              body?['email'] as String? ?? 'nuevo@demo.com',
              'BC1',
              body?['dni'] as String? ?? id.substring(id.length - 8),
              0.6);
          athletes.add(a);
          final team = body?['teamId'] as String?;
          members[team != null && team.isNotEmpty ? team : _team1]?.add(id);
          return a.toJson();
        },
        'POST /User/SearchAthletesForNameAndTeams': (req, body, m) {
          final q = (body?['firstName'] as String? ?? '').toLowerCase();
          return athletes
              .where((a) => a.name.toLowerCase().contains(q))
              .map((a) => a.toJson())
              .toList();
        },

        // ── Equipos ───────────────────────────────────────────────────
        'GET /v1/users/([^/]+)/teams': (req, body, m) {
          final uid = m.group(1)!;
          return teams
              .where((t) =>
                  t['coachId'] == uid || (members[t['teamId']] ?? []).contains(uid))
              .map(teamJson)
              .toList();
        },
        'GET /v1/teams/([^/]+)/members': (req, body, m) {
          final role = _q(req, 'roleId');
          if (role == AppConstants.roleCoachId) return [demoCoach.toJson()];
          return (members[m.group(1)] ?? [])
              .map((id) => athleteById(id))
              .whereType<_DemoAthlete>()
              .map((a) => a.toJson())
              .toList();
        },
        'POST /v1/teams/([^/]+)/members': (req, body, m) {
          final list = members.putIfAbsent(m.group(1)!, () => []);
          final uid = body?['userId'] as String?;
          if (uid != null && !list.contains(uid)) list.add(uid);
          return {'teamId': m.group(1), 'userId': uid};
        },
        'GET /v1/teams/([^/]+)/strength-statistics/recent': (req, body, m) {
          final evs = strengthForTeam(m.group(1));
          if (evs.isEmpty) return null;
          return {
            ...strengthSummary(evs.first),
            'statistics': [
              for (final id in evs.first['athleteIds'] as List)
                athleteStats(evs.first, id as String)
            ],
          };
        },
        'GET /v1/teams/([^/]+)': (req, body, m) {
          final t = teamById(m.group(1)!);
          return t == null ? _Status(404, {'success': false, 'message': 'No encontrado'}) : teamJson(t);
        },
        'PUT /v1/teams/([^/]+)': (req, body, m) {
          final t = teamById(m.group(1)!);
          if (t != null && body != null) {
            for (final k in ['image', 'bc1', 'bc2', 'bc3', 'bc4', 'country', 'region', 'countryCode', 'subdivisionCode', 'municipalityCode', 'city']) {
              if (body[k] != null) t[k] = body[k];
            }
            t['updatedAt'] = _iso(_now);
          }
          return true;
        },
        'POST /v1/teams': (req, body, m) {
          final id = _newId('22222222');
          teams.add({
            'teamId': id,
            'nameTeam': body?['nameTeam'] ?? 'Nuevo equipo',
            'description': body?['description'],
            'coachId': body?['coachId'] ?? _me,
            'status': true,
            'image': body?['image'],
            for (final k in ['bc1', 'bc2', 'bc3', 'bc4', 'pairs', 'teams'])
              k: body?[k] ?? false,
            'country': body?['country'],
            'region': body?['region'],
            for (final k in ['countryCode', 'subdivisionCode', 'municipalityCode', 'city'])
              k: body?[k],
            'createdAt': _iso(_now),
            'updatedAt': _iso(_now),
          });
          members[id] = [];
          return id;
        },

        // ── Estadísticas (dashboard) ──────────────────────────────────
        'GET /Statistics/DashboardIndicators': (req, body, m) {
          final teamId = _q(req, 'teamId');
          final ids = teamId.isEmpty
              ? athletes.map((a) => a.id).toList()
              : (members[teamId] ?? <String>[]);
          final evs = strengthForTeam(teamId);
          final latest = evs.isEmpty ? null : evs.first;
          final effs = latest == null
              ? <double>[]
              : ids.map((id) => effOf(latest, id)).whereType<double>().toList();
          final recent = _now.subtract(const Duration(days: 21));
          final evaluatedRecently = evs
              .where((e) => DateTime.parse(e['evaluationDate'] as String).isAfter(recent))
              .expand((e) => (e['athleteIds'] as List).cast<String>())
              .toSet();
          bool inTeam(Map<String, dynamic> e) => teamId.isEmpty || e['teamId'] == teamId;
          final avgEff =
              effs.isEmpty ? 0.0 : _r1(effs.reduce((a, b) => a + b) / effs.length);
          final pending = ids.where((id) => !evaluatedRecently.contains(id)).length;
          final tests = _teamTestResults(teamId);
          final active = tests
              .where((t) => DateTime.parse(t['testDate'] as String)
                  .isAfter(_now.subtract(const Duration(days: 30))))
              .map((t) => t['athleteId'])
              .toSet()
              .where(ids.contains)
              .length;
          return {
            'totalAthletes': ids.length,
            'totalEvaluations': evs.length +
                direction.where(inTeam).length +
                saremas.where(inTeam).length,
            'avgEffectiveness': avgEff,
            'pendingEvaluations': pending,
            'totalTeams': teams.where((t) => t['coachId'] == _me).length,
            // Campos del módulo de estadísticas / informe PDF.
            'activeAthletes': active,
            'completedTests': tests.length,
            'generalAverage': tests.isEmpty
                ? 0.0
                : _r1(tests.map((t) => t['score'] as double).reduce((a, b) => a + b) /
                    tests.length),
            'pendingTasks': pending,
          };
        },
        'GET /Statistics/TopPerformanceAthletes': (req, body, m) {
          final teamId = _q(req, 'teamId');
          final limit = int.tryParse(_q(req, 'limit')) ?? 5;
          final ids = teamId.isEmpty ? athletes.map((a) => a.id) : (members[teamId] ?? []);
          final rows = <Map<String, dynamic>>[];
          for (final id in ids) {
            final h = effHistory(id, teamId);
            if (h.isEmpty) continue;
            final lastEv = strengthForTeam(teamId)
                .where((e) => effOf(e, id) != null)
                .firstOrNull;
            rows.add({
              'athleteId': id,
              'athleteName': nameOf(id),
              'category': athleteById(id)?.category,
              'effectiveness': h.last,
              'performanceScore': h.last,
              'lastEvaluationDate': lastEv?['evaluationDate'],
              'trend': h.length > 1 ? (h.last - h[h.length - 2]).round() : 0,
              'evaluations': h.length,
            });
          }
          rows.sort((a, b) =>
              (b['effectiveness'] as double).compareTo(a['effectiveness'] as double));
          return rows.take(limit).toList();
        },
        'GET /Statistics/RecentTests': (req, body, m) {
          final teamId = _q(req, 'teamId');
          final limit = int.tryParse(_q(req, 'limit')) ?? 10;
          return _teamTestResults(teamId).take(limit).toList();
        },
        // Lista por mes (formato del informe); solo meses con pruebas.
        'GET /Statistics/MonthlyEvolution': (req, body, m) {
          final teamId = _q(req, 'teamId');
          final n = int.tryParse(_q(req, 'months')) ?? 6;
          const names = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
          final tests = _teamTestResults(teamId);
          final months = <Map<String, dynamic>>[];
          for (var i = n - 1; i >= 0; i--) {
            final d = DateTime(_now.year, _now.month - i);
            final inMonth = tests.where((t) {
              final ed = DateTime.parse(t['testDate'] as String);
              return ed.year == d.year && ed.month == d.month;
            }).toList();
            if (inMonth.isEmpty) continue;
            final evals = inMonth.map((t) => t['evaluationId']).toSet().length;
            final avg = _r1(inMonth.map((t) => t['score'] as double).reduce((a, b) => a + b) /
                inMonth.length);
            months.add({
              'month': names[d.month - 1],
              'year': d.year,
              'periodStart': _iso(d),
              'evaluations': evals,
              'testsCount': inMonth.length,
              'avgEffectiveness': avg,
              'averagePerformance': avg,
            });
          }
          return months;
        },
        'GET /Statistics/AthleteFullDashboard/([^/]+)': (req, body, m) =>
            athleteDashboard(m.group(1)!),
        // Historial de fuerza del atleta (un punto por evaluación).
        'GET /Statistics/AthleteStats/([^/]+)': (req, body, m) {
          final aid = m.group(1)!;
          final evs = strength.where((e) => throwsOf(e, aid).isNotEmpty).toList()
            ..sort((a, b) => (a['evaluationDate'] as String)
                .compareTo(b['evaluationDate'] as String));
          return [
            for (final e in evs)
              {
                ...athleteStats(e, aid),
                'description': e['description'],
                'evaluationDate': e['evaluationDate'],
              }
          ];
        },
        'GET /Statistics/TeamStrengthStats/([^/]+)': (req, body, m) =>
            teamStrengthStats(m.group(1)!),
        'GET /Statistics/TeamStrengthStatsIndividualized/([^/]+)': (req, body, m) =>
            teamStrengthStats(m.group(1)!),
        'GET /Statistics/SaremasTeamStats/([^/]+)': (req, body, m) =>
            saremasTeamStats(m.group(1)!),
        'GET /Statistics/SaremasAthleteStats/([^/]+)': (req, body, m) =>
            saremasAthleteStats(m.group(1)!),
        'GET /Statistics/NextSession/([^/]+)': (req, body, m) {
          final next = _athleteSessions(null)
              .where((s) => s['status'] == 'Programada')
              .toList();
          return next.isEmpty ? null : next.first;
        },

        // ── Evaluaciones de fuerza ────────────────────────────────────
        'GET /AssessStrength/CoachHasEvaluations/([^/]+)': (req, body, m) => {
              'hasEvaluations': strength.any((e) => e['coachId'] == m.group(1)),
              'count': strength.where((e) => e['coachId'] == m.group(1)).length,
            },
        'GET /AssessStrength/GetActiveEvaluation/([^/]+)/([^/]+)': (req, body, m) => null,
        // Sin teamId: la tarjeta de la app lo pinta como «Equipo #<uuid>».
        'GET /AssessStrength/GetTeamEvaluations/([^/]+)': (req, body, m) =>
            strengthForTeam(m.group(1))
                .map((e) => strengthSummary(e)..remove('teamId'))
                .toList(),
        'GET /AssessStrength/GetEvaluationStatistics/([^/]+)': (req, body, m) {
          final ev = strength.where((e) => e['id'] == m.group(1)).firstOrNull;
          if (ev == null) return <dynamic>[];
          final ids = {
            ...(ev['athleteIds'] as List).cast<String>(),
            ...throwsOf(ev).map((t) => t['athleteId'] as String),
          };
          return [for (final id in ids) if (throwsOf(ev, id).isNotEmpty) athleteStats(ev, id)];
        },
        'GET /AssessStrength/GetEvaluationDetails/([^/]+)': (req, body, m) {
          final ev = strength.where((e) => e['id'] == m.group(1)).firstOrNull;
          if (ev == null) return null;
          return {
            ...strengthSummary(ev),
            'athletes': [
              for (final id in (ev['athleteIds'] as List).cast<String>())
                {'athleteId': id, 'athleteName': nameOf(id)}
            ],
            'throws': ev['throws'],
          };
        },
        'POST /AssessStrength/AddEvaluation': (req, body, m) {
          final id = '${100 + ++_strengthSeq}';
          strength.add({
            'id': id,
            'assessStrengthId': id,
            'description': body?['description'] ?? 'Nueva evaluación',
            'evaluationDate': _iso(_now),
            'createdAt': _iso(_now),
            'teamId': body?['teamId'] ?? _team1,
            'coachId': body?['coachId'] ?? _me,
            'athleteIds': <String>[],
            'throws': <Map<String, dynamic>>[],
          });
          return {'assessStrengthId': id};
        },
        'POST /AssessStrength/AthletesToEvaluated': (req, body, m) {
          final ev = strength.where((e) => e['id'] == body?['assessStrengthId']).firstOrNull;
          final aid = body?['athleteId'] as String?;
          if (ev != null && aid != null) (ev['athleteIds'] as List).add(aid);
          return _Status(200, [
            {'athleteId': aid, 'assessStrengthId': body?['assessStrengthId']}
          ]);
        },
        'POST /AssessStrength/AddDeatilsToEvaluation': (req, body, m) {
          final ev = strength.where((e) => e['id'] == body?['assessStrengthId']).firstOrNull;
          if (ev != null && body != null) {
            final score = (body['scoreObtained'] as num?) ?? 0;
            (ev['throws'] as List).add({
              ...body,
              'athleteName': nameOf(body['athleteId'] as String? ?? ''),
              'scoreObtained': score.round(),
              'status': score >= 3,
            });
          }
          return _Status(200, [body]);
        },
        'PUT /AssessStrength/UpdateState': (req, body, m) => true,
        'POST /AssessStrength/Cancel': (req, body, m) {
          strength.removeWhere((e) => e['id'] == body?['assessStrengthId']);
          return true;
        },

        // ── Dirección ─────────────────────────────────────────────────
        'GET /AssessDirection/CoachHasEvaluations/([^/]+)': (req, body, m) => {
              'hasEvaluations': direction.any((e) => e['coachId'] == m.group(1)),
              'count': direction.where((e) => e['coachId'] == m.group(1)).length,
            },
        'GET /AssessDirection/GetActiveEvaluation/([^/]+)/([^/]+)': (req, body, m) => null,
        'GET /AssessDirection/GetTeamEvaluations/([^/]+)': (req, body, m) =>
            direction.where((e) => e['teamId'] == m.group(1)).toList(),
        'GET /AssessDirection/GetEvaluationStatistics/([^/]*)': (req, body, m) {
          final ev = direction
              .where((e) => e['assessDirectionId'] == m.group(1))
              .firstOrNull;
          if (ev == null) return <dynamic>[];
          return [
            for (final id in (ev['athletes'] as List).cast<String>())
              if (dirThrows[ev['assessDirectionId']]?[id] != null)
                directionStats(ev, id)
          ];
        },
        'POST /AssessDirection/AddEvaluation': (req, body, m) {
          final id = _newId('44444444');
          direction.add({
            'assessDirectionId': id,
            'evaluationDate': _iso(_now),
            'description': body?['description'] ?? 'Nueva evaluación',
            'state': 'Completada',
            'stateName': 'Completada',
            'teamId': body?['teamId'] ?? _team1,
            'teamName': teamById(body?['teamId'] as String? ?? _team1)?['nameTeam'],
            'coachId': body?['coachId'] ?? _me,
            'coachName': nameOf(_me),
            'athleteCount': 0,
            'throwCount': 0,
            'athletes': <String>[],
          });
          return {'assessDirectionId': id};
        },
        'POST /AssessDirection/AthletesToEvaluated': (req, body, m) {
          final ev = direction.where((e) => e['assessDirectionId'] == body?['assessDirectionId']).firstOrNull;
          if (ev != null) {
            (ev['athletes'] as List).add(body?['athleteId']);
            ev['athleteCount'] = (ev['athletes'] as List).length;
            ev['athletesCount'] = ev['athleteCount'];
          }
          return {'athleteId': body?['athleteId'], 'assessDirectionId': body?['assessDirectionId']};
        },
        'POST /AssessDirection/AddDetailsToEvaluation': (req, body, m) {
          final ev = direction.where((e) => e['assessDirectionId'] == body?['assessDirectionId']).firstOrNull;
          if (ev != null) ev['throwCount'] = (ev['throwCount'] as int) + 1;
          return _Status(200, true);
        },
        'PUT /AssessDirection/UpdateState': (req, body, m) => true,
        'POST /AssessDirection/Cancel': (req, body, m) {
          direction.removeWhere((e) => e['assessDirectionId'] == body?['assessDirectionId']);
          return true;
        },

        // ── SAREMAS+ ──────────────────────────────────────────────────
        'GET /AssessSaremas/CoachHasEvaluations/([^/]+)': (req, body, m) => {
              'hasEvaluations': saremas.any((e) => e['coachId'] == m.group(1)),
              'count': saremas.where((e) => e['coachId'] == m.group(1)).length,
            },
        'GET /AssessSaremas/GetActiveEvaluation/([^/]+)/([^/]+)': (req, body, m) => null,
        'GET /AssessSaremas/GetTeamEvaluations/([^/]+)': (req, body, m) =>
            saremas.where((e) => e['teamId'] == m.group(1)).toList(),
        'GET /AssessSaremas/GetEvaluationStatistics/([^/]*)': (req, body, m) {
          final ev = saremas
              .where((e) => e['saremasEvalId'] == m.group(1))
              .firstOrNull;
          if (ev == null) {
            return _Status(404, {
              'success': false,
              'message': 'No se encontró la evaluación.',
              'data': null,
            });
          }
          return saremasEvalStats(ev);
        },
        'POST /AssessSaremas/AddEvaluation': (req, body, m) {
          final id = _newId('55555555');
          saremas.add({
            'saremasEvalId': id,
            'saremasEvaluationId': id,
            'evaluationDate': _iso(_now),
            'description': body?['description'] ?? 'Nueva evaluación',
            'teamId': body?['teamId'] ?? _team1,
            'teamName': teamById(body?['teamId'] as String? ?? _team1)?['nameTeam'],
            'coachId': body?['coachId'] ?? _me,
            'coachName': nameOf(_me),
            'state': 'Activa',
            'athleteCount': 0,
            'throwCount': 0,
            'athletes': <String>[],
          });
          return {'saremasEvalId': id};
        },
        'POST /AssessSaremas/AthletesToEvaluated': (req, body, m) {
          final ev = saremas.where((e) => e['saremasEvalId'] == body?['saremasEvalId']).firstOrNull;
          if (ev != null) {
            (ev['athletes'] as List).add(body?['athleteId']);
            ev['athleteCount'] = (ev['athletes'] as List).length;
            ev['athletesCount'] = ev['athleteCount'];
          }
          return {'athleteId': body?['athleteId'], 'saremasEvalId': body?['saremasEvalId']};
        },
        'POST /AssessSaremas/AddDetailsToEvaluation': (req, body, m) {
          final ev = saremas.where((e) => e['saremasEvalId'] == body?['saremasEvalId']).firstOrNull;
          if (ev != null) ev['throwCount'] = (ev['throwCount'] as int) + 1;
          return {'saremasEvalId': body?['saremasEvalId']};
        },
        'PUT /AssessSaremas/UpdateState': (req, body, m) {
          final ev = saremas.where((e) => e['saremasEvalId'] == body?['saremasEvalId']).firstOrNull;
          if (ev != null && body?['state'] != null) ev['state'] = body!['state'];
          return true;
        },
        'POST /AssessSaremas/Cancel': (req, body, m) {
          saremas.removeWhere((e) => e['saremasEvalId'] == body?['saremasEvalId']);
          return true;
        },

        // ── Notificaciones ────────────────────────────────────────────
        'GET /Notification/GetMessagesBy(?:Coach|Athlete)/([^/]+)': (req, body, m) =>
            notifications.where((n) => n['receiverId'] == m.group(1)).toList(),
        'GET /Notification/GetMessage/([^/]+)': (req, body, m) => notifications
            .where((n) => n['notificationMessageId'] == m.group(1))
            .firstOrNull,
        'GET /Notification/GetTypes': (req, body, m) => [
              for (final t in ['Invitación a equipo', 'Entrenamiento', 'Evaluación', 'Rendimiento', 'Alerta'])
                {'notificationTypeId': _uid('77777777', t.length), 'name': t, 'status': true}
            ],
        'PUT /Notification/UpdateMessage': (req, body, m) {
          final n = notifications
              .where((n) => n['notificationMessageId'] == body?['notificationMessageId'])
              .firstOrNull;
          if (n != null && body?['status'] is bool) n['status'] = body!['status'];
          return n ?? {};
        },
        'PUT /Notification/AcceptTeamInvitation/([^/]+)': (req, body, m) {
          final n = notifications
              .where((n) => n['notificationMessageId'] == m.group(1))
              .firstOrNull;
          if (n == null) return _Status(404, {'success': false, 'message': 'No encontrada'});
          n['status'] = true;
          final team = n['referenceId'] as String?;
          final list = members.putIfAbsent(team ?? _team2, () => []);
          if (!list.contains(n['receiverId'])) list.add(n['receiverId'] as String);
          return {'teamId': team, 'accepted': true};
        },
        'POST /Notification/SendTeamInvitation': (req, body, m) {
          final id = _newId('66666666');
          return {'notificationMessageId': id};
        },
        'POST /Notification/CreateMessage': (req, body, m) =>
            {'notificationMessageId': _newId('66666666')},

        // ── Tipos de microciclo ───────────────────────────────────────
        'GET /MicrocycleType/GetAll': (req, body, m) =>
            MicrocycleTypeDto.defaultTypes.map((t) => t.toJson()).toList(),

        // ── Macrociclos ───────────────────────────────────────────────
        // Lista liviana nueva de Oscar: en la demo se devuelven los
        // macrociclos completos con sus conteos.
        'GET /Macrocycle/GetTeamOverview/([^/]+)': (req, body, m) => macrocycles
            .where((x) => x['teamId'] == m.group(1))
            .map((x) => {
                  ...x,
                  'weekCount': (x['microcycles'] as List?)?.length ?? 0,
                  'mesocycleCount': (x['mesocycles'] as List?)?.length ?? 0,
                })
            .toList(),
        'GET /Macrocycle/GetByTeam/([^/]+)': (req, body, m) => macrocycles
            .where((x) => x['teamId'] == m.group(1))
            .map(_macroSummary)
            .toList(),
        'GET /Macrocycle/GetByAthlete/([^/]+)': (req, body, m) => macrocycles
            .where((x) => x['athleteId'] == m.group(1))
            .map(_macroSummary)
            .toList(),
        'GET /Macrocycle/GetCoachMacrocycles/([^/]+)': (req, body, m) => macrocycles
            .where((x) => x['coachId'] == m.group(1))
            .map(_macroSummary)
            .toList(),
        'GET /Macrocycle/GetById/([^/]+)': (req, body, m) =>
            macrocycles.where((x) => x['macrocycleId'] == m.group(1)).firstOrNull,
        'POST /Macrocycle/Create': (req, body, m) {
          final id = _newId('88888888');
          var i = 0;
          final macro = <String, dynamic>{
            ...?body,
            'macrocycleId': id,
            'createdAt': _iso(_now),
            'updatedAt': _iso(_now),
            'periods': body?['periods'] ?? [],
            'events': [
              for (final e in (body?['events'] as List? ?? []))
                {...e as Map<String, dynamic>, 'macrocycleEventId': '$id-e${i++}', 'macrocycleId': id}
            ],
            'mesocycles': [
              for (final e in (body?['mesocycles'] as List? ?? []))
                {...e as Map<String, dynamic>, 'mesocycleId': '$id-m${i++}', 'macrocycleId': id}
            ],
            'microcycles': [
              for (final e in (body?['microcycles'] as List? ?? []))
                {...e as Map<String, dynamic>, 'microcycleId': '$id-u${i++}', 'macrocycleId': id}
            ],
          };
          macrocycles.add(macro);
          return macro;
        },
        'PUT /Macrocycle/Update': (req, body, m) {
          final x = macrocycles.where((x) => x['macrocycleId'] == body?['macrocycleId']).firstOrNull;
          if (x != null && body != null) {
            body.forEach((k, v) {
              if (v != null) x[k] = v;
            });
            x['updatedAt'] = _iso(_now);
          }
          return x ?? {};
        },
        'DELETE /Macrocycle/Delete/([^/]+)': (req, body, m) {
          macrocycles.removeWhere((x) => x['macrocycleId'] == m.group(1));
          return true;
        },
        'POST /Macrocycle/AddEvent': (req, body, m) {
          final x = macrocycles.where((x) => x['macrocycleId'] == body?['macrocycleId']).firstOrNull;
          final ev = {...?body, 'macrocycleEventId': _newId('8888cccc')};
          if (x != null) (x['events'] as List).add(ev);
          return ev;
        },
        'PUT /Macrocycle/UpdateEvent': (req, body, m) => body ?? {},
        'DELETE /Macrocycle/DeleteEvent/([^/]+)': (req, body, m) {
          for (final x in macrocycles) {
            (x['events'] as List).removeWhere((e) => (e as Map)['macrocycleEventId'] == m.group(1));
          }
          return true;
        },
        'PUT /Macrocycle/UpdateMicrocycle': (req, body, m) {
          for (final x in macrocycles) {
            for (final u in (x['microcycles'] as List).cast<Map<String, dynamic>>()) {
              if (u['microcycleId'] == body?['microcycleId']) {
                body!.forEach((k, v) {
                  if (v != null) u[k] = v;
                });
                return u;
              }
            }
          }
          return body ?? {};
        },
        'POST /Macrocycle/Duplicate/([^/]+)': (req, body, m) {
          final src = macrocycles.where((x) => x['macrocycleId'] == m.group(1)).firstOrNull;
          if (src == null) return _Status(404, {'success': false, 'message': 'No encontrado'});
          final copy = jsonDecode(jsonEncode(src)) as Map<String, dynamic>;
          copy['macrocycleId'] = _newId('88888888');
          copy['name'] = '${src['name']} (copia)';
          macrocycles.add(copy);
          return copy;
        },

        // ── Sesiones de entrenamiento ─────────────────────────────────
        'GET /TrainingSession/GetByMicrocycle/([^/]+)': (req, body, m) => sessions.values
            .where((s) => s['microcycleId'] == m.group(1))
            .map(_sessionSummary)
            .toList(),
        'GET /TrainingSession/GetById/([^/]+)': (req, body, m) => sessions[m.group(1)],
        'GET /TrainingSession/Athlete/GetSessionDetail/([^/]+)/([^/]+)': (req, body, m) =>
            sessions[m.group(1)],
        'POST /TrainingSession/Athlete/GetSessionsByDateRange': (req, body, m) =>
            _athleteSessions(body?['athleteId'] as String?),
        'PUT /TrainingSession/Athlete/(Start|Finish)Session': (req, body, m) {
          final s = sessions[body?['trainingSessionId']];
          if (s == null) return null;
          s['status'] = m.group(1) == 'Start' ? 'EnProceso' : 'Finalizada';
          return s;
        },
        'POST /TrainingSession/Create': (req, body, m) {
          final id = '${5000 + ++_seq}';
          final s = <String, dynamic>{
            ...?body,
            'trainingSessionId': id,
            'status': 'Programada',
            'maxThrows': (((body?['totalThrowsBase'] as num?) ?? 0) *
                    ((body?['throwPercentage'] as num?) ?? 0) /
                    100)
                .round(),
            'createdAt': _iso(_now),
            'updatedAt': _iso(_now),
          };
          var pi = 0;
          s['parts'] = [
            for (final p in (body?['parts'] as List? ?? []).cast<Map<String, dynamic>>())
              () {
                final pid = '$id-p${pi++}';
                var si = 0;
                return {
                  ...p,
                  'sessionPartId': pid,
                  'sections': [
                    for (final sec in (p['sections'] as List? ?? []).cast<Map<String, dynamic>>())
                      {...sec, 'sessionSectionId': '$pid-s${si++}', 'sessionPartId': pid, 'status': 'Programada'}
                  ],
                };
              }()
          ];
          sessions[id] = s;
          return s;
        },
        'PUT /TrainingSession/Update': (req, body, m) {
          final s = sessions[body?['trainingSessionId']];
          if (s == null) return null;
          body!.forEach((k, v) {
            if (v != null) s[k] = v;
          });
          s['updatedAt'] = _iso(_now);
          return s;
        },
        'DELETE /TrainingSession/Delete/([^/]+)': (req, body, m) {
          sessions.remove(m.group(1));
          return true;
        },
        'POST /TrainingSession/AddSection': (req, body, m) {
          final pid = body?['sessionPartId'];
          final sec = {...?body, 'sessionSectionId': _newId('bbbbbbbb'), 'status': 'Programada'};
          for (final s in sessions.values) {
            for (final p in (s['parts'] as List? ?? []).cast<Map<String, dynamic>>()) {
              if (p['sessionPartId'] == pid) (p['sections'] as List).add(sec);
            }
          }
          return sec;
        },
        'PUT /TrainingSession/UpdateSection': (req, body, m) {
          for (final s in sessions.values) {
            for (final p in (s['parts'] as List? ?? []).cast<Map<String, dynamic>>()) {
              for (final sec in (p['sections'] as List).cast<Map<String, dynamic>>()) {
                if (sec['sessionSectionId'] == body?['sessionSectionId']) {
                  body!.forEach((k, v) {
                    if (v != null) sec[k] = v;
                  });
                  return sec;
                }
              }
            }
          }
          return body ?? {};
        },
        'DELETE /TrainingSession/DeleteSection/([^/]+)': (req, body, m) {
          for (final s in sessions.values) {
            for (final p in (s['parts'] as List? ?? []).cast<Map<String, dynamic>>()) {
              (p['sections'] as List).removeWhere((x) => (x as Map)['sessionSectionId'] == m.group(1));
            }
          }
          return true;
        },
      };

  Map<String, dynamic> _macroSummary(Map<String, dynamic> x) => {
        'macrocycleId': x['macrocycleId'],
        'name': x['name'],
        'athleteName': x['athleteName'],
        'athleteId': x['athleteId'],
        'startDate': x['startDate'],
        'endDate': x['endDate'],
        'eventCount': (x['events'] as List? ?? []).length,
        'coachId': x['coachId'] ?? demoCoach.id,
        'coachName': nameOf(x['coachId'] as String? ?? demoCoach.id),
        'teamId': x['teamId'] ?? _team1,
        'teamName': teamById(x['teamId'] as String? ?? _team1)?['nameTeam'],
        'createdAt': x['createdAt'],
      };

  Map<String, dynamic> _sessionSummary(Map<String, dynamic> s) {
    final parts = (s['parts'] as List? ?? []).cast<Map<String, dynamic>>();
    return {
      'trainingSessionId': s['trainingSessionId'],
      'microcycleId': s['microcycleId'],
      'dayOfWeek': s['dayOfWeek'],
      'duration': s['duration'],
      'status': s['status'],
      'throwPercentage': s['throwPercentage'],
      'maxThrows': s['maxThrows'],
      'totalParts': parts.length,
      'totalSections':
          parts.fold<int>(0, (n, p) => n + (p['sections'] as List? ?? []).length),
      'createdAt': s['createdAt'],
    };
  }

  /// Sesiones (resumen de atleta) de los macrociclos del atleta indicado;
  /// si [athleteId] es null, de todos los macrociclos.
  List<Map<String, dynamic>> _athleteSessions(String? athleteId) {
    final out = <Map<String, dynamic>>[];
    for (final x in macrocycles) {
      if (athleteId != null && x['athleteId'] != athleteId) continue;
      for (final u in (x['microcycles'] as List).cast<Map<String, dynamic>>()) {
        for (final s in sessions.values.where((s) => s['microcycleId'] == u['microcycleId'])) {
          out.add({
            ..._sessionSummary(s),
            'macrocycleName': x['name'],
            'microcycleNumber': u['number'],
            'microcycleStartDate': u['startDate'],
            'microcycleEndDate': u['endDate'],
            'microcycleType': u['type'],
            'startTime': s['startTime'],
            'endTime': s['endTime'],
          });
        }
      }
    }
    out.sort((a, b) => (a['startTime'] as String? ?? '').compareTo(b['startTime'] as String? ?? ''));
    return out;
  }

  Map<String, dynamic> athleteDashboard(String aid) {
    final teamIds = members.entries.where((e) => e.value.contains(aid)).map((e) => e.key).toSet();
    final evs = strength.where((e) => effOf(e, aid) != null).toList()
      ..sort((a, b) => (b['evaluationDate'] as String).compareTo(a['evaluationDate'] as String));
    final effs = evs.map((e) => effOf(e, aid)!).toList();
    int byDate(Map<String, dynamic> a, Map<String, dynamic> b) =>
        (b['evaluationDate'] as String).compareTo(a['evaluationDate'] as String);
    final dirs = direction.where((e) => dirEffOf(e, aid) != null).toList()..sort(byDate);
    final sars = saremas.where((e) => sarTotalOf(e, aid) != null).toList()..sort(byDate);
    final dirEffs = dirs.map((e) => dirEffOf(e, aid)!).toList();
    final sarTotals = sars.map((e) => sarTotalOf(e, aid)!).toList();
    final sarPcts = sarTotals.map((t) => _r1(t / 140 * 100)).toList();
    final mySessions = _athleteSessions(aid);
    final completed = mySessions
        .where((s) => s['status'] == 'Finalizada' || s['status'] == 'Terminada')
        .length;
    double avg(List<double> l) => l.isEmpty ? 0.0 : _r1(l.reduce((a, b) => a + b) / l.length);

    final recent = <Map<String, dynamic>>[
      for (final e in evs)
        {
          'evaluationId': e['id'],
          'type': 'Fuerza',
          'testType': 'Fuerza · ${e['description']}',
          'evaluationDate': e['evaluationDate'],
          'date': _ddmmyyyy(DateTime.parse(e['evaluationDate'] as String)),
          'score': effOf(e, aid),
          'state': 'Completada',
        },
      for (final e in dirs)
        {
          'evaluationId': e['assessDirectionId'],
          'type': 'Dirección',
          'testType': 'Dirección · ${e['description']}',
          'evaluationDate': e['evaluationDate'],
          'date': _ddmmyyyy(DateTime.parse(e['evaluationDate'] as String)),
          'score': dirEffOf(e, aid),
          'state': 'Completada',
        },
      for (final e in sars)
        {
          'evaluationId': e['saremasEvalId'],
          'type': 'SAREMAS+',
          'testType': 'SAREMAS+ · ${e['description']}',
          'evaluationDate': e['evaluationDate'],
          'date': _ddmmyyyy(DateTime.parse(e['evaluationDate'] as String)),
          'score': _r1(sarTotalOf(e, aid)! / 140 * 100),
          'state': 'Completada',
        },
    ]..sort((x, y) => (y['evaluationDate'] as String).compareTo(x['evaluationDate'] as String));

    final macro = macrocycles.where((x) => x['athleteId'] == aid).firstOrNull;
    Map<String, dynamic>? currentMicro;
    if (macro != null) {
      for (final u in (macro['microcycles'] as List).cast<Map<String, dynamic>>()) {
        final s = DateTime.parse(u['startDate'] as String);
        final e = DateTime.parse(u['endDate'] as String).add(const Duration(days: 1));
        if (!_now.isBefore(s) && _now.isBefore(e)) currentMicro = u;
      }
    }
    final macroProgress = macro == null
        ? 0.0
        : _r1(((_now.difference(DateTime.parse(macro['startDate'] as String)).inDays) /
                    (DateTime.parse(macro['endDate'] as String)
                        .difference(DateTime.parse(macro['startDate'] as String))
                        .inDays) *
                    100)
                .clamp(0, 100));

    return {
      'athleteId': aid,
      'athleteName': nameOf(aid),
      'teamName': teamIds.isEmpty ? null : teamById(teamIds.first)?['nameTeam'],
      'totalEvaluations': evs.length + dirs.length + sars.length,
      'avgEffectiveness': avg(effs),
      'completedSessions': completed,
      'totalSessions': mySessions.length,
      'strengthSummary': {
        'totalEvaluations': evs.length,
        'averageScore': avg(effs),
        'bestScore': effs.isEmpty ? 0.0 : effs.reduce(max),
        'trend': effs.length > 1 ? _r1(effs[0] - effs[1]) : 0.0,
      },
      'directionSummary': {
        'totalEvaluations': dirs.length,
        'averageScore': avg(dirEffs),
        'bestScore': dirEffs.isEmpty ? 0.0 : dirEffs.reduce(max),
        'trend': dirEffs.length > 1 ? _r1(dirEffs[0] - dirEffs[1]) : 0.0,
      },
      'saremasSummary': {
        'totalEvaluations': sars.length,
        'averageScore': avg(sarPcts),
        'bestScore': sarPcts.isEmpty ? 0.0 : sarPcts.reduce(max),
        'trend': sarPcts.length > 1 ? _r1(sarPcts[0] - sarPcts[1]) : 0.0,
      },
      // Campos planos del módulo de estadísticas / informe PDF.
      'strengthEvaluationsCompleted': evs.length,
      'strengthLastScore': effs.isEmpty ? null : effs.first,
      'strengthAverageEffectiveness': effs.isEmpty ? null : avg(effs),
      'directionEvaluationsCompleted': dirs.length,
      'directionLastScore': dirEffs.isEmpty ? null : dirEffs.first,
      'saremasEvaluationsCompleted': sars.length,
      'saremasLastTotalScore': sarTotals.isEmpty ? null : sarTotals.first,
      'saremasAverageScore': sarTotals.isEmpty
          ? null
          : _r1(sarTotals.reduce((a, b) => a + b) / sarTotals.length),
      'activeMacrocycleName': macro?['name'],
      'macrocycleProgressPercentage': macro == null ? null : macroProgress,
      'currentPeriod': currentMicro?['periodName'],
      'macrocycleSummary': macro == null
          ? null
          : {
              'activeMacrocycles': 1,
              'currentPeriod': currentMicro?['periodName'],
              'currentMicrocycleType': currentMicro?['type'],
              'progressPercentage': macroProgress,
            },
      'recentEvaluations': recent.take(6).toList(),
    };
  }
}

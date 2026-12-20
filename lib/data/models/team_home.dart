/// Resumen del equipo para el inicio del entrenador
/// (`GET /api/v1/teams/{teamId}/home`).
library;

double? _dn(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

class TeamHomeCount {
  final String label;
  final int count;
  const TeamHomeCount(this.label, this.count);
}

class TeamHomeWellnessAlert {
  final String athleteId;
  final String athleteName;
  final String level; // Red | Yellow
  final int totalScore;
  final String? observations;
  const TeamHomeWellnessAlert(this.athleteId, this.athleteName, this.level, this.totalScore, this.observations);
  bool get isRed => level.toLowerCase() == 'red';
}

class TeamHomeWellness {
  final bool available;
  final int total;
  final int completed;
  final int pending;
  final int green;
  final int yellow;
  final int red;
  final double? averageScore;
  final List<TeamHomeWellnessAlert> alerts;
  final List<(String, String)> pendingAthletes; // (id, nombre)

  const TeamHomeWellness({
    this.available = false,
    this.total = 0,
    this.completed = 0,
    this.pending = 0,
    this.green = 0,
    this.yellow = 0,
    this.red = 0,
    this.averageScore,
    this.alerts = const [],
    this.pendingAthletes = const [],
  });

  factory TeamHomeWellness.fromJson(Map<String, dynamic> j) => TeamHomeWellness(
        available: j['available'] == true,
        total: _i(j['total']),
        completed: _i(j['completed']),
        pending: _i(j['pending']),
        green: _i(j['green']),
        yellow: _i(j['yellow']),
        red: _i(j['red']),
        averageScore: _dn(j['averageScore']),
        alerts: _list(j['alerts'])
            .map((a) => TeamHomeWellnessAlert(_s(a['athleteId']), _s(a['athleteName']), _s(a['readinessLevel']),
                _i(a['totalScore']), a['observations']?.toString()))
            .toList(),
        pendingAthletes: _list(j['pendingAthletes']).map((a) => (_s(a['athleteId']), _s(a['athleteName']))).toList(),
      );
}

class TeamHomeActiveEvaluation {
  final String id;
  final String kind; // fuerza | direccion | saremas
  final String description;
  final DateTime? date;
  final int athletes;
  final int throwsDone;
  final int totalThrows;
  const TeamHomeActiveEvaluation(
      this.id, this.kind, this.description, this.date, this.athletes, this.throwsDone, this.totalThrows);
  double get progress => totalThrows <= 0 ? 0 : (throwsDone / totalThrows).clamp(0.0, 1.0);
}

class TeamHomeRecentEvaluation {
  final String id;
  final String kind;
  final String description;
  final DateTime? date;
  final int athletes;
  final double? average;
  const TeamHomeRecentEvaluation(this.id, this.kind, this.description, this.date, this.athletes, this.average);
}

class TeamHomeEvaluations {
  final int last30Days;
  final int previous30Days;
  final int total;
  final DateTime? lastDate;
  final List<TeamHomeActiveEvaluation> active;
  final List<TeamHomeRecentEvaluation> recent;

  const TeamHomeEvaluations({
    this.last30Days = 0,
    this.previous30Days = 0,
    this.total = 0,
    this.lastDate,
    this.active = const [],
    this.recent = const [],
  });

  factory TeamHomeEvaluations.fromJson(Map<String, dynamic> j) => TeamHomeEvaluations(
        last30Days: _i(j['completedLast30Days']),
        previous30Days: _i(j['completedPrevious30Days']),
        total: _i(j['completedTotal']),
        lastDate: _date(j['lastEvaluationDate']),
        active: _list(j['active'])
            .map((a) => TeamHomeActiveEvaluation(_s(a['evaluationId']), _s(a['kind']), _s(a['description']),
                _date(a['evaluationDate']), _i(a['athletes']), _i(a['throwsDone']), _i(a['totalThrows'])))
            .toList(),
        recent: _list(j['recent'])
            .map((a) => TeamHomeRecentEvaluation(_s(a['evaluationId']), _s(a['kind']), _s(a['description']),
                _date(a['evaluationDate']), _i(a['athletes']), _dn(a['average'])))
            .toList(),
      );
}

class TeamHomeAthletePerformance {
  final String athleteId;
  final String athleteName;
  final String? category;
  final double? strength;
  final double? strengthTrend;
  final double? direction;
  final double? directionTrend;
  final double? saremas;
  final double? saremasTrend;
  final double? overall;
  final DateTime? lastEvaluationDate;

  const TeamHomeAthletePerformance({
    required this.athleteId,
    required this.athleteName,
    this.category,
    this.strength,
    this.strengthTrend,
    this.direction,
    this.directionTrend,
    this.saremas,
    this.saremasTrend,
    this.overall,
    this.lastEvaluationDate,
  });

  /// Suma de las tendencias disponibles (positiva = mejora).
  double? get trend {
    final t = [strengthTrend, directionTrend, saremasTrend].whereType<double>().toList();
    return t.isEmpty ? null : t.reduce((a, b) => a + b) / t.length;
  }

  factory TeamHomeAthletePerformance.fromJson(Map<String, dynamic> j) => TeamHomeAthletePerformance(
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName']),
        category: j['category']?.toString(),
        strength: _dn(j['strength']),
        strengthTrend: _dn(j['strengthTrend']),
        direction: _dn(j['direction']),
        directionTrend: _dn(j['directionTrend']),
        saremas: _dn(j['saremas']),
        saremasTrend: _dn(j['saremasTrend']),
        overall: _dn(j['overall']),
        lastEvaluationDate: _date(j['lastEvaluationDate']),
      );
}

class TeamHomePerformance {
  final double? strengthAverage;
  final double? directionAverage;
  final double? saremasAverage;
  final List<TeamHomeAthletePerformance> athletes;
  const TeamHomePerformance({this.strengthAverage, this.directionAverage, this.saremasAverage, this.athletes = const []});

  factory TeamHomePerformance.fromJson(Map<String, dynamic> j) => TeamHomePerformance(
        strengthAverage: _dn(j['strengthAverage']),
        directionAverage: _dn(j['directionAverage']),
        saremasAverage: _dn(j['saremasAverage']),
        athletes: _list(j['athletes']).map(TeamHomeAthletePerformance.fromJson).toList(),
      );

  /// Promedio general del equipo (tipos con datos).
  double? get overall {
    final v = [strengthAverage, directionAverage, saremasAverage].whereType<double>().toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }
}

class TeamHomeMacrocycle {
  final String id;
  final String name;
  final String athleteName;
  final DateTime? startDate;
  final DateTime? endDate;
  final int currentWeek;
  final int totalWeeks;
  final String? periodName;
  final String? mesocycleName;
  final String? microcycleType;
  const TeamHomeMacrocycle(this.id, this.name, this.athleteName, this.startDate, this.endDate, this.currentWeek,
      this.totalWeeks, this.periodName, this.mesocycleName, this.microcycleType);
  double get progress => totalWeeks <= 0 ? 0 : (currentWeek / totalWeeks).clamp(0.0, 1.0);
}

class TeamHomeEvent {
  final String name;
  final String type;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? location;
  final int daysLeft;
  final List<String> athletes;
  const TeamHomeEvent(this.name, this.type, this.startDate, this.endDate, this.location, this.daysLeft, this.athletes);
}

class TeamHomeSession {
  final String id;
  final String athleteName;
  final String macrocycleName;
  final String status;
  final int duration;
  final String? microcycleType;

  /// Id del deportista (vacío si la API aún no lo envía).
  final String athleteId;
  const TeamHomeSession(this.id, this.athleteName, this.macrocycleName, this.status, this.duration, this.microcycleType,
      {this.athleteId = ''});

  String get statusKey => status.trim().toLowerCase();
  bool get isDone => statusKey == 'terminada' || statusKey == 'finalizada';
}

class TeamHome {
  final String teamId;
  final String teamName;
  final String? country;
  final DateTime? today;
  final int athletesTotal;
  final List<TeamHomeCount> byCategory;
  final TeamHomeWellness wellness;
  final TeamHomeEvaluations evaluations;
  final TeamHomePerformance performance;
  final List<TeamHomeMacrocycle> macrocycles;
  final List<TeamHomeEvent> events;
  final int weekSessionsPlanned;
  final int weekSessionsCompleted;
  final int todaySessionsPlanned;
  final List<TeamHomeSession> todaySessions;

  const TeamHome({
    required this.teamId,
    this.teamName = '',
    this.country,
    this.today,
    this.athletesTotal = 0,
    this.byCategory = const [],
    this.wellness = const TeamHomeWellness(),
    this.evaluations = const TeamHomeEvaluations(),
    this.performance = const TeamHomePerformance(),
    this.macrocycles = const [],
    this.events = const [],
    this.weekSessionsPlanned = 0,
    this.weekSessionsCompleted = 0,
    this.todaySessionsPlanned = 0,
    this.todaySessions = const [],
  });

  factory TeamHome.fromJson(Map<String, dynamic> j) {
    final athletes = _map(j['athletes']);
    final planning = _map(j['planning']);
    final sessions = _map(j['sessions']);
    return TeamHome(
      teamId: _s(j['teamId']),
      teamName: _s(j['teamName']),
      country: j['country']?.toString(),
      today: _date(j['today']),
      athletesTotal: _i(athletes['total']),
      byCategory: _list(athletes['byCategory']).map((c) => TeamHomeCount(_s(c['label']), _i(c['count']))).toList(),
      wellness: TeamHomeWellness.fromJson(_map(j['wellness'])),
      evaluations: TeamHomeEvaluations.fromJson(_map(j['evaluations'])),
      performance: TeamHomePerformance.fromJson(_map(j['performance'])),
      macrocycles: _list(planning['activeMacrocycles'])
          .map((m) => TeamHomeMacrocycle(_s(m['macrocycleId']), _s(m['name']), _s(m['athleteName']),
              _date(m['startDate']), _date(m['endDate']), _i(m['currentWeek']), _i(m['totalWeeks']),
              m['periodName']?.toString(), m['mesocycleName']?.toString(), m['microcycleType']?.toString()))
          .toList(),
      events: _list(planning['upcomingEvents'])
          .map((e) => TeamHomeEvent(_s(e['name']), _s(e['type']), _date(e['startDate']), _date(e['endDate']),
              e['location']?.toString(), _i(e['daysLeft']),
              (e['athletes'] is List) ? (e['athletes'] as List).map((x) => '$x').toList() : const []))
          .toList(),
      weekSessionsPlanned: _i(sessions['weekPlanned']),
      weekSessionsCompleted: _i(sessions['weekCompleted']),
      todaySessionsPlanned: _i(sessions['todayPlanned']),
      todaySessions: _list(sessions['today'])
          .map((s) => TeamHomeSession(_s(s['trainingSessionId']), _s(s['athleteName']), _s(s['macrocycleName']),
              _s(s['status']), _i(s['duration']), s['microcycleType']?.toString(),
              athleteId: _s(s['athleteId'])))
          .toList(),
    );
  }
}

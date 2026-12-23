import 'package:get/get.dart';

// Modelos del modulo de estadisticas e informes.
//
// Todos los `fromJson` son tolerantes: la API mezcla numeros enteros,
// decimales, `null` y textos, asi que cada campo se convierte con los
// helpers de abajo en lugar de hacer casts directos.

double _d(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

double? _dn(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

int _i(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? double.tryParse(v.toString())?.toInt() ?? 0;
}

String _s(dynamic v, [String fallback = '']) => v?.toString() ?? fallback;

DateTime? _date(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString())?.toLocal();
}

List<Map<String, dynamic>> _list(dynamic v) {
  if (v is List) {
    return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
  return const [];
}

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// Formato corto dd/mm/aaaa sin depender de `intl`.
String formatShortDate(DateTime? d) {
  if (d == null) return '-';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

const _monthNames = [
  'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
  'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
];

String formatMonth(DateTime? d) =>
    d == null ? '-' : '${_monthNames[d.month - 1]} ${d.year % 100}';

String pct(double? v, {int decimals = 1}) =>
    v == null ? '-' : '${v.toStringAsFixed(decimals)}%';

String num1(double? v, {int decimals = 1}) =>
    v == null ? '-' : v.toStringAsFixed(decimals);

// ════════════════════════════════════════════════════════════════════
// RESUMEN
// ════════════════════════════════════════════════════════════════════

class DashboardIndicators {
  final int totalAthletes;
  final int activeAthletes;
  final int completedTests;
  final double generalAverage;
  final int pendingTasks;

  const DashboardIndicators({
    this.totalAthletes = 0,
    this.activeAthletes = 0,
    this.completedTests = 0,
    this.generalAverage = 0,
    this.pendingTasks = 0,
  });

  factory DashboardIndicators.fromJson(Map<String, dynamic> j) =>
      DashboardIndicators(
        totalAthletes: _i(j['totalAthletes']),
        activeAthletes: _i(j['activeAthletes']),
        completedTests: _i(j['completedTests']),
        generalAverage: _d(j['generalAverage']),
        pendingTasks: _i(j['pendingTasks']),
      );
}

class MonthlyPoint {
  final String label;
  final DateTime? periodStart;
  final double averagePerformance;
  final int testsCount;

  const MonthlyPoint({
    required this.label,
    this.periodStart,
    this.averagePerformance = 0,
    this.testsCount = 0,
  });

  factory MonthlyPoint.fromJson(Map<String, dynamic> j) {
    final start = _date(j['periodStart']);
    return MonthlyPoint(
      label: start != null ? formatMonth(start) : _s(j['month']),
      periodStart: start,
      averagePerformance: _d(j['averagePerformance']),
      testsCount: _i(j['testsCount']),
    );
  }
}

class TopAthlete {
  final String athleteId;
  final String athleteName;
  final double performanceScore;
  final DateTime? lastEvaluationDate;

  const TopAthlete({
    required this.athleteId,
    required this.athleteName,
    this.performanceScore = 0,
    this.lastEvaluationDate,
  });

  factory TopAthlete.fromJson(Map<String, dynamic> j) => TopAthlete(
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName'], 'Atleta'),
        performanceScore: _d(j['performanceScore']),
        lastEvaluationDate: _date(j['lastEvaluationDate']),
      );
}

class RecentTest {
  final String athleteName;
  final String testType;
  final double score;
  final DateTime? testDate;
  final String status;

  const RecentTest({
    required this.athleteName,
    required this.testType,
    this.score = 0,
    this.testDate,
    this.status = '',
  });

  factory RecentTest.fromJson(Map<String, dynamic> j) => RecentTest(
        athleteName: _s(j['athleteName'], 'Atleta'),
        testType: _s(j['testType'], 'Prueba'),
        score: _d(j['score']),
        testDate: _date(j['testDate']),
        status: _s(j['status']),
      );
}

// ════════════════════════════════════════════════════════════════════
// FUERZA
// ════════════════════════════════════════════════════════════════════

/// Valores por distancia (corta, media, larga) de un atleta o del equipo.
class DistanceTriple {
  final double short;
  final double medium;
  final double long;
  const DistanceTriple(this.short, this.medium, this.long);

  static const zero = DistanceTriple(0, 0, 0);
  List<double> get values => [short, medium, long];
  double get max => values.reduce((a, b) => a > b ? a : b);
}

class AthleteStrength {
  final String athleteId;
  final String athleteName;
  final DateTime? evaluationDate;
  final double effectiveness;
  final double accuracy;
  final int effectiveThrows;
  final int failedThrows;
  final DistanceTriple throwsByDistance;
  final DistanceTriple effectivenessByDistance;
  final DistanceTriple accuracyByDistance;

  // Solo en las pruebas de direccion.
  final int deviatedRight;
  final int deviatedLeft;
  final double deviatedRightPct;
  final double deviatedLeftPct;

  const AthleteStrength({
    required this.athleteId,
    required this.athleteName,
    this.evaluationDate,
    this.effectiveness = 0,
    this.accuracy = 0,
    this.effectiveThrows = 0,
    this.failedThrows = 0,
    this.throwsByDistance = DistanceTriple.zero,
    this.effectivenessByDistance = DistanceTriple.zero,
    this.accuracyByDistance = DistanceTriple.zero,
    this.deviatedRight = 0,
    this.deviatedLeft = 0,
    this.deviatedRightPct = 0,
    this.deviatedLeftPct = 0,
  });

  int get totalThrows => effectiveThrows + failedThrows;

  factory AthleteStrength.fromJson(Map<String, dynamic> j) => AthleteStrength(
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName'] ?? j['nameAthlete'], 'Atleta'),
        evaluationDate: _date(j['evaluationDate']),
        effectiveness: _d(j['effectivenessPercentage']),
        accuracy: _d(j['accuracyPercentage']),
        effectiveThrows: _i(j['effectiveThrow']),
        failedThrows: _i(j['failedThrow']),
        throwsByDistance: DistanceTriple(
          _d(j['shortThrow']),
          _d(j['mediumThrow']),
          _d(j['longThrow']),
        ),
        effectivenessByDistance: DistanceTriple(
          _d(j['shortEffectivenessPercentage']),
          _d(j['mediumEffectivenessPercentage']),
          _d(j['longEffectivenessPercentage']),
        ),
        accuracyByDistance: DistanceTriple(
          _d(j['shortAccuracyPercentage']),
          _d(j['mediumAccuracyPercentage']),
          _d(j['longAccuracyPercentage']),
        ),
        deviatedRight: _i(j['totalDeviatedRight']),
        deviatedLeft: _i(j['totalDeviatedLeft']),
        deviatedRightPct: _d(j['deviatedRightPercentage']),
        deviatedLeftPct: _d(j['deviatedLeftPercentage']),
      );
}

class TeamStrengthAverages {
  final double effectiveness;
  final double accuracy;
  final double effectiveThrows;
  final double failedThrows;
  final DistanceTriple throwsByDistance;
  final DistanceTriple effectivenessByDistance;
  final DistanceTriple accuracyByDistance;
  final int totalAthletes;

  const TeamStrengthAverages({
    this.effectiveness = 0,
    this.accuracy = 0,
    this.effectiveThrows = 0,
    this.failedThrows = 0,
    this.throwsByDistance = DistanceTriple.zero,
    this.effectivenessByDistance = DistanceTriple.zero,
    this.accuracyByDistance = DistanceTriple.zero,
    this.totalAthletes = 0,
  });

  factory TeamStrengthAverages.fromJson(Map<String, dynamic> j) =>
      TeamStrengthAverages(
        effectiveness: _d(j['averageEffectivenessPercentage']),
        accuracy: _d(j['averageAccuracyPercentage']),
        effectiveThrows: _d(j['averageEffectiveThrow']),
        failedThrows: _d(j['averageFailedThrow']),
        throwsByDistance: DistanceTriple(
          _d(j['averageShortThrow']),
          _d(j['averageMediumThrow']),
          _d(j['averageLongThrow']),
        ),
        effectivenessByDistance: DistanceTriple(
          _d(j['averageShortEffectivenessPercentage']),
          _d(j['averageMediumEffectivenessPercentage']),
          _d(j['averageLongEffectivenessPercentage']),
        ),
        accuracyByDistance: DistanceTriple(
          _d(j['averageShortAccuracyPercentage']),
          _d(j['averageMediumAccuracyPercentage']),
          _d(j['averageLongAccuracyPercentage']),
        ),
        totalAthletes: _i(j['totalAthletes']),
      );

  /// Promedios calculados en la app (para direccion, que no trae promedios).
  factory TeamStrengthAverages.compute(List<AthleteStrength> a) {
    if (a.isEmpty) return const TeamStrengthAverages();
    double avg(double Function(AthleteStrength) f) =>
        a.map(f).reduce((x, y) => x + y) / a.length;
    return TeamStrengthAverages(
      effectiveness: avg((e) => e.effectiveness),
      accuracy: avg((e) => e.accuracy),
      effectiveThrows: avg((e) => e.effectiveThrows.toDouble()),
      failedThrows: avg((e) => e.failedThrows.toDouble()),
      throwsByDistance: DistanceTriple(
        avg((e) => e.throwsByDistance.short),
        avg((e) => e.throwsByDistance.medium),
        avg((e) => e.throwsByDistance.long),
      ),
      effectivenessByDistance: DistanceTriple(
        avg((e) => e.effectivenessByDistance.short),
        avg((e) => e.effectivenessByDistance.medium),
        avg((e) => e.effectivenessByDistance.long),
      ),
      accuracyByDistance: DistanceTriple(
        avg((e) => e.accuracyByDistance.short),
        avg((e) => e.accuracyByDistance.medium),
        avg((e) => e.accuracyByDistance.long),
      ),
      totalAthletes: a.length,
    );
  }
}

class TeamStrengthStats {
  final String teamName;
  final List<AthleteStrength> athletes;
  final TeamStrengthAverages averages;

  const TeamStrengthStats({
    this.teamName = '',
    this.athletes = const [],
    this.averages = const TeamStrengthAverages(),
  });

  bool get isEmpty => athletes.isEmpty;

  factory TeamStrengthStats.fromJson(Map<String, dynamic> j) {
    final athletes = _list(j['athletes']).map(AthleteStrength.fromJson).toList()
      ..sort((a, b) => b.effectiveness.compareTo(a.effectiveness));
    return TeamStrengthStats(
      teamName: _s(j['teamName']),
      athletes: athletes,
      averages: j['teamAverages'] is Map
          ? TeamStrengthAverages.fromJson(_map(j['teamAverages']))
          : TeamStrengthAverages.compute(athletes),
    );
  }
}

/// Fila de las listas `GetTeamEvaluations` (fuerza, direccion y SAREMAS+).
class EvaluationSummary {
  final String id;
  final DateTime? date;
  final String description;
  final String state;
  final String coachName;
  final int athletesCount;
  final int throwsCount;
  final double? totalScore;
  final double? averageScore;

  const EvaluationSummary({
    required this.id,
    this.date,
    this.description = '',
    this.state = '',
    this.coachName = '',
    this.athletesCount = 0,
    this.throwsCount = 0,
    this.totalScore,
    this.averageScore,
  });

  bool get isActive => state == 'A' || state.toLowerCase() == 'active';
  bool get isCancelled => state == 'C' || state.toLowerCase() == 'cancelled';
  bool get isCompleted => state == 'T' || state.toLowerCase() == 'completed';

  String get stateLabel => isActive
      ? 'Activa'
      : isCancelled
          ? 'Cancelada'
          : isCompleted
              ? 'Terminada'
              : state;

  String get title => description.trim().isNotEmpty
      ? description.trim()
      : 'statsReportModels.evaluacion'.trParams({'a': '${formatShortDate(date)}'});

  factory EvaluationSummary.fromJson(Map<String, dynamic> j) =>
      EvaluationSummary(
        id: _s(j['assessStrengthId'] ??
            j['assessDirectionId'] ??
            j['saremasEvaluationId'] ??
            j['id']),
        date: _date(j['evaluationDate'] ?? j['createdAt']),
        description: _s(j['description']),
        state: _s(j['state']),
        coachName: _s(j['coachName']),
        athletesCount: _i(j['athletesCount']),
        throwsCount: _i(j['throwsCount']),
        totalScore: _dn(j['totalScore']),
        averageScore: _dn(j['averageScore']),
      );
}

/// Resultado de una evaluacion concreta (fuerza o direccion).
class EvaluationAthletes {
  final EvaluationSummary evaluation;
  final List<AthleteStrength> athletes;
  const EvaluationAthletes(this.evaluation, this.athletes);

  TeamStrengthAverages get averages => TeamStrengthAverages.compute(athletes);
  int get deviatedRight => athletes.fold(0, (s, a) => s + a.deviatedRight);
  int get deviatedLeft => athletes.fold(0, (s, a) => s + a.deviatedLeft);
  int get failed => athletes.fold(0, (s, a) => s + a.failedThrows);
}

// ════════════════════════════════════════════════════════════════════
// SAREMAS+
// ════════════════════════════════════════════════════════════════════

class SaremasAthleteItem {
  final String athleteId;
  final String athleteName;
  final int evaluationsCompleted;
  final double averageScore;
  final int? bestScore;
  final DateTime? lastEvaluationDate;

  const SaremasAthleteItem({
    required this.athleteId,
    required this.athleteName,
    this.evaluationsCompleted = 0,
    this.averageScore = 0,
    this.bestScore,
    this.lastEvaluationDate,
  });

  factory SaremasAthleteItem.fromJson(Map<String, dynamic> j) =>
      SaremasAthleteItem(
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName'], 'Atleta'),
        evaluationsCompleted: _i(j['evaluationsCompleted']),
        averageScore: _d(j['averageScore']),
        bestScore: j['bestScore'] == null ? null : _i(j['bestScore']),
        lastEvaluationDate: _date(j['lastEvaluationDate']),
      );
}

class SaremasTeamStats {
  final int totalEvaluations;
  final int completedEvaluations;
  final double averageTeamScore;
  final List<SaremasAthleteItem> athletes;

  const SaremasTeamStats({
    this.totalEvaluations = 0,
    this.completedEvaluations = 0,
    this.averageTeamScore = 0,
    this.athletes = const [],
  });

  bool get isEmpty => totalEvaluations == 0 && athletes.isEmpty;

  factory SaremasTeamStats.fromJson(Map<String, dynamic> j) => SaremasTeamStats(
        totalEvaluations: _i(j['totalEvaluations']),
        completedEvaluations: _i(j['completedEvaluations']),
        averageTeamScore: _d(j['averageTeamScore']),
        athletes: _list(j['athleteStats']).map(SaremasAthleteItem.fromJson).toList()
          ..sort((a, b) => b.averageScore.compareTo(a.averageScore)),
      );
}

class ScoreBucket {
  final String key;
  final double total;
  final double average;
  final int count;
  const ScoreBucket(this.key, this.total, this.average, this.count);
}

List<ScoreBucket> _buckets(dynamic v) {
  final m = _map(v);
  return m.entries.map((e) {
    final b = _map(e.value);
    return ScoreBucket(
      e.key,
      _d(b['total']),
      _d(b['average']),
      _i(b['count']),
    );
  }).toList();
}

class SaremasEvaluationStats {
  final EvaluationSummary evaluation;
  final double totalScore;
  final double maxPossibleScore;
  final double averageScore;
  final int throwsCompleted;
  final List<ScoreBucket> byDiagonal;
  final List<ScoreBucket> byComponent;
  final List<ScoreBucket> byBlock;
  final List<MapEntry<String, int>> failureTags;
  final double? averageDistance;
  final double? averageLaunchDistance;

  const SaremasEvaluationStats({
    required this.evaluation,
    this.totalScore = 0,
    this.maxPossibleScore = 140,
    this.averageScore = 0,
    this.throwsCompleted = 0,
    this.byDiagonal = const [],
    this.byComponent = const [],
    this.byBlock = const [],
    this.failureTags = const [],
    this.averageDistance,
    this.averageLaunchDistance,
  });

  double get scorePct =>
      maxPossibleScore <= 0 ? 0 : totalScore / maxPossibleScore * 100;

  factory SaremasEvaluationStats.fromJson(
      EvaluationSummary evaluation, Map<String, dynamic> j) {
    final tags = _map(j['failureTagFrequency'])
        .entries
        .map((e) => MapEntry(e.key, _i(e.value)))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final salida = _map(j['salidaMetrics']);
    final max = _d(j['maxPossibleScore']);
    return SaremasEvaluationStats(
      evaluation: evaluation,
      totalScore: _d(j['totalScore']),
      maxPossibleScore: max > 0 ? max : 140,
      averageScore: _d(j['averageScore']),
      throwsCompleted: _i(j['throwsCompleted']),
      byDiagonal: _buckets(j['scoreByDiagonal']),
      byComponent: _buckets(j['scoreByComponent']),
      byBlock: _buckets(j['scoreByBlock']),
      failureTags: tags,
      averageDistance: _dn(salida['averageDistance']),
      averageLaunchDistance: _dn(salida['averageLaunchDistance']),
    );
  }
}

class SaremasEvolutionPoint {
  final DateTime? date;
  final int totalScore;
  final double averageScore;
  const SaremasEvolutionPoint(this.date, this.totalScore, this.averageScore);
}

class SaremasAthleteEvolution {
  final List<SaremasEvolutionPoint> points;
  final double overallAverage;
  final double trend;

  const SaremasAthleteEvolution({
    this.points = const [],
    this.overallAverage = 0,
    this.trend = 0,
  });

  factory SaremasAthleteEvolution.fromJson(Map<String, dynamic> j) {
    final pts = _list(j['evolutionPoints'])
        .map((p) => SaremasEvolutionPoint(
              _date(p['evaluationDate']),
              _i(p['totalScore']),
              _d(p['averageScore']),
            ))
        .toList()
      ..sort((a, b) => (a.date ?? DateTime(0)).compareTo(b.date ?? DateTime(0)));
    return SaremasAthleteEvolution(
      points: pts,
      overallAverage: _d(j['overallAverage']),
      trend: _d(j['trend']),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// ATLETA
// ════════════════════════════════════════════════════════════════════

class AthleteDashboard {
  final String athleteName;
  final int strengthEvaluations;
  final double? strengthLastScore;
  final double? strengthAverageEffectiveness;
  final int directionEvaluations;
  final double? directionLastScore;
  final int saremasEvaluations;
  final int? saremasLastTotalScore;
  final double? saremasAverageScore;
  final String? activeMacrocycleName;
  final double? macrocycleProgress;
  final String? currentPeriod;

  const AthleteDashboard({
    this.athleteName = '',
    this.strengthEvaluations = 0,
    this.strengthLastScore,
    this.strengthAverageEffectiveness,
    this.directionEvaluations = 0,
    this.directionLastScore,
    this.saremasEvaluations = 0,
    this.saremasLastTotalScore,
    this.saremasAverageScore,
    this.activeMacrocycleName,
    this.macrocycleProgress,
    this.currentPeriod,
  });

  factory AthleteDashboard.fromJson(Map<String, dynamic> j) => AthleteDashboard(
        athleteName: _s(j['athleteName']),
        strengthEvaluations: _i(j['strengthEvaluationsCompleted']),
        strengthLastScore: _dn(j['strengthLastScore']),
        strengthAverageEffectiveness: _dn(j['strengthAverageEffectiveness']),
        directionEvaluations: _i(j['directionEvaluationsCompleted']),
        directionLastScore: _dn(j['directionLastScore']),
        saremasEvaluations: _i(j['saremasEvaluationsCompleted']),
        saremasLastTotalScore: j['saremasLastTotalScore'] == null
            ? null
            : _i(j['saremasLastTotalScore']),
        saremasAverageScore: _dn(j['saremasAverageScore']),
        activeMacrocycleName: j['activeMacrocycleName']?.toString(),
        macrocycleProgress: _dn(j['macrocycleProgressPercentage']),
        currentPeriod: j['currentPeriod']?.toString(),
      );
}

/// Punto del historial de fuerza de un atleta (`Statistics/AthleteStats`).
class StrengthHistoryPoint {
  final String assessStrengthId;
  final double effectiveness;
  final double accuracy;
  final DateTime? date;
  const StrengthHistoryPoint(
      this.assessStrengthId, this.effectiveness, this.accuracy, this.date);

  factory StrengthHistoryPoint.fromJson(Map<String, dynamic> j) =>
      StrengthHistoryPoint(
        _s(j['assessStrengthId']),
        _d(j['effectivenessPercentage']),
        _d(j['accuracyPercentage']),
        _date(j['evaluationDate']),
      );
}

class AthleteReport {
  final String athleteId;
  final String athleteName;
  final AthleteDashboard dashboard;
  final List<StrengthHistoryPoint> strengthHistory;
  final SaremasAthleteEvolution saremas;

  /// Ultimo resultado del atleta en la prueba de fuerza del equipo (si esta
  /// en el informe del equipo).
  final AthleteStrength? lastStrength;

  const AthleteReport({
    required this.athleteId,
    required this.athleteName,
    this.dashboard = const AthleteDashboard(),
    this.strengthHistory = const [],
    this.saremas = const SaremasAthleteEvolution(),
    this.lastStrength,
  });

  double get strengthTrend {
    if (strengthHistory.length < 2) return 0;
    return strengthHistory.last.effectiveness -
        strengthHistory.first.effectiveness;
  }
}

// ════════════════════════════════════════════════════════════════════
// INFORME DEL EQUIPO
// ════════════════════════════════════════════════════════════════════

class TeamReport {
  final String teamId;
  final String teamName;
  final DateTime generatedAt;
  final DashboardIndicators indicators;
  final List<MonthlyPoint> monthly;
  final List<TopAthlete> topAthletes;
  final List<RecentTest> recentTests;
  final TeamStrengthStats strength;
  final List<EvaluationSummary> strengthEvaluations;
  final List<EvaluationSummary> directionEvaluations;
  final EvaluationAthletes? lastDirection;
  final SaremasTeamStats saremas;
  final List<EvaluationSummary> saremasEvaluations;
  final SaremasEvaluationStats? lastSaremas;

  /// Errores parciales: el informe se muestra aunque falle alguna seccion.
  final List<String> warnings;

  const TeamReport({
    required this.teamId,
    required this.teamName,
    required this.generatedAt,
    this.indicators = const DashboardIndicators(),
    this.monthly = const [],
    this.topAthletes = const [],
    this.recentTests = const [],
    this.strength = const TeamStrengthStats(),
    this.strengthEvaluations = const [],
    this.directionEvaluations = const [],
    this.lastDirection,
    this.saremas = const SaremasTeamStats(),
    this.saremasEvaluations = const [],
    this.lastSaremas,
    this.warnings = const [],
  });

  /// Atletas conocidos por cualquiera de las fuentes, para elegir en la
  /// pestana "Atleta".
  List<MapEntry<String, String>> get knownAthletes {
    final m = <String, String>{};
    for (final a in strength.athletes) {
      if (a.athleteId.isNotEmpty) m[a.athleteId] = a.athleteName;
    }
    for (final a in saremas.athletes) {
      if (a.athleteId.isNotEmpty) m.putIfAbsent(a.athleteId, () => a.athleteName);
    }
    for (final a in lastDirection?.athletes ?? const <AthleteStrength>[]) {
      if (a.athleteId.isNotEmpty) m.putIfAbsent(a.athleteId, () => a.athleteName);
    }
    final list = m.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return list;
  }

  int get totalEvaluations =>
      strengthEvaluations.length +
      directionEvaluations.length +
      saremasEvaluations.length;
}

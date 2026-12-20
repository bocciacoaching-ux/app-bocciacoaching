import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../constants/app_config.dart';
import '../network/http_logger.dart';
import '../reports/stats_report_models.dart';
import '../reports/strength_analytics.dart';
import '../reports/team_overview.dart';
import 'time_zone_service.dart';

/// Reune en un solo informe todas las estadisticas que expone la API para un
/// equipo o un atleta. Cada llamada es independiente: si una falla, el resto
/// del informe se arma igual y el fallo queda en `warnings`.
class StatsReportService {
  final String _base = AppConfig.baseUrl;

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_base/$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  /// GET que devuelve el `data` de `{success, message, data}` (o el cuerpo
  /// tal cual si la respuesta no viene envuelta). `null` si no hay datos.
  Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    try {
      final res = await HttpLogger.get(_uri(path, query),
          showErrorNotices: false);
      if (res.statusCode == 404 || res.body.isEmpty) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded.containsKey('success')) {
        if (decoded['success'] == false) return null;
        return decoded['data'];
      }
      if (res.statusCode >= 400) return null;
      return decoded;
    } catch (e) {
      debugPrint('[StatsReport] $path -> $e');
      return null;
    }
  }

  Map<String, dynamic>? _asMap(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : null;

  List<Map<String, dynamic>> _asList(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const [];

  List<EvaluationSummary> _evaluations(dynamic v) =>
      _asList(v).map(EvaluationSummary.fromJson).toList()
        ..sort((a, b) =>
            (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)));

  /// Ultima evaluacion utilizable: la mas reciente terminada; si no hay,
  /// la mas reciente que no este cancelada.
  EvaluationSummary? latestUsable(List<EvaluationSummary> list) {
    for (final e in list) {
      if (e.isCompleted) return e;
    }
    for (final e in list) {
      if (!e.isCancelled) return e;
    }
    return null;
  }

  // ──────────────────────────────────────────────────────────────────
  // Equipo
  // ──────────────────────────────────────────────────────────────────

  Future<TeamReport> fetchTeamReport({
    required String teamId,
    required String teamName,
    String? coachId,
  }) async {
    final scope = <String, String>{
      'teamId': teamId,
      if (coachId != null && coachId.isNotEmpty) 'coachId': coachId,
    };
    final warnings = <String>[];

    final results = await Future.wait([
      _get('Statistics/DashboardIndicators', scope), // 0
      _get('Statistics/MonthlyEvolution', {...scope, 'months': '12'}), // 1
      _get('Statistics/TopPerformanceAthletes', {...scope, 'limit': '10'}), // 2
      _get('Statistics/RecentTests', {...scope, 'limit': '15'}), // 3
      _get('Statistics/TeamStrengthStats/$teamId'), // 4
      _get('AssessStrength/GetTeamEvaluations/$teamId'), // 5
      _get('AssessDirection/GetTeamEvaluations/$teamId'), // 6
      _get('Statistics/SaremasTeamStats/$teamId'), // 7
      _get('AssessSaremas/GetTeamEvaluations/$teamId'), // 8
    ]);

    final indicatorsMap = _asMap(results[0]);
    if (indicatorsMap == null) warnings.add('Indicadores generales');
    final strengthMap = _asMap(results[4]);

    final directionEvals = _evaluations(results[6]);
    final saremasEvals = _evaluations(results[8]);

    final lastDir = latestUsable(directionEvals);
    final lastSar = latestUsable(saremasEvals);

    final details = await Future.wait([
      lastDir == null ? Future.value(null) : directionEvaluation(lastDir),
      lastSar == null ? Future.value(null) : saremasEvaluation(lastSar),
    ]);

    return TeamReport(
      teamId: teamId,
      teamName: teamName,
      generatedAt: DateTime.now(),
      indicators: indicatorsMap == null
          ? const DashboardIndicators()
          : DashboardIndicators.fromJson(indicatorsMap),
      monthly: _asList(results[1]).map(MonthlyPoint.fromJson).toList(),
      topAthletes: _asList(results[2]).map(TopAthlete.fromJson).toList(),
      recentTests: _asList(results[3]).map(RecentTest.fromJson).toList(),
      strength: strengthMap == null
          ? const TeamStrengthStats()
          : TeamStrengthStats.fromJson(strengthMap),
      strengthEvaluations: _evaluations(results[5]),
      directionEvaluations: directionEvals,
      lastDirection: details[0] as EvaluationAthletes?,
      saremas: _asMap(results[7]) == null
          ? const SaremasTeamStats()
          : SaremasTeamStats.fromJson(_asMap(results[7])!),
      saremasEvaluations: saremasEvals,
      lastSaremas: details[1] as SaremasEvaluationStats?,
      warnings: warnings,
    );
  }

  /// Resumen transversal del equipo (entrenamiento, bienestar y pruebas) en los
  /// últimos [days] días: 30, 90, 180 o 365. `null` si no se pudo cargar.
  /// Con [from] y [to] pide ese rango de fechas (hasta 2 años) en vez de [days].
  Future<TeamOverview?> fetchTeamOverview(String teamId, int days, {DateTime? from, DateTime? to}) async {
    String day(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    try {
      final query = from != null && to != null ? {'from': day(from), 'to': day(to)} : {'days': '$days'};
      final res = await HttpLogger.get(_uri('v1/teams/$teamId/overview', query),
          headers: {'X-Time-Zone': TimeZoneService.instance.timeZone}, showErrorNotices: false);
      if (res.statusCode != 200 || res.body.isEmpty) return null;
      final decoded = jsonDecode(res.body);
      final data = decoded is Map ? decoded['data'] : null;
      return data is Map ? TeamOverview.fromJson(Map<String, dynamic>.from(data)) : null;
    } catch (e) {
      debugPrint('[StatsReport] overview -> $e');
      return null;
    }
  }

  /// Evaluaciones de fuerza terminadas del equipo con cada lanzamiento (para el
  /// análisis de Estadísticas › Fuerza). `null` si no se pudo cargar.
  Future<List<StrengthEval>?> fetchStrengthThrows(String teamId) async {
    try {
      final res = await HttpLogger.get(_uri('v1/teams/$teamId/strength-throws'),
          showErrorNotices: false);
      if (res.statusCode != 200 || res.body.isEmpty) return null;
      final decoded = jsonDecode(res.body);
      final data = decoded is Map ? decoded['data'] : null;
      if (data is! Map) return null;
      return (data['evaluations'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => StrengthEval.fromJson(Map<String, dynamic>.from(e)))
          .whereType<StrengthEval>()
          .toList();
    } catch (e) {
      debugPrint('[StatsReport] strength-throws -> $e');
      return null;
    }
  }

  Future<EvaluationAthletes?> directionEvaluation(EvaluationSummary e) async {
    final data =
        await _get('AssessDirection/GetEvaluationStatistics/${e.id}');
    final list = _asList(data).map(AthleteStrength.fromJson).toList()
      ..sort((a, b) => b.effectiveness.compareTo(a.effectiveness));
    return EvaluationAthletes(e, list);
  }

  Future<EvaluationAthletes?> strengthEvaluation(EvaluationSummary e) async {
    final data = await _get('AssessStrength/GetEvaluationStatistics/${e.id}');
    final list = _asList(data).map(AthleteStrength.fromJson).toList()
      ..sort((a, b) => b.effectiveness.compareTo(a.effectiveness));
    return EvaluationAthletes(e, list);
  }

  Future<SaremasEvaluationStats?> saremasEvaluation(EvaluationSummary e) async {
    final data =
        _asMap(await _get('AssessSaremas/GetEvaluationStatistics/${e.id}'));
    if (data == null) return null;
    return SaremasEvaluationStats.fromJson(e, data);
  }

  // ──────────────────────────────────────────────────────────────────
  // Atleta
  // ──────────────────────────────────────────────────────────────────

  Future<AthleteReport> fetchAthleteReport({
    required String athleteId,
    String athleteName = '',
    TeamReport? team,
  }) async {
    final results = await Future.wait([
      _get('Statistics/AthleteFullDashboard/$athleteId'),
      _get('Statistics/AthleteStats/$athleteId'),
      _get('Statistics/SaremasAthleteStats/$athleteId'),
    ]);

    final dashMap = _asMap(results[0]);
    final dashboard = dashMap == null
        ? const AthleteDashboard()
        : AthleteDashboard.fromJson(dashMap);

    // AthleteStats no trae fechas: se completan con las evaluaciones del
    // equipo cuando las tenemos, para ordenar el historial.
    final dates = <String, DateTime?>{
      for (final e in team?.strengthEvaluations ?? const <EvaluationSummary>[])
        e.id: e.date,
    };
    final history = _asList(results[1]).map((j) {
      final p = StrengthHistoryPoint.fromJson(j);
      return StrengthHistoryPoint(p.assessStrengthId, p.effectiveness,
          p.accuracy, p.date ?? dates[p.assessStrengthId]);
    }).toList();
    if (history.every((p) => p.date != null)) {
      history.sort((a, b) => a.date!.compareTo(b.date!));
    }

    final sarMap = _asMap(results[2]);

    AthleteStrength? last;
    for (final a in team?.strength.athletes ?? const <AthleteStrength>[]) {
      if (a.athleteId == athleteId) last = a;
    }

    final name = dashboard.athleteName.isNotEmpty
        ? dashboard.athleteName
        : athleteName;

    return AthleteReport(
      athleteId: athleteId,
      athleteName: name.isEmpty ? 'Atleta' : name,
      dashboard: dashboard,
      strengthHistory: history,
      saremas: sarMap == null
          ? const SaremasAthleteEvolution()
          : SaremasAthleteEvolution.fromJson(sarMap),
      lastStrength: last,
    );
  }
}

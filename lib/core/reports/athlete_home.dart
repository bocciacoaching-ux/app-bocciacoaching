/// "Mi resumen" del atleta (GET v1/me/home-summary) para su pantalla de inicio.
library;

import 'dart:convert';

import '../constants/app_config.dart';
import '../network/http_logger.dart';
import '../services/time_zone_service.dart';

double? _d(dynamic v) => v is num ? v.toDouble() : null;
int _i(dynamic v) => v is num ? v.toInt() : 0;
DateTime? _date(dynamic v) {
  final d = v == null ? null : DateTime.tryParse('$v');
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

List<Map<String, dynamic>> _list(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const [];

class HomeSession {
  final String id;
  final String? macrocycleName, microcycleType, periodName, scheduledTime;
  final int microcycleNumber, duration, parts, throws;
  final String status;
  const HomeSession(this.id, this.macrocycleName, this.microcycleType, this.periodName, this.scheduledTime,
      this.microcycleNumber, this.duration, this.parts, this.throws, this.status);

  factory HomeSession.fromJson(Map<String, dynamic> j) => HomeSession(
        '${j['trainingSessionId']}',
        j['macrocycleName'] as String?,
        j['microcycleType'] as String?,
        j['periodName'] as String?,
        j['scheduledTime'] as String?,
        _i(j['microcycleNumber']),
        _i(j['duration']),
        _i(j['parts']),
        _i(j['throws']),
        '${j['status'] ?? ''}'.toLowerCase(),
      );

  bool get isDone => status == 'terminada' || status == 'finalizada';
  bool get isInProgress => status == 'en_proceso' || status == 'enproceso' || status == 'pausada';
}

class HomeDay {
  final DateTime date;

  /// done | missed | pending | rest | partial
  final String status;
  final int sessions, done;
  const HomeDay(this.date, this.status, this.sessions, this.done);

  factory HomeDay.fromJson(Map<String, dynamic> j) =>
      HomeDay(_date(j['date']) ?? DateTime(2000), '${j['status'] ?? 'rest'}', _i(j['sessions']), _i(j['done']));
}

class HomeWellness {
  final DateTime date;
  final double score;
  final String? level;
  const HomeWellness(this.date, this.score, this.level);

  factory HomeWellness.fromJson(Map<String, dynamic> j) =>
      HomeWellness(_date(j['date']) ?? DateTime(2000), _d(j['score']) ?? 0, j['level'] as String?);
}

class HomeTest {
  final String key, label;
  final double? last, previous;
  final DateTime? lastDate;
  final List<(DateTime, double)> points;
  const HomeTest(this.key, this.label, this.last, this.previous, this.lastDate, this.points);

  factory HomeTest.fromJson(Map<String, dynamic> j) => HomeTest(
        '${j['key']}',
        '${j['label']}',
        _d(j['last']),
        _d(j['previous']),
        _date(j['lastDate']),
        [
          for (final p in _list(j['points']))
            if (_date(p['date']) != null && _d(p['value']) != null) (_date(p['date'])!, _d(p['value'])!),
        ],
      );

  double? get delta => last == null || previous == null ? null : last! - previous!;
}

class HomeEvent {
  final String name;
  final String? type, location;
  final DateTime? startDate;
  final int daysLeft;
  const HomeEvent(this.name, this.type, this.location, this.startDate, this.daysLeft);

  factory HomeEvent.fromJson(Map<String, dynamic> j) => HomeEvent('${j['name'] ?? ''}', j['type'] as String?,
      j['location'] as String?, _date(j['startDate']), _i(j['daysLeft']));
}

class AthleteHomeSummary {
  final DateTime? today;
  final List<HomeSession> todaySessions;
  final List<HomeDay> week;
  final double? weekLoad, weekRpe, weekPlannedRpe, monthCompliance, wellnessAverage;
  final int monthDone, monthDue;
  final List<HomeWellness> wellness;
  final List<HomeTest> tests;
  final HomeEvent? nextEvent;

  const AthleteHomeSummary({
    this.today,
    this.todaySessions = const [],
    this.week = const [],
    this.weekLoad,
    this.weekRpe,
    this.weekPlannedRpe,
    this.monthCompliance,
    this.wellnessAverage,
    this.monthDone = 0,
    this.monthDue = 0,
    this.wellness = const [],
    this.tests = const [],
    this.nextEvent,
  });

  factory AthleteHomeSummary.fromJson(Map<String, dynamic> j) => AthleteHomeSummary(
        today: _date(j['today']),
        todaySessions: _list(j['todaySessions']).map(HomeSession.fromJson).toList(),
        week: _list(j['week']).map(HomeDay.fromJson).toList(),
        weekLoad: _d(j['weekLoad']),
        weekRpe: _d(j['weekRpe']),
        weekPlannedRpe: _d(j['weekPlannedRpe']),
        monthCompliance: _d(j['monthCompliance']),
        wellnessAverage: _d(j['wellnessAverage']),
        monthDone: _i(j['monthDone']),
        monthDue: _i(j['monthDue']),
        wellness: _list(j['wellness']).map(HomeWellness.fromJson).toList(),
        tests: _list(j['tests']).map(HomeTest.fromJson).toList(),
        nextEvent: j['nextEvent'] is Map ? HomeEvent.fromJson(Map<String, dynamic>.from(j['nextEvent'] as Map)) : null,
      );

  HomeTest? test(String key) {
    for (final t in tests) {
      if (t.key == key) return t;
    }
    return null;
  }

  /// Bienestar de hoy, si ya respondió.
  HomeWellness? get wellnessToday {
    final t = today;
    if (t == null) return null;
    for (final w in wellness) {
      if (w.date == t) return w;
    }
    return null;
  }

  static Future<AthleteHomeSummary?> fetch() async {
    try {
      final res = await HttpLogger.get(Uri.parse('${AppConfig.baseUrl}/v1/me/home-summary'),
          headers: {'X-Time-Zone': TimeZoneService.instance.timeZone}, showErrorNotices: false);
      if (res.statusCode != 200 || res.body.isEmpty) return null;
      final body = jsonDecode(res.body);
      final data = body is Map ? body['data'] : null;
      return data is Map ? AthleteHomeSummary.fromJson(Map<String, dynamic>.from(data)) : null;
    } catch (_) {
      return null;
    }
  }
}

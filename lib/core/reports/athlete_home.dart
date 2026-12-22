/// "Mi resumen" del atleta (GET v1/me/home-summary) para su pantalla de inicio.
library;

import 'dart:convert';

import 'package:get/get.dart';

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

  /// Dimensiones 1-5 (más alto, mejor): sueño, fatiga, dolor muscular, estrés, ánimo.
  final int sleep, fatigue, musclePain, stress, mood;
  const HomeWellness(this.date, this.score, this.level,
      {this.sleep = 0, this.fatigue = 0, this.musclePain = 0, this.stress = 0, this.mood = 0});

  factory HomeWellness.fromJson(Map<String, dynamic> j) => HomeWellness(
        _date(j['date']) ?? DateTime(2000),
        _d(j['score']) ?? 0,
        j['level'] as String?,
        sleep: _i(j['sleep']),
        fatigue: _i(j['fatigue']),
        musclePain: _i(j['musclePain']),
        stress: _i(j['stress']),
        mood: _i(j['mood']),
      );

  int dimension(WellnessDimension d) => switch (d) {
        WellnessDimension.sleep => sleep,
        WellnessDimension.fatigue => fatigue,
        WellnessDimension.musclePain => musclePain,
        WellnessDimension.stress => stress,
        WellnessDimension.mood => mood,
      };

  bool get hasDimensions => sleep + fatigue + musclePain + stress + mood > 0;
}

enum WellnessDimension {
  sleep('Sueño'),
  fatigue('Fatiga'),
  musclePain('Dolor muscular'),
  stress('Estrés'),
  mood('Ánimo');

  final String label;
  const WellnessDimension(this.label);
}

/// Nombre de la dimensión en el idioma de la app (para pantallas; los PDF usan [WellnessDimension.label]).
extension WellnessDimensionTr on WellnessDimension {
  String get trLabel => 'bn.dim.$name'.tr;
}

/// Bienestar del atleta en un período (14, 30 o 90 días hasta hoy) y el período anterior.
class WellnessPeriod {
  final List<HomeWellness> all; // ordenados por fecha
  final DateTime today;
  final int days;

  WellnessPeriod(List<HomeWellness> entries, this.today, this.days)
      : all = [...entries]..sort((a, b) => a.date.compareTo(b.date));

  DateTime get from => today.subtract(Duration(days: days - 1));
  DateTime get previousFrom => from.subtract(Duration(days: days));

  List<HomeWellness> get entries => all.where((w) => !w.date.isBefore(from) && !w.date.isAfter(today)).toList();
  List<HomeWellness> get previous => all.where((w) => !w.date.isBefore(previousFrom) && w.date.isBefore(from)).toList();

  /// Días del período (de [from] a hoy) con su registro, o null si no respondió.
  List<(DateTime, HomeWellness?)> get timeline {
    final byDay = {for (final w in entries) w.date: w};
    return [
      for (var i = 0; i < days; i++)
        () {
          final d = from.add(Duration(days: i));
          final day = DateTime(d.year, d.month, d.day);
          return (day, byDay[day]);
        }(),
    ];
  }

  HomeWellness? get latest => entries.isEmpty ? null : entries.last;
  int get answered => entries.length;
  double? get average => entries.isEmpty ? null : entries.map((w) => w.score).reduce((a, b) => a + b) / entries.length;

  /// Días seguidos respondiendo hasta hoy (o hasta ayer, si hoy aún no responde).
  int get streak {
    final set = {for (final w in all) w.date};
    var d = set.contains(today) ? today : today.subtract(const Duration(days: 1));
    var n = 0;
    while (set.contains(DateTime(d.year, d.month, d.day))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Cantidad de días Óptimo, Precaución y Riesgo.
  ({int green, int yellow, int red}) get distribution {
    var g = 0, y = 0, r = 0;
    for (final w in entries) {
      switch (levelOf(w)) {
        case 'Green':
          g++;
        case 'Yellow':
          y++;
        default:
          r++;
      }
    }
    return (green: g, yellow: y, red: r);
  }

  static String levelOf(HomeWellness w) =>
      w.level ?? (w.score >= 4 ? 'Green' : (w.score >= 3 ? 'Yellow' : 'Red'));

  /// Promedio de los 7 días anteriores a [w] (sin contarlo).
  double? average7Before(HomeWellness w) {
    final start = w.date.subtract(const Duration(days: 7));
    final l = all.where((x) => x.date.isBefore(w.date) && !x.date.isBefore(start)).toList();
    return l.isEmpty ? null : l.map((x) => x.score).reduce((a, b) => a + b) / l.length;
  }

  /// Promedio móvil de 7 días (incluye el día) para cada día del período.
  List<double?> get movingAverage => [
        for (final (d, _) in timeline)
          () {
            final start = d.subtract(const Duration(days: 6));
            final l = all.where((x) => !x.date.isBefore(start) && !x.date.isAfter(d)).toList();
            return l.isEmpty ? null : l.map((x) => x.score).reduce((a, b) => a + b) / l.length;
          }(),
      ];

  static double? _avgDim(List<HomeWellness> l, WellnessDimension d) {
    final v = l.where((w) => w.hasDimensions).map((w) => w.dimension(d)).toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  double? dimensionAverage(WellnessDimension d) => _avgDim(entries, d);
  double? dimensionPrevious(WellnessDimension d) => _avgDim(previous, d);

  /// Dimensión con el promedio más bajo del período.
  (WellnessDimension, double)? get lowest {
    (WellnessDimension, double)? low;
    for (final d in WellnessDimension.values) {
      final v = dimensionAverage(d);
      if (v != null && (low == null || v < low.$2)) low = (d, v);
    }
    return low;
  }

  /// Dimensiones del último registro que bajaron 0,5 o más frente a los 7 días anteriores.
  List<WellnessDimension> get droppedToday {
    final w = latest;
    if (w == null || !w.hasDimensions) return const [];
    final start = w.date.subtract(const Duration(days: 7));
    final before = all.where((x) => x.date.isBefore(w.date) && !x.date.isBefore(start)).toList();
    final drops = <(WellnessDimension, double)>[];
    for (final d in WellnessDimension.values) {
      final b = _avgDim(before, d);
      if (b != null && b - w.dimension(d) >= 0.5) drops.add((d, b - w.dimension(d)));
    }
    drops.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final x in drops.take(2)) x.$1];
  }

  /// Promedio de cada dimensión por día (14 días) o por semana (30 y 90 días).
  List<(String, Map<WellnessDimension, double>)> get dimensionSeries {
    final groups = <DateTime, List<HomeWellness>>{};
    for (final w in entries.where((w) => w.hasDimensions)) {
      final key = days <= 14 ? w.date : w.date.subtract(Duration(days: w.date.weekday - 1));
      groups.putIfAbsent(key, () => []).add(w);
    }
    final keys = groups.keys.toList()..sort();
    return [
      for (final k in keys)
        (
          '${k.day.toString().padLeft(2, '0')}/${k.month.toString().padLeft(2, '0')}',
          {for (final d in WellnessDimension.values) d: _avgDim(groups[k]!, d)!},
        ),
    ];
  }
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

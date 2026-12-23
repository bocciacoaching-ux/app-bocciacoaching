import 'package:get/get.dart';
import 'athlete_home.dart';

double? _d(dynamic v) => v is num ? v.toDouble() : null;
int _i(dynamic v) => v is num ? v.toInt() : 0;
DateTime? _date(dynamic v) {
  final d = v == null ? null : DateTime.tryParse('$v');
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

double? _avg(Iterable<double> v) => v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;

class TeamWellnessAthlete {
  final String id;
  final String name;
  const TeamWellnessAthlete(this.id, this.name);
}

/// Historial de bienestar del equipo: `GET /v1/teams/{teamId}/wellness/history`.
class TeamWellnessHistory {
  final DateTime from;
  final DateTime to;
  final List<TeamWellnessAthlete> athletes;

  /// Registros por atleta, ordenados por fecha (un registro por día).
  final Map<String, List<HomeWellness>> byAthlete;

  TeamWellnessHistory({required this.from, required this.to, required this.athletes, required this.byAthlete});

  factory TeamWellnessHistory.fromJson(Map<String, dynamic> j) {
    final athletes = <TeamWellnessAthlete>[
      for (final a in (j['athletes'] as List? ?? const []).whereType<Map>())
        TeamWellnessAthlete('${a['athleteId'] ?? ''}', '${a['athleteName'] ?? ''}'.trim()),
    ];
    final byAthlete = <String, Map<DateTime, HomeWellness>>{};
    for (final r in (j['records'] as List? ?? const []).whereType<Map>()) {
      final date = _date(r['date']);
      final id = '${r['athleteId'] ?? ''}';
      if (date == null || id.isEmpty) continue;
      (byAthlete[id] ??= {})[date] = HomeWellness(
        date,
        _d(r['averageScore']) ?? 0,
        r['readinessLevel'] as String?,
        sleep: _i(r['sleep']),
        fatigue: _i(r['fatigue']),
        musclePain: _i(r['musclePain']),
        stress: _i(r['stress']),
        mood: _i(r['mood']),
      );
    }
    final today = _day(DateTime.now());
    return TeamWellnessHistory(
      from: _date(j['from']) ?? today,
      to: _date(j['to']) ?? today,
      athletes: athletes,
      byAthlete: {
        for (final e in byAthlete.entries) e.key: (e.value.values.toList()..sort((a, b) => a.date.compareTo(b.date))),
      },
    );
  }
}

class TeamHeatRow {
  final TeamWellnessAthlete athlete;
  final List<HomeWellness?> cells;
  final double? average;
  const TeamHeatRow(this.athlete, this.cells, this.average);
}

class TeamTrendDay {
  final DateTime date;
  final double? average;

  /// % de atletas que respondieron ese día (0-100).
  final double responseRate;
  const TeamTrendDay(this.date, this.average, this.responseRate);
}

class TeamDimension {
  final WellnessDimension dimension;
  final double? value;
  final double? previous;
  const TeamDimension(this.dimension, this.value, this.previous);
  double? get diff => value == null || previous == null ? null : value! - previous!;
}

class TeamWellnessAlert {
  final TeamWellnessAthlete athlete;

  /// 2 = riesgo, 1 = precaución.
  final int severity;
  final String text;

  /// Tipo de aviso (para no comparar textos, que van traducidos): 'risk' cuando
  /// estuvo en riesgo en los últimos días.
  final String? kind;
  const TeamWellnessAlert(this.athlete, this.severity, this.text, {this.kind});
}

/// Indicadores del equipo calculados desde el historial, para el día elegido.
class TeamWellnessAnalytics {
  final TeamWellnessHistory history;
  final DateTime day;

  TeamWellnessAnalytics(this.history, DateTime day) : day = _day(day);

  List<HomeWellness> _of(String id) => history.byAthlete[id] ?? const [];

  HomeWellness? _on(String id, DateTime d) {
    for (final w in _of(id)) {
      if (w.date == d) return w;
    }
    return null;
  }

  List<DateTime> days(int n) => [for (var i = n - 1; i >= 0; i--) _day(day.subtract(Duration(days: i)))];

  Iterable<HomeWellness> _between(DateTime from, DateTime to) => history.athletes
      .expand((a) => _of(a.id))
      .where((w) => !w.date.isBefore(from) && !w.date.isAfter(to));

  /// Mapa de calor: cada atleta con sus [n] días (null = no respondió).
  List<TeamHeatRow> heatmap([int n = 14]) {
    final cols = days(n);
    return [
      for (final a in history.athletes)
        () {
          final cells = [for (final d in cols) _on(a.id, d)];
          return TeamHeatRow(a, cells, _avg(cells.whereType<HomeWellness>().map((w) => w.score)));
        }(),
    ];
  }

  /// Promedio diario del equipo y % de respuesta en los últimos [n] días.
  List<TeamTrendDay> trend([int n = 30]) {
    final total = history.athletes.length;
    return [
      for (final d in days(n))
        () {
          final rows = [for (final a in history.athletes) _on(a.id, d)].whereType<HomeWellness>().toList();
          return TeamTrendDay(d, _avg(rows.map((w) => w.score)), total == 0 ? 0 : rows.length * 100 / total);
        }(),
    ];
  }

  /// Promedio del equipo en el día elegido.
  double? get average => _avg(_between(day, day).map((w) => w.score));

  /// Promedio del equipo en los 7 días anteriores al día elegido.
  double? get averagePrevious7 =>
      _avg(_between(day.subtract(const Duration(days: 7)), day.subtract(const Duration(days: 1))).map((w) => w.score));

  List<TeamDimension> get dimensions {
    final today = _between(day, day).where((w) => w.hasDimensions).toList();
    final before = _between(day.subtract(const Duration(days: 7)), day.subtract(const Duration(days: 1)))
        .where((w) => w.hasDimensions)
        .toList();
    return [
      for (final d in WellnessDimension.values)
        TeamDimension(
          d,
          _avg(today.map((w) => w.dimension(d).toDouble())),
          _avg(before.map((w) => w.dimension(d).toDouble())),
        ),
    ];
  }

  /// Atletas a vigilar (como mucho una alerta por atleta), los de riesgo primero.
  List<TeamWellnessAlert> get alerts {
    final out = <TeamWellnessAlert>[];
    final week = days(7);
    final fortnight = days(14);
    for (final a in history.athletes) {
      final all = _of(a.id);
      if (all.isEmpty) continue; // nunca ha respondido: lo muestra "Pendientes"
      final reds = week.where((d) => _on(a.id, d)?.level == 'Red').length;
      if (reds >= 2) {
        out.add(TeamWellnessAlert(a, 2, 'teamWellness.riesgoUltimos7Dias'.trParams({'a': '$reds'}), kind: 'risk'));
        continue;
      }
      final today = _on(a.id, day);
      if (today != null) {
        final prev = all
            .where((w) => w.date.isBefore(day) && !w.date.isBefore(day.subtract(const Duration(days: 7))))
            .map((w) => w.score)
            .toList();
        final base = prev.length >= 3 ? _avg(prev) : null;
        if (base != null && base - today.score >= 1.0) {
          final low = today.hasDimensions
              ? (WellnessDimension.values.toList()..sort((x, y) => today.dimension(x).compareTo(today.dimension(y))))
                  .take(2)
                  .map((d) => d.trLabel.toLowerCase())
                  .join(' ${'tw.y'.tr} ')
              : null;
          out.add(TeamWellnessAlert(
              a,
              today.level == 'Red' ? 2 : 1,
              'tw.bajo'.trParams({'a': _fmt(base - today.score), 'b': low == null ? '' : ' ($low)'})));
          continue;
        }
      }
      var missing = 0;
      for (final d in fortnight.reversed) {
        if (_on(a.id, d) != null) break;
        missing++;
      }
      if (missing >= 2) {
        out.add(TeamWellnessAlert(
            a,
            1,
            missing == fortnight.length
                ? 'teamWellness.noRespondeHaceDias'.trParams({'a': '${fortnight.length}'})
                : 'teamWellness.llevaDiasSinResponder'.trParams({'a': '$missing'})));
        continue;
      }
      final answered = fortnight.where((d) => _on(a.id, d) != null).length;
      final rate = answered * 100 / fortnight.length;
      if (rate < 60 && answered > 0) {
        out.add(TeamWellnessAlert(a, 1, 'teamWellness.respondioUltimos14Dias'.trParams({'a': '${rate.round()}'})));
      }
    }
    out.sort((x, y) => y.severity != x.severity ? y.severity.compareTo(x.severity) : x.athlete.name.compareTo(y.athlete.name));
    return out;
  }

  static String _fmt(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
}

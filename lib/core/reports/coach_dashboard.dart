import '../../data/models/team_home.dart';
import 'athlete_home.dart';
import 'team_overview.dart';
import 'team_wellness.dart';

/// Un aviso para el entrenador. [level]: 2 = riesgo, 1 = precaución, 0 = buena noticia.
class CoachAttention {
  final int level;
  final String athleteId;
  final String athleteName;
  final String text;
  const CoachAttention(this.level, this.athleteId, this.athleteName, this.text);
}

/// Una fila de la tabla "Estado de los deportistas".
class CoachRosterRow {
  final String athleteId;
  final String name;
  final String? category;

  /// Últimos 7 días de bienestar (el último es hoy); null = no respondió.
  final List<HomeWellness?> week;
  final HomeWellness? today;
  final double? compliance;
  final double? acwr;
  final double? strength, direction, saremas;
  final double? strengthTrend;
  final DateTime? lastEvaluation;

  const CoachRosterRow({
    required this.athleteId,
    required this.name,
    this.category,
    this.week = const [],
    this.today,
    this.compliance,
    this.acwr,
    this.strength,
    this.direction,
    this.saremas,
    this.strengthTrend,
    this.lastEvaluation,
  });
}

/// Combina el inicio del equipo, el resumen de Estadísticas y el historial de bienestar.
class CoachDashboard {
  final TeamHome home;
  final TeamOverview? overview;
  final TeamWellnessAnalytics? wellness;

  const CoachDashboard(this.home, {this.overview, this.wellness});

  /// Próxima competencia (o, si no hay, el próximo evento).
  TeamHomeEvent? get nextCompetition {
    final events = [...home.events]..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
    for (final e in events) {
      if (e.daysLeft >= 0 && e.type.toLowerCase().contains('compet')) return e;
    }
    return events.where((e) => e.daysLeft >= 0).firstOrNull;
  }

  /// Semáforo de hoy de un deportista (del historial de bienestar).
  HomeWellness? todayOf(String athleteId) {
    final w = wellness;
    if (w == null || athleteId.isEmpty) return null;
    for (final e in w.history.byAthlete[athleteId] ?? const <HomeWellness>[]) {
      if (e.date == w.day) return e;
    }
    return null;
  }

  /// Avisos: los del resumen de Estadísticas (riesgo, carga, cumplimiento,
  /// evaluaciones, mejoras) más los de bienestar que no repiten un riesgo ya avisado.
  List<CoachAttention> get attention {
    final out = <CoachAttention>[];
    for (final a in overview?.alerts ?? const <OverviewAlert>[]) {
      out.add(CoachAttention(switch (a.level) { 'red' => 2, 'yellow' => 1, _ => 0 }, a.athleteId, a.athleteName, a.message));
    }
    final riskIds = {for (final a in out.where((a) => a.level == 2)) a.athleteId};
    for (final a in wellness?.alerts ?? const <TeamWellnessAlert>[]) {
      if (a.text.startsWith('en riesgo') && riskIds.contains(a.athlete.id)) continue;
      out.add(CoachAttention(a.severity, a.athlete.id, a.athlete.name, a.text));
    }
    final order = [for (var i = 0; i < out.length; i++) i];
    order.sort((x, y) {
      final byLevel = out[y].level.compareTo(out[x].level);
      return byLevel != 0 ? byLevel : x.compareTo(y);
    });
    return [for (final i in order) out[i]];
  }

  /// Deportistas: los del equipo según el resumen de Estadísticas, el historial de
  /// bienestar y el rendimiento del inicio (sin repetir), ordenados por nombre.
  List<CoachRosterRow> get roster {
    final names = <String, String>{};
    for (final a in overview?.athletes ?? const <OverviewAthlete>[]) {
      names[a.athleteId] = a.name;
    }
    for (final a in wellness?.history.athletes ?? const <TeamWellnessAthlete>[]) {
      names.putIfAbsent(a.id, () => a.name);
    }
    for (final a in home.performance.athletes) {
      names.putIfAbsent(a.athleteId, () => a.athleteName);
    }
    final ov = {for (final a in overview?.athletes ?? const <OverviewAthlete>[]) a.athleteId: a};
    final perf = {for (final a in home.performance.athletes) a.athleteId: a};
    final heat = {for (final r in wellness?.heatmap(7) ?? const <TeamHeatRow>[]) r.athlete.id: r};

    final rows = [
      for (final e in names.entries)
        () {
          final o = ov[e.key];
          final p = perf[e.key];
          final week = heat[e.key]?.cells ?? const <HomeWellness?>[];
          return CoachRosterRow(
            athleteId: e.key,
            name: e.value,
            category: p?.category,
            week: week,
            today: week.isEmpty ? null : week.last,
            compliance: o?.compliance,
            acwr: o?.acwr,
            strength: o?.strength ?? p?.strength,
            direction: o?.direction ?? p?.direction,
            saremas: o?.saremas ?? p?.saremas,
            strengthTrend: p?.strengthTrend,
            lastEvaluation: o?.lastEvaluation ?? p?.lastEvaluationDate,
          );
        }(),
    ];
    rows.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return rows;
  }

  /// Promedio del equipo en bienestar de cada uno de los últimos [n] días (para la minigráfica).
  List<double> wellnessSpark([int n = 7]) =>
      [for (final d in wellness?.trend(n) ?? const <TeamTrendDay>[]) if (d.average != null) d.average!];
}

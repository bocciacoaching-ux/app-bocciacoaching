import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Componentes técnicos del microciclo (mismas claves que la API).
class TrainingComponentStyle {
  static const order = ['propulsion', 'saremas', '2x1', 'escenarios', 'otros'];

  static Color color(String key) => switch (key) {
        'propulsion' => AppColors.headerGradientBottom,
        'saremas' => AppColors.chart3,
        '2x1' => AppColors.chart2,
        'escenarios' => AppColors.chart5,
        _ => AppColors.borderStrong,
      };

  static String hex(String key) => switch (key) {
        'propulsion' => '#477D9E',
        'saremas' => '#6366F1',
        '2x1' => '#14B8A6',
        'escenarios' => '#EAB308',
        _ => '#858C94',
      };

  static IconData icon(String key) => switch (key) {
        'propulsion' => Icons.trending_up_rounded,
        'saremas' => Icons.track_changes_rounded,
        '2x1' => Icons.join_inner_rounded,
        'escenarios' => Icons.sports_score_rounded,
        _ => Icons.more_horiz_rounded,
      };
}

double? _d(Object? v) => v is num ? v.toDouble() : null;
int _i(Object? v) => v is num ? v.toInt() : 0;

/// Volumen de lanzamientos: planificados, hechos y acertados.
class TrainingVolume {
  final int planned;
  final int done;
  final int scored;
  final int hits;
  final int setsPlanned;
  final int setsDone;
  final double? effectiveness;
  final double? compliance;

  const TrainingVolume({
    this.planned = 0,
    this.done = 0,
    this.scored = 0,
    this.hits = 0,
    this.setsPlanned = 0,
    this.setsDone = 0,
    this.effectiveness,
    this.compliance,
  });

  factory TrainingVolume.fromJson(Map<String, dynamic> j) => TrainingVolume(
        planned: _i(j['planned']),
        done: _i(j['done']),
        scored: _i(j['scored']),
        hits: _i(j['hits']),
        setsPlanned: _i(j['setsPlanned']),
        setsDone: _i(j['setsDone']),
        effectiveness: _d(j['effectiveness']),
        compliance: _d(j['compliance']),
      );
}

class TrainingExercise {
  final String code;
  final String name;
  final TrainingVolume v;
  const TrainingExercise({required this.code, required this.name, required this.v});

  factory TrainingExercise.fromJson(Map<String, dynamic> j) => TrainingExercise(
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        v: TrainingVolume.fromJson(j),
      );

  /// "Ap · Aproximación" (sin repetir si el código es el nombre).
  String get label => code.isEmpty || code == name ? name : '$code · $name';
}

class TrainingComponent {
  final String key;
  final String name;
  final TrainingVolume v;
  final List<TrainingExercise> exercises;
  const TrainingComponent({required this.key, required this.name, required this.v, required this.exercises});

  factory TrainingComponent.fromJson(Map<String, dynamic> j) => TrainingComponent(
        key: (j['key'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        v: TrainingVolume.fromJson(j),
        exercises: ((j['exercises'] as List?) ?? const [])
            .map((e) => TrainingExercise.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

Map<String, double?> _effMap(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries) e.key.toString(): _d(e.value),
    };

class TrainingAthleteRow {
  final String athleteId;
  final String name;
  final String? image;
  final int sessions;
  final int sessionsDone;
  final double? avgRpe;
  final TrainingVolume v;
  final Map<String, double?> effectivenessByComponent;
  final Map<String, int> doneByComponent;

  const TrainingAthleteRow({
    required this.athleteId,
    required this.name,
    this.image,
    required this.sessions,
    required this.sessionsDone,
    this.avgRpe,
    required this.v,
    required this.effectivenessByComponent,
    required this.doneByComponent,
  });

  factory TrainingAthleteRow.fromJson(Map<String, dynamic> j) => TrainingAthleteRow(
        athleteId: (j['athleteId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        image: j['image']?.toString(),
        sessions: _i(j['sessions']),
        sessionsDone: _i(j['sessionsDone']),
        avgRpe: _d(j['avgRpe']),
        v: TrainingVolume.fromJson(j),
        effectivenessByComponent: _effMap(j['effectivenessByComponent']),
        doneByComponent: {
          for (final e in ((j['doneByComponent'] as Map?) ?? const {}).entries) e.key.toString(): _i(e.value),
        },
      );
}

class TrainingWeek {
  final DateTime weekStart;
  final TrainingVolume v;
  final Map<String, double?> effectivenessByComponent;
  const TrainingWeek({required this.weekStart, required this.v, required this.effectivenessByComponent});

  factory TrainingWeek.fromJson(Map<String, dynamic> j) => TrainingWeek(
        weekStart: DateTime.tryParse(j['weekStart']?.toString() ?? '') ?? DateTime.now(),
        v: TrainingVolume.fromJson(j),
        effectivenessByComponent: _effMap(j['effectivenessByComponent']),
      );
}

class TrainingAthleteOption {
  final String id;
  final String name;
  final String? image;
  const TrainingAthleteOption({required this.id, required this.name, this.image});

  factory TrainingAthleteOption.fromJson(Map<String, dynamic> j) => TrainingAthleteOption(
        id: (j['athleteId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        image: j['image']?.toString(),
      );
}

/// Indicadores de entrenamiento por componente técnico (`GET /v1/statistics/training`).
class TrainingIndicators {
  final String? athleteId;
  final String? athleteName;
  final DateTime from;
  final DateTime to;
  final int sessions;
  final int sessionsDone;
  final int athletes;
  final double? avgRpe;
  final TrainingVolume total;
  final List<TrainingComponent> components;
  final List<TrainingAthleteRow> athleteRows;
  final List<TrainingWeek> weeks;
  final List<TrainingAthleteOption> athleteOptions;

  const TrainingIndicators({
    this.athleteId,
    this.athleteName,
    required this.from,
    required this.to,
    required this.sessions,
    required this.sessionsDone,
    required this.athletes,
    this.avgRpe,
    required this.total,
    required this.components,
    required this.athleteRows,
    required this.weeks,
    required this.athleteOptions,
  });

  bool get isEmpty => total.planned == 0;

  factory TrainingIndicators.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        ((j[k] as List?) ?? const []).map((e) => f(e as Map<String, dynamic>)).toList();
    return TrainingIndicators(
      athleteId: j['athleteId']?.toString(),
      athleteName: j['athleteName']?.toString(),
      from: DateTime.tryParse(j['from']?.toString() ?? '') ?? DateTime.now(),
      to: DateTime.tryParse(j['to']?.toString() ?? '') ?? DateTime.now(),
      sessions: _i(j['sessions']),
      sessionsDone: _i(j['sessionsDone']),
      athletes: _i(j['athletes']),
      avgRpe: _d(j['avgRpe']),
      total: TrainingVolume.fromJson((j['total'] as Map<String, dynamic>?) ?? const {}),
      components: list('components', TrainingComponent.fromJson),
      athleteRows: list('athleteRows', TrainingAthleteRow.fromJson),
      weeks: list('weeks', TrainingWeek.fromJson),
      athleteOptions: list('athleteOptions', TrainingAthleteOption.fromJson),
    );
  }
}

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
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
        'propulsion' => Symbols.trending_up_rounded,
        'saremas' => Symbols.track_changes_rounded,
        '2x1' => Symbols.join_inner_rounded,
        'escenarios' => Symbols.sports_score_rounded,
        _ => Symbols.more_horiz_rounded,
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
/// Un corte del análisis (rango, cajón, mano...): volumen y aciertos.
class TrainingGroup {
  final String key;
  final String label;
  final TrainingVolume v;

  /// Sesiones hechas (solo en el corte por día de la semana).
  final int sessions;
  const TrainingGroup(this.key, this.label, this.v, {this.sessions = 0});

  factory TrainingGroup.fromJson(Map<String, dynamic> j) => TrainingGroup(
      j['key']?.toString() ?? '', j['label']?.toString() ?? '', TrainingVolume.fromJson(j),
      sessions: _i(j['sessions']));
}

class TrainingRpeWeek {
  final DateTime weekStart;
  final double? plannedRpe, reportedRpe, startFatigue, endFatigue;
  const TrainingRpeWeek(this.weekStart, this.plannedRpe, this.reportedRpe, this.startFatigue, this.endFatigue);

  factory TrainingRpeWeek.fromJson(Map<String, dynamic> j) => TrainingRpeWeek(
      DateTime.tryParse(j['weekStart']?.toString() ?? '') ?? DateTime(2000),
      _d(j['plannedRpe']),
      _d(j['reportedRpe']),
      _d(j['startFatigue']),
      _d(j['endFatigue']));
}

/// Análisis de los ejercicios del período según su montaje y su momento.
class TrainingAnalysis {
  final double minutes;
  final double? weeklyLoad, avgPlannedRpe, avgSatisfaction;
  final List<TrainingGroup> byRange, byMeters, byBox, byHand, byColor, byModality, byDiagonal, bySessionMoment, byWeekday;
  final int goalsReached, goalsMinimum, goalsMissed;
  final int validatedSets, validatedThrows, validatedAthleteHits, validatedCoachHits;
  final List<TrainingRpeWeek> rpeWeeks;

  const TrainingAnalysis({
    this.minutes = 0,
    this.weeklyLoad,
    this.avgPlannedRpe,
    this.avgSatisfaction,
    this.byRange = const [],
    this.byMeters = const [],
    this.byBox = const [],
    this.byHand = const [],
    this.byColor = const [],
    this.byModality = const [],
    this.byDiagonal = const [],
    this.bySessionMoment = const [],
    this.byWeekday = const [],
    this.goalsReached = 0,
    this.goalsMinimum = 0,
    this.goalsMissed = 0,
    this.validatedSets = 0,
    this.validatedThrows = 0,
    this.validatedAthleteHits = 0,
    this.validatedCoachHits = 0,
    this.rpeWeeks = const [],
  });

  factory TrainingAnalysis.fromJson(Map<String, dynamic> j) {
    List<TrainingGroup> g(String k) =>
        ((j[k] as List?) ?? const []).map((e) => TrainingGroup.fromJson(e as Map<String, dynamic>)).toList();
    return TrainingAnalysis(
      minutes: _d(j['minutes']) ?? 0,
      weeklyLoad: _d(j['weeklyLoad']),
      avgPlannedRpe: _d(j['avgPlannedRpe']),
      avgSatisfaction: _d(j['avgSatisfaction']),
      byRange: g('byRange'),
      byMeters: g('byMeters'),
      byBox: g('byBox'),
      byHand: g('byHand'),
      byColor: g('byColor'),
      byModality: g('byModality'),
      byDiagonal: g('byDiagonal'),
      bySessionMoment: g('bySessionMoment'),
      byWeekday: g('byWeekday'),
      goalsReached: _i(j['goalsReached']),
      goalsMinimum: _i(j['goalsMinimum']),
      goalsMissed: _i(j['goalsMissed']),
      validatedSets: _i(j['validatedSets']),
      validatedThrows: _i(j['validatedThrows']),
      validatedAthleteHits: _i(j['validatedAthleteHits']),
      validatedCoachHits: _i(j['validatedCoachHits']),
      rpeWeeks: ((j['rpeWeeks'] as List?) ?? const [])
          .map((e) => TrainingRpeWeek.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  int get goals => goalsReached + goalsMinimum + goalsMissed;

  /// Diferencia (pts) entre el % de aciertos del atleta y el que valida el entrenador.
  double? get validationGap => validatedThrows == 0
      ? null
      : (validatedAthleteHits - validatedCoachHits) * 100 / validatedThrows;

  static const int _minScored = 20;

  /// Grupos con suficientes lanzamientos con aciertos para comparar.
  static List<TrainingGroup> _usable(List<TrainingGroup> l) =>
      l.where((g) => g.v.scored >= _minScored && g.v.effectiveness != null).toList();

  static String _n(double v, [int dec = 0]) => v.toStringAsFixed(dec).replaceAll('.', ',');

  /// Nombre de un grupo en el idioma de la app (la API manda el nombre en español).
  static String _groupLabel(TrainingGroup g) => switch (g.key) {
        'corta' || 'media' || 'larga' => 'srange.${g.key}'.tr,
        _ when int.tryParse(g.key) != null => 'sectionSetup.cajon'.trParams({'a': g.key}),
        _ => g.label,
      };

  /// Hallazgos con **negritas**, calculados con los cortes del período.
  List<String> insights() {
    final out = <String>[];

    final ranges = _usable(byRange);
    if (ranges.length >= 2) {
      final worst = ranges.reduce((a, b) => a.v.effectiveness! <= b.v.effectiveness! ? a : b);
      final best = ranges.reduce((a, b) => a.v.effectiveness! >= b.v.effectiveness! ? a : b);
      if (best.v.effectiveness! - worst.v.effectiveness! >= 10) {
        out.add('ti.peorDistancia'.trParams({
          'a': _groupLabel(worst).toLowerCase(),
          'b': _n(worst.v.effectiveness!),
          'c': _n(best.v.effectiveness!),
          'd': _groupLabel(best).toLowerCase(),
        }));
      }
    }

    final hands = {for (final g in _usable(byHand)) g.key: g};
    final r = hands['derecha'], l = hands['izquierda'];
    if (r != null && l != null && (r.v.effectiveness! - l.v.effectiveness!).abs() >= 8) {
      final rightWeak = r.v.effectiveness! < l.v.effectiveness!;
      out.add((rightWeak ? 'ti.manoDer' : 'ti.manoIzq').trParams({'a': _n((r.v.effectiveness! - l.v.effectiveness!).abs())}));
    }

    final boxes = _usable(byBox);
    if (boxes.length >= 3) {
      final worst = boxes.reduce((a, b) => a.v.effectiveness! <= b.v.effectiveness! ? a : b);
      final others = boxes.where((b) => b != worst).toList();
      final avg = others.map((b) => b.v.effectiveness!).reduce((a, b) => a + b) / others.length;
      if (avg - worst.v.effectiveness! >= 10) {
        out.add('ti.peorCajon'.trParams({'a': _groupLabel(worst).toLowerCase(), 'b': _n(worst.v.effectiveness!), 'c': _n(avg)}));
      }
    }

    final moments = {for (final g in _usable(bySessionMoment)) g.key: g};
    final start = moments['inicio'], end = moments['final'];
    if (start != null && end != null && start.v.effectiveness! - end.v.effectiveness! >= 5) {
      out.add('trainingIndicators.ultimaParteSesionesEfectividad'.trParams({'a': '${_n(start.v.effectiveness! - end.v.effectiveness!)}'}));
    }

    final gap = validationGap;
    if (gap != null && validatedSets >= 5 && gap.abs() >= 5) {
      out.add(gap > 0
          ? 'trainingIndicators.atletasRegistranPtsMas'.trParams({'a': '${_n(gap, 1)}'})
          : 'trainingIndicators.entrenadorValidaPtsMas'.trParams({'a': '${_n(-gap, 1)}'}));
    }

    final diag = {for (final g in _usable(byDiagonal)) g.key: g};
    final own = diag['propia'], other = diag['contraria'];
    if (own != null && other != null && own.v.effectiveness! - other.v.effectiveness! >= 8) {
      out.add('trainingIndicators.desdeDiagonalContrariaAcierta'.trParams({'a': '${_n(own.v.effectiveness! - other.v.effectiveness!)}'}));
    }
    return out;
  }
}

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
  final TrainingAnalysis analysis;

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
    this.analysis = const TrainingAnalysis(),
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
      analysis: j['analysis'] is Map<String, dynamic>
          ? TrainingAnalysis.fromJson(j['analysis'] as Map<String, dynamic>)
          : const TrainingAnalysis(),
    );
  }
}

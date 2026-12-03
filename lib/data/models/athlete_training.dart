/// Modo entrenamiento del atleta (`/api/v1/me/training`): racha, XP y la
/// sesión en formato de tarjetas.
library;

import 'section_setup.dart';

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

String _norm(String s) => s.trim().toLowerCase();

class StreakDay {
  final DateTime? date;
  final String state; // done | missed | pending | in_progress | rest
  final bool isToday;
  const StreakDay(this.date, this.state, this.isToday);
}

class TrainingSessionCard {
  final String id;
  final DateTime? date;
  final String dayOfWeek;
  final String status;
  final String macrocycleName;
  final int microcycleNumber;
  final String microcycleType;
  final int duration;
  final int throws;
  final int sections;
  final int sectionsDone;
  final int? durationSeconds;

  const TrainingSessionCard({
    required this.id,
    this.date,
    this.dayOfWeek = '',
    this.status = '',
    this.macrocycleName = '',
    this.microcycleNumber = 0,
    this.microcycleType = '',
    this.duration = 0,
    this.throws = 0,
    this.sections = 0,
    this.sectionsDone = 0,
    this.durationSeconds,
  });

  bool get inProgress => _norm(status) == 'en_proceso';
  bool get isDone => _norm(status) == 'terminada' || _norm(status) == 'finalizada';

  factory TrainingSessionCard.fromJson(Map<String, dynamic> j) => TrainingSessionCard(
        id: _s(j['trainingSessionId']),
        date: _date(j['date']),
        dayOfWeek: _s(j['dayOfWeek']),
        status: _s(j['status']),
        macrocycleName: _s(j['macrocycleName']),
        microcycleNumber: _i(j['microcycleNumber']),
        microcycleType: _s(j['microcycleType']),
        duration: _i(j['duration']),
        throws: _i(j['throws']),
        sections: _i(j['sections']),
        sectionsDone: _i(j['sectionsDone']),
        durationSeconds: j['durationSeconds'] == null ? null : _i(j['durationSeconds']),
      );
}

class TrainingStreak {
  final int currentStreak;
  final int bestStreak;
  final int totalCompleted;
  final int totalMinutes;
  final int totalThrows;
  final int xp;
  final int level;
  final int levelXp;
  final int levelGoal;
  final int weekScheduled;
  final int weekCompleted;
  final List<StreakDay> week;
  final TrainingSessionCard? current;
  final List<TrainingSessionCard> upcoming;
  final List<TrainingSessionCard> recent;
  final bool streakAtRisk;
  final String message;

  const TrainingStreak({
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.totalCompleted = 0,
    this.totalMinutes = 0,
    this.totalThrows = 0,
    this.xp = 0,
    this.level = 1,
    this.levelXp = 0,
    this.levelGoal = 500,
    this.weekScheduled = 0,
    this.weekCompleted = 0,
    this.week = const [],
    this.current,
    this.upcoming = const [],
    this.recent = const [],
    this.streakAtRisk = false,
    this.message = '',
  });

  factory TrainingStreak.fromJson(Map<String, dynamic> j) => TrainingStreak(
        currentStreak: _i(j['currentStreak']),
        bestStreak: _i(j['bestStreak']),
        totalCompleted: _i(j['totalCompleted']),
        totalMinutes: _i(j['totalMinutes']),
        totalThrows: _i(j['totalThrows']),
        xp: _i(j['xp']),
        level: _i(j['level']) == 0 ? 1 : _i(j['level']),
        levelXp: _i(j['levelXp']),
        levelGoal: _i(j['levelGoal']) == 0 ? 500 : _i(j['levelGoal']),
        weekScheduled: _i(j['weekScheduled']),
        weekCompleted: _i(j['weekCompleted']),
        week: _list(j['week']).map((d) => StreakDay(_date(d['date']), _s(d['state']), d['isToday'] == true)).toList(),
        current: j['current'] is Map<String, dynamic> ? TrainingSessionCard.fromJson(j['current'] as Map<String, dynamic>) : null,
        upcoming: _list(j['upcoming']).map(TrainingSessionCard.fromJson).toList(),
        recent: _list(j['recent']).map(TrainingSessionCard.fromJson).toList(),
        streakAtRisk: j['streakAtRisk'] == true,
        message: _s(j['message']),
      );
}

class TrainingSection {
  final String id;
  final String name;
  final int throws;
  final bool ownDiagonal;
  final String? observation;

  /// Montaje en la cancha (modalidad, cajón, color, distancia, manos).
  final SectionSetup setup;

  /// pendiente | terminada | no_realizada
  String status;

  /// Parte (componente) a la que pertenece: Propulsión, SAREMAS+…
  final String partName;

  TrainingSection({
    required this.id,
    required this.name,
    required this.throws,
    required this.ownDiagonal,
    required this.observation,
    required this.status,
    required this.partName,
    this.setup = SectionSetup.empty,
  });

  bool get isPending => status == 'pendiente';
  bool get isDone => status == 'terminada';

  /// "Ap · Aproximación" → ("Ap", "Aproximación").
  (String?, String) get codeAndName {
    final i = name.indexOf(' · ');
    return i > 0 ? (name.substring(0, i), name.substring(i + 3)) : (null, name);
  }
}

class TrainingPlayer {
  final String id;
  final DateTime? date;
  final String dayOfWeek;
  final String macrocycleName;
  final int microcycleNumber;
  final String microcycleType;
  final String status;
  final int plannedDuration;
  final int elapsedSeconds;
  final int totalThrows;
  final List<String> partNames;
  final List<TrainingSection> sections;

  const TrainingPlayer({
    required this.id,
    this.date,
    this.dayOfWeek = '',
    this.macrocycleName = '',
    this.microcycleNumber = 0,
    this.microcycleType = '',
    this.status = '',
    this.plannedDuration = 0,
    this.elapsedSeconds = 0,
    this.totalThrows = 0,
    this.partNames = const [],
    this.sections = const [],
  });

  bool get inProgress => _norm(status) == 'en_proceso';
  bool get isDone => _norm(status) == 'terminada' || _norm(status) == 'finalizada';
  bool get isScheduled => _norm(status) == 'programada' || _norm(status).isEmpty;

  factory TrainingPlayer.fromJson(Map<String, dynamic> j) {
    final parts = _list(j['parts']);
    return TrainingPlayer(
      id: _s(j['trainingSessionId']),
      date: _date(j['date']),
      dayOfWeek: _s(j['dayOfWeek']),
      macrocycleName: _s(j['macrocycleName']),
      microcycleNumber: _i(j['microcycleNumber']),
      microcycleType: _s(j['microcycleType']),
      status: _s(j['status']),
      plannedDuration: _i(j['plannedDuration']),
      elapsedSeconds: _i(j['elapsedSeconds']),
      totalThrows: _i(j['totalThrows']),
      partNames: parts.map((p) => _s(p['name'])).toList(),
      sections: [
        for (final p in parts)
          for (final s in _list(p['sections']))
            TrainingSection(
              id: _s(s['sessionSectionId']),
              name: _s(s['name']),
              throws: _i(s['throws']),
              ownDiagonal: s['ownDiagonal'] == true,
              observation: s['observation']?.toString(),
              setup: SectionSetup.fromJson(s),
              status: _s(s['status']).isEmpty ? 'pendiente' : _s(s['status']),
              partName: _s(p['name']),
            ),
      ],
    );
  }
}

class TrainingFinishResult {
  final int durationSeconds;
  final int sectionsDone;
  final int sectionsSkipped;
  final int throwsDone;
  final int throwsPlanned;
  final int xpEarned;
  final TrainingStreak streak;

  const TrainingFinishResult({
    this.durationSeconds = 0,
    this.sectionsDone = 0,
    this.sectionsSkipped = 0,
    this.throwsDone = 0,
    this.throwsPlanned = 0,
    this.xpEarned = 0,
    this.streak = const TrainingStreak(),
  });

  factory TrainingFinishResult.fromJson(Map<String, dynamic> j) => TrainingFinishResult(
        durationSeconds: _i(j['durationSeconds']),
        sectionsDone: _i(j['sectionsDone']),
        sectionsSkipped: _i(j['sectionsSkipped']),
        throwsDone: _i(j['throwsDone']),
        throwsPlanned: _i(j['throwsPlanned']),
        xpEarned: _i(j['xpEarned']),
        streak: j['streak'] is Map<String, dynamic>
            ? TrainingStreak.fromJson(j['streak'] as Map<String, dynamic>)
            : const TrainingStreak(),
      );
}

/// "1:05:09" o "05:09".
String formatElapsed(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Modo entrenamiento del atleta (`/api/v1/me/training`): racha, XP y la
/// sesión en formato de tarjetas.
library;

import 'package:get/get.dart';
import 'section_setup.dart';
import '../../core/i18n/server_texts.dart';

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

String _norm(String s) => s.trim().toLowerCase();
int? _iN(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double? _dN(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

/// Reglas del equipo para la sesión: ubicación, fotos de evidencia y ritmo (VPM).
class TrainingRules {
  final bool requireLocation;
  final String? venueName;
  final int venueRadiusMeters;
  final bool requirePhotos;
  final int minPhotos;
  final bool enforcePace;

  /// Segundos por bola del atleta (prueba de 10 bolas). Null si no tiene.
  final double? secondsPerBall;

  const TrainingRules({
    this.requireLocation = false,
    this.venueName,
    this.venueRadiusMeters = 150,
    this.requirePhotos = false,
    this.minPhotos = 0,
    this.enforcePace = false,
    this.secondsPerBall,
  });

  factory TrainingRules.fromJson(Map<String, dynamic> j) => TrainingRules(
        requireLocation: j['requireLocation'] == true,
        venueName: j['venueName']?.toString(),
        venueRadiusMeters: _iN(j['venueRadiusMeters']) ?? 150,
        requirePhotos: j['requirePhotos'] == true,
        minPhotos: _i(j['minPhotos']),
        enforcePace: j['enforcePace'] == true,
        secondsPerBall: _dN(j['secondsPerBall']),
      );
}

class TrainingPhoto {
  final int slot;
  final String url;
  const TrainingPhoto({required this.slot, required this.url});
  factory TrainingPhoto.fromJson(Map<String, dynamic> j) => TrainingPhoto(slot: _i(j['slot']), url: _s(j['url']));
}

/// Retroalimentación del atleta al terminar la sesión.
class TrainingFeedback {
  final int? rpe;
  final int? satisfaction;
  final String? comment;
  final DateTime? at;
  const TrainingFeedback({this.rpe, this.satisfaction, this.comment, this.at});
  factory TrainingFeedback.fromJson(Map<String, dynamic> j) => TrainingFeedback(
        rpe: _iN(j['rpe']),
        satisfaction: _iN(j['satisfaction']),
        comment: j['comment']?.toString(),
        at: _date(j['at']),
      );
}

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

  /// Hora programada ("HH:mm") y posición entre las sesiones de ese día.
  final String? scheduledTime;
  final int dayIndex;
  final int dayCount;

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
    this.scheduledTime,
    this.dayIndex = 1,
    this.dayCount = 1,
  });

  bool get inProgress => _norm(status) == 'en_proceso';
  bool get isDone => _norm(status) == 'terminada' || _norm(status) == 'finalizada';

  /// "Sesión 2 de 2 · 16:00" (vacío si es la única del día y no tiene hora).
  String get dayLabel => sessionDayLabel(dayIndex, dayCount, scheduledTime);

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
        scheduledTime: (j['scheduledTime']?.toString() ?? '').isEmpty ? null : j['scheduledTime'].toString(),
        dayIndex: _i(j['dayIndex']) == 0 ? 1 : _i(j['dayIndex']),
        dayCount: _i(j['dayCount']) == 0 ? 1 : _i(j['dayCount']),
      );
}

/// "Sesión 2 de 2 · 16:00", "16:00" o "" según haya varias sesiones el mismo día y hora programada.
String sessionDayLabel(int index, int count, String? time) {
  final parts = [
    if (count > 1) 'athleteTraining.sesion'.trParams({'a': '$index', 'b': '$count'}),
    if ((time ?? '').isNotEmpty) time!,
  ];
  return parts.join(' · ');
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

  /// Todas las sesiones de hoy, en orden (puede haber varias).
  final List<TrainingSessionCard> today;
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
    this.today = const [],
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
        today: _list(j['today']).map(TrainingSessionCard.fromJson).toList(),
        streakAtRisk: j['streakAtRisk'] == true,
        message: textoServidor(_s(j['message'])),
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

  /// Id del bloque (parte de la sesión) al que pertenece.
  final String partId;

  /// Aciertos de la tanda (null si no se registraron).
  int? hits;

  /// Tiempo de ejecución registrado por el servidor (segundos).
  int? durationSeconds;

  /// Tiempo mínimo de la tanda según el tiempo por bola del atleta (0 = sin límite).
  final int minSeconds;

  /// Bloque teórico: parte de la sesión con el cuestionario (null = tanda práctica).
  final String? quizPartId;
  final String? quizTitle;

  /// null = sin responder; submitted | pending_review | graded.
  String? quizStatus;
  double? quizPercent;

  bool get isQuiz => quizPartId != null;
  bool get quizAnswered => quizStatus != null;

  /// Tanda dentro del ejercicio ("Tanda 3 de 5"); null en sesiones anteriores
  /// a las tandas, donde el ejercicio es una sola tanda.
  final String? setGroupId;
  final int? setIndex;
  final int? setCount;

  /// El ejercicio está dividido en varias tandas.
  bool get hasSets => (setCount ?? 1) > 1 && setIndex != null;

  /// "Tanda 3 de 5" (vacío si el ejercicio no está dividido).
  String get setLabel => hasSets ? 'athleteTraining.tanda'.trParams({'a': '$setIndex', 'b': '$setCount'}) : '';

  /// Meta: "volumen" (aciertos mínimos por tanda) o "aciertos" (lanza hasta
  /// lograr [targetHits], con tope [plannedThrows]).
  final String? goalMode;
  final int? minHits;
  final int? targetHits;
  final int? plannedThrows;

  /// Lanzamientos que usó en el modo "solo aciertos".
  int? throwsUsed;

  bool get isOpenGoal => goalMode == 'aciertos' && (targetHits ?? 0) > 0;
  bool get hasMinHits => !isOpenGoal && (minHits ?? 0) > 0;

  /// Tope de lanzamientos del modo "solo aciertos".
  int get cap => plannedThrows ?? throws;

  TrainingSection({
    required this.id,
    required this.name,
    required this.throws,
    required this.ownDiagonal,
    required this.observation,
    required this.status,
    required this.partName,
    this.partId = '',
    this.setup = SectionSetup.empty,
    this.hits,
    this.durationSeconds,
    this.minSeconds = 0,
    this.quizPartId,
    this.quizTitle,
    this.quizStatus,
    this.quizPercent,
    this.setGroupId,
    this.setIndex,
    this.setCount,
    this.goalMode,
    this.minHits,
    this.targetHits,
    this.plannedThrows,
    this.playJson,
  });

  /// Jugada del entrenador para la animación (JSON); null = la genérica.
  final String? playJson;

  bool get isPending => status == 'pendiente';
  bool get isDone => status == 'terminada';

  /// "Ap · Aproximación" → ("Ap", "Aproximación").
  (String?, String) get codeAndName {
    final i = name.indexOf(' · ');
    return i > 0 ? (name.substring(0, i), name.substring(i + 3)) : (null, name);
  }
}

/// Bloque de la sesión (Propulsión, SAREMAS+…) con el RPE y la foto que el
/// atleta registra al terminarlo.
class TrainingBlock {
  final String id;
  final String name;

  /// RPE (0-10) al terminar el bloque.
  int? rpe;

  /// Foto de evidencia del bloque.
  String? photoUrl;

  /// Cómo le salió el bloque según el atleta (1 mal - 5 excelente).
  int? score;

  TrainingBlock({required this.id, required this.name, this.rpe, this.photoUrl, this.score});

  factory TrainingBlock.fromJson(Map<String, dynamic> j) => TrainingBlock(
        id: _s(j['sessionPartId']),
        name: _s(j['name']),
        rpe: _iN(j['rpe']),
        photoUrl: (j['photoUrl']?.toString() ?? '').isEmpty ? null : j['photoUrl'].toString(),
        score: _iN(j['score']),
      );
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

  /// Tiempo de ejecución de cada bloque (segundos), por nombre del bloque.
  final Map<String, int> partDurations;

  /// Solo se puede iniciar la sesión del día en curso.
  final bool isToday;

  /// Segundos desde la última tanda registrada (o el inicio de la sesión).
  final int sinceLastMarkSeconds;
  final TrainingRules rules;
  final List<TrainingPhoto> photos;
  final TrainingFeedback? feedback;

  /// Bloques con su RPE y foto al terminar.
  final List<TrainingBlock> blocks;

  /// Fatiga percibida (RPE 0-10) que reportó al iniciar.
  final int? startFatigueRpe;

  /// Hora programada y posición entre las sesiones del día.
  final String? scheduledTime;
  final int dayIndex;
  final int dayCount;

  String get dayLabel => sessionDayLabel(dayIndex, dayCount, scheduledTime);

  /// Bienestar al iniciar (1-5).
  final int? startWellbeing;

  /// En pausa: el cronómetro no corre. Segundos en pausa acumulados.
  final bool isPaused;
  final int pausedSeconds;

  /// Bloque que se viene quedando atrás en la semana (va primero por defecto).
  final LaggingBlock? lagging;

  /// Pedir también fatiga y bienestar del auxiliar (equipos con BC3).
  final bool askAssistant;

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
    this.partDurations = const {},
    this.isToday = true,
    this.sinceLastMarkSeconds = 0,
    this.rules = const TrainingRules(),
    this.photos = const [],
    this.feedback,
    this.blocks = const [],
    this.startFatigueRpe,
    this.scheduledTime,
    this.dayIndex = 1,
    this.dayCount = 1,
    this.startWellbeing,
    this.isPaused = false,
    this.pausedSeconds = 0,
    this.lagging,
    this.askAssistant = false,
  });

  TrainingBlock? blockById(String id) => blocks.where((b) => b.id == id).firstOrNull;

  int get hits => sections.where((s) => s.isDone && s.hits != null).fold(0, (a, s) => a + s.hits!);
  int get hitsThrows => sections.where((s) => s.isDone && s.hits != null).fold(0, (a, s) => a + s.throws);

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
      partDurations: {for (final p in parts) _s(p['name']): _i(p['durationSeconds'])},
      isToday: j['isToday'] != false,
      scheduledTime: (j['scheduledTime']?.toString() ?? '').isEmpty ? null : j['scheduledTime'].toString(),
      dayIndex: _i(j['dayIndex']) == 0 ? 1 : _i(j['dayIndex']),
      dayCount: _i(j['dayCount']) == 0 ? 1 : _i(j['dayCount']),
      sinceLastMarkSeconds: _i(j['sinceLastMarkSeconds']),
      rules: j['rules'] is Map<String, dynamic> ? TrainingRules.fromJson(j['rules'] as Map<String, dynamic>) : const TrainingRules(),
      photos: _list(j['photos']).map(TrainingPhoto.fromJson).toList(),
      feedback: j['feedback'] is Map<String, dynamic> ? TrainingFeedback.fromJson(j['feedback'] as Map<String, dynamic>) : null,
      blocks: parts.map(TrainingBlock.fromJson).toList(),
      startFatigueRpe: _iN(j['startFatigueRpe']),
      startWellbeing: _iN(j['startWellbeing']),
      isPaused: j['isPaused'] == true,
      pausedSeconds: _i(j['pausedSeconds']),
      lagging: j['lagging'] is Map<String, dynamic> ? LaggingBlock.fromJson(j['lagging'] as Map<String, dynamic>) : null,
      askAssistant: j['askAssistant'] == true,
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
              partId: _s(p['sessionPartId']),
              hits: _iN(s['hits']),
              durationSeconds: _iN(s['durationSeconds']),
              minSeconds: _i(s['minSeconds']),
              quizPartId: s['quizPartId']?.toString(),
              quizTitle: s['quizTitle']?.toString(),
              quizStatus: s['quizStatus']?.toString(),
              quizPercent: _dN(s['quizPercent']),
              setGroupId: s['setGroupId']?.toString(),
              setIndex: _iN(s['setIndex']),
              setCount: _iN(s['setCount']),
              goalMode: s['goalMode']?.toString().toLowerCase(),
              minHits: _iN(s['minHits']),
              targetHits: _iN(s['targetHits']),
              plannedThrows: _iN(s['plannedThrows']),
              playJson: s['playJson']?.toString(),
            ),
      ],
    );
  }
}

/// Bloque que se viene quedando atrás en la semana.
class LaggingBlock {
  final String partId;
  final String name;
  final double weekPercent;
  final int incompleteSessions;

  const LaggingBlock({required this.partId, required this.name, this.weekPercent = 0, this.incompleteSessions = 0});

  factory LaggingBlock.fromJson(Map<String, dynamic> j) => LaggingBlock(
        partId: _s(j['sessionPartId']),
        name: _s(j['name']),
        weekPercent: _dN(j['weekPercent']) ?? 0,
        incompleteSessions: _i(j['incompleteSessions']),
      );
}

/// Planificado vs. ejecutado de un bloque.
class TrainingBlockResult {
  final String name;
  final int throwsPlanned;
  final int throwsDone;
  final int hits;
  final int hitsThrows;
  final int goalSets;
  final int goalSetsMet;

  const TrainingBlockResult({
    required this.name,
    this.throwsPlanned = 0,
    this.throwsDone = 0,
    this.hits = 0,
    this.hitsThrows = 0,
    this.goalSets = 0,
    this.goalSetsMet = 0,
  });

  double get donePercent => throwsPlanned == 0 ? 0 : throwsDone * 100 / throwsPlanned;
  int? get effectiveness => hitsThrows == 0 ? null : (hits * 100 / hitsThrows).round();

  factory TrainingBlockResult.fromJson(Map<String, dynamic> j) => TrainingBlockResult(
        name: _s(j['name']),
        throwsPlanned: _i(j['throwsPlanned']),
        throwsDone: _i(j['throwsDone']),
        hits: _i(j['hits']),
        hitsThrows: _i(j['hitsThrows']),
        goalSets: _i(j['goalSets']),
        goalSetsMet: _i(j['goalSetsMet']),
      );
}

class TrainingFinishResult {
  final int durationSeconds;
  final int sectionsDone;
  final int sectionsSkipped;
  final int throwsDone;
  final int throwsPlanned;
  final int xpEarned;
  final TrainingStreak streak;
  final int hits;
  final int hitsThrows;
  final double? effectiveness;
  final int pausedSeconds;
  final List<TrainingBlockResult> blocks;

  const TrainingFinishResult({
    this.durationSeconds = 0,
    this.sectionsDone = 0,
    this.sectionsSkipped = 0,
    this.throwsDone = 0,
    this.throwsPlanned = 0,
    this.xpEarned = 0,
    this.streak = const TrainingStreak(),
    this.hits = 0,
    this.hitsThrows = 0,
    this.effectiveness,
    this.pausedSeconds = 0,
    this.blocks = const [],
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
        hits: _i(j['hits']),
        hitsThrows: _i(j['hitsThrows']),
        effectiveness: _dN(j['effectiveness']),
        pausedSeconds: _i(j['pausedSeconds']),
        blocks: _list(j['blocks']).map(TrainingBlockResult.fromJson).toList(),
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

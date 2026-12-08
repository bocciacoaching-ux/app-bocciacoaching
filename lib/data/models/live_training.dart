/// Seguimiento en vivo de los entrenamientos (entrenador): `/api/v1/coach/live-trainings`.
library;

int? _iN(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
int _i(Object? v) => _iN(v) ?? 0;
double? _dN(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String _s(Object? v) => v?.toString() ?? '';
String? _sN(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

DateTime? _dt(Object? v) {
  final s = _sN(v);
  return s == null ? null : DateTime.tryParse(s);
}

/// Estado de la sesión en el tablero.
enum LiveState {
  inProgress,
  scheduled,
  finished;

  static LiveState parse(String? v) => switch ((v ?? '').toLowerCase()) {
        'en_proceso' => LiveState.inProgress,
        'finalizada' => LiveState.finished,
        _ => LiveState.scheduled,
      };

  String get label => switch (this) {
        LiveState.inProgress => 'Entrenando',
        LiveState.scheduled => 'Sin iniciar',
        LiveState.finished => 'Terminó',
      };
}

/// Tarjeta del tablero "En vivo".
class LiveTrainingSummary {
  final String id;
  final String athleteId;
  final String athleteName;
  final String? athleteImage;
  final String teamId;
  final String? teamName;
  final String dayOfWeek;
  final DateTime? date;
  /// Hora programada y posición entre las sesiones del atleta hoy.
  final String? scheduledTime;
  final int dayIndex;
  final int dayCount;
  final LiveState state;
  final int plannedMinutes;
  final DateTime? startTime;
  final DateTime? endTime;
  final int elapsedSeconds;
  final DateTime? lastActivityAt;
  final DateTime? serverTime;
  final bool idle;
  final int? startFatigueRpe;
  /// Intensidad que esperaba el entrenador (RPE 0-10) y RPE final del atleta.
  final int? plannedRpe;
  final int? sessionRpe;
  final int sectionsTotal;
  final int sectionsDone;
  final int sectionsSkipped;
  final int throwsPlanned;
  final int throwsDone;
  final int hits;
  final int hitsThrows;
  final double? effectiveness;
  /// Aciertos que contó el entrenador y lanzamientos de esas tandas.
  final int coachHits;
  final int coachHitsThrows;
  /// La inició el entrenador desde su dispositivo.
  final bool startedByCoach;
  final int partsTotal;
  final int partsDone;
  final int partsRated;
  final String? currentPart;
  final String? currentSection;
  final int? lastPartRpe;

  /// Momento local en que llegó la respuesta (para seguir contando el tiempo).
  final DateTime receivedAt;

  LiveTrainingSummary.fromJson(Map<String, dynamic> j)
      : id = _s(j['trainingSessionId']),
        athleteId = _s(j['athleteId']),
        athleteName = _s(j['athleteName']),
        athleteImage = _sN(j['athleteImage']),
        teamId = _s(j['teamId']),
        teamName = _sN(j['teamName']),
        dayOfWeek = _s(j['dayOfWeek']),
        date = _dt(j['date']),
        scheduledTime = _sN(j['scheduledTime']),
        dayIndex = _i(j['dayIndex']) == 0 ? 1 : _i(j['dayIndex']),
        dayCount = _i(j['dayCount']) == 0 ? 1 : _i(j['dayCount']),
        state = LiveState.parse(_sN(j['state'])),
        plannedMinutes = _i(j['plannedMinutes']),
        startTime = _dt(j['startTime']),
        endTime = _dt(j['endTime']),
        elapsedSeconds = _i(j['elapsedSeconds']),
        lastActivityAt = _dt(j['lastActivityAt']),
        serverTime = _dt(j['serverTime']),
        idle = j['idle'] == true,
        startFatigueRpe = _iN(j['startFatigueRpe']),
        plannedRpe = _iN(j['plannedRpe']),
        sessionRpe = _iN(j['sessionRpe']),
        sectionsTotal = _i(j['sectionsTotal']),
        sectionsDone = _i(j['sectionsDone']),
        sectionsSkipped = _i(j['sectionsSkipped']),
        throwsPlanned = _i(j['throwsPlanned']),
        throwsDone = _i(j['throwsDone']),
        hits = _i(j['hits']),
        hitsThrows = _i(j['hitsThrows']),
        effectiveness = _dN(j['effectiveness']),
        coachHits = _i(j['coachHits']),
        coachHitsThrows = _i(j['coachHitsThrows']),
        startedByCoach = j['startedByCoach'] == true,
        partsTotal = _i(j['partsTotal']),
        partsDone = _i(j['partsDone']),
        partsRated = _i(j['partsRated']),
        currentPart = _sN(j['currentPart']),
        currentSection = _sN(j['currentSection']),
        lastPartRpe = _iN(j['lastPartRpe']),
        receivedAt = DateTime.now();

  bool get live => state == LiveState.inProgress;

  /// Tandas registradas (hechas + no hechas) sobre el total.
  double get progress => sectionsTotal == 0 ? 0 : ((sectionsDone + sectionsSkipped) / sectionsTotal).clamp(0.0, 1.0);

  /// Segundos transcurridos ahora mismo (sigue contando entre consultas).
  int elapsedNow([DateTime? now]) =>
      live ? elapsedSeconds + (now ?? DateTime.now()).difference(receivedAt).inSeconds : elapsedSeconds;

  /// Minutos desde la última marca (según el reloj del servidor).
  int? minutesSinceActivity([DateTime? now]) {
    if (lastActivityAt == null || serverTime == null) return null;
    final delta = (now ?? DateTime.now()).difference(receivedAt);
    return serverTime!.add(delta).difference(lastActivityAt!).inMinutes;
  }
}

class LiveSection {
  final String id;
  final String name;
  final int throws;
  final String status; // pendiente | terminada | no_realizada
  final int? hits;
  final int? coachHits;
  final int seconds;
  final bool current;

  LiveSection.fromJson(Map<String, dynamic> j)
      : id = _s(j['sessionSectionId']),
        name = _s(j['name']),
        throws = _i(j['throws']),
        status = _s(j['status']).isEmpty ? 'pendiente' : _s(j['status']),
        hits = _iN(j['hits']),
        coachHits = _iN(j['coachHits']),
        seconds = _i(j['seconds']),
        current = j['current'] == true;

  bool get done => status == 'terminada';
  bool get skipped => status == 'no_realizada';
  bool get pending => !done && !skipped;
}

class LivePart {
  final String id;
  final String name;
  final int order;
  final bool isTheory;
  final String state; // pendiente | en_curso | terminado
  final int durationSeconds;
  final int throwsPlanned;
  final int throwsDone;
  final int hits;
  final int hitsThrows;
  final int coachHits;
  final int coachHitsThrows;
  final List<LiveSection> sections;
  final int? athleteRpe;
  final int? athleteScore;
  final String? photoUrl;
  final int? coachRpe;
  final int? coachScore;
  final String? coachNote;
  final DateTime? coachRatedAt;

  LivePart.fromJson(Map<String, dynamic> j)
      : id = _s(j['sessionPartId']),
        name = _s(j['name']),
        order = _i(j['order']),
        isTheory = j['isTheory'] == true,
        state = _s(j['state']).isEmpty ? 'pendiente' : _s(j['state']),
        durationSeconds = _i(j['durationSeconds']),
        throwsPlanned = _i(j['throwsPlanned']),
        throwsDone = _i(j['throwsDone']),
        hits = _i(j['hits']),
        hitsThrows = _i(j['hitsThrows']),
        coachHits = _i(j['coachHits']),
        coachHitsThrows = _i(j['coachHitsThrows']),
        sections = (j['sections'] is List ? j['sections'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(LiveSection.fromJson)
            .toList(),
        athleteRpe = _iN(j['athleteRpe']),
        athleteScore = _iN(j['athleteScore']),
        photoUrl = _sN(j['photoUrl']),
        coachRpe = _iN(j['coachRpe']),
        coachScore = _iN(j['coachScore']),
        coachNote = _sN(j['coachNote']),
        coachRatedAt = _dt(j['coachRatedAt']);

  bool get finished => state == 'terminado';
  bool get running => state == 'en_curso';
  bool get coachRated => coachRpe != null || coachScore != null;
  bool get athleteReported => athleteRpe != null || athleteScore != null;
  int get registered => sections.where((s) => !s.pending).length;
}

class LiveTraining {
  final LiveTrainingSummary summary;
  final String? macrocycleName;
  final int microcycleNumber;
  final List<LivePart> parts;
  final int photosCount;
  final int? athleteRpe;
  final int? athleteSatisfaction;
  final String? athleteFeedback;

  LiveTraining.fromJson(Map<String, dynamic> j)
      : summary = LiveTrainingSummary.fromJson(j),
        macrocycleName = _sN(j['macrocycleName']),
        microcycleNumber = _i(j['microcycleNumber']),
        parts = (j['parts'] is List ? j['parts'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(LivePart.fromJson)
            .toList(),
        photosCount = _i(j['photosCount']),
        athleteRpe = _iN(j['athleteRpe']),
        athleteSatisfaction = _iN(j['athleteSatisfaction']),
        athleteFeedback = _sN(j['athleteFeedback']);
}

// ── Comparación atleta vs. entrenador ───────────────────────────────

class RatingAgreement {
  final double? athleteRpe;
  final double? coachRpe;
  final double? rpeGap;
  final double? rpeAgreement;
  final double? athleteScore;
  final double? coachScore;
  final double? scoreGap;
  final double? scoreAgreement;
  final int rpePairs;
  final int scorePairs;

  RatingAgreement.fromJson(Map<String, dynamic>? j)
      : athleteRpe = _dN(j?['athleteRpe']),
        coachRpe = _dN(j?['coachRpe']),
        rpeGap = _dN(j?['rpeGap']),
        rpeAgreement = _dN(j?['rpeAgreement']),
        athleteScore = _dN(j?['athleteScore']),
        coachScore = _dN(j?['coachScore']),
        scoreGap = _dN(j?['scoreGap']),
        scoreAgreement = _dN(j?['scoreAgreement']),
        rpePairs = _i(j?['rpePairs']),
        scorePairs = _i(j?['scorePairs']);
}

class ComponentComparison {
  final String component;
  final int blocks;
  final RatingAgreement agreement;

  ComponentComparison.fromJson(Map<String, dynamic> j)
      : component = _s(j['component']),
        blocks = _i(j['blocks']),
        agreement = RatingAgreement.fromJson(j['agreement'] as Map<String, dynamic>?);
}

class PartComparison {
  final String id;
  final String name;
  final int? athleteRpe;
  final int? coachRpe;
  final int? athleteScore;
  final int? coachScore;
  final String? coachNote;

  PartComparison.fromJson(Map<String, dynamic> j)
      : id = _s(j['sessionPartId']),
        name = _s(j['name']),
        athleteRpe = _iN(j['athleteRpe']),
        coachRpe = _iN(j['coachRpe']),
        athleteScore = _iN(j['athleteScore']),
        coachScore = _iN(j['coachScore']),
        coachNote = _sN(j['coachNote']);
}

class SessionComparison {
  final String id;
  final DateTime? date;
  final List<PartComparison> parts;

  SessionComparison.fromJson(Map<String, dynamic> j)
      : id = _s(j['trainingSessionId']),
        date = _dt(j['date']),
        parts = (j['parts'] is List ? j['parts'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(PartComparison.fromJson)
            .toList();
}

class RatingComparison {
  final String athleteId;
  final String athleteName;
  final DateTime? from;
  final DateTime? to;
  final int sessions;
  final int pairs;
  final RatingAgreement overall;
  final List<ComponentComparison> components;
  final List<SessionComparison> sessionsDetail;

  RatingComparison.fromJson(Map<String, dynamic> j)
      : athleteId = _s(j['athleteId']),
        athleteName = _s(j['athleteName']),
        from = _dt(j['from']),
        to = _dt(j['to']),
        sessions = _i(j['sessions']),
        pairs = _i(j['pairs']),
        overall = RatingAgreement.fromJson(j['overall'] as Map<String, dynamic>?),
        components = (j['components'] is List ? j['components'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(ComponentComparison.fromJson)
            .toList(),
        sessionsDetail = (j['sessionsDetail'] is List ? j['sessionsDetail'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(SessionComparison.fromJson)
            .toList();
}

/// Textos de la calidad de ejecución (1-5).
const scoreLabels = ['Mal', 'Regular', 'Bien', 'Muy bien', 'Excelente'];
const scoreFaces = ['😣', '😕', '😐', '🙂', '🤩'];

String scoreLabel(int? v) => v == null || v < 1 || v > 5 ? '—' : scoreLabels[v - 1];

// ── Calibración de la intensidad (esperada por el entrenador vs. RPE del atleta) ──

/// Escala CR-10 de Borg (modificada por Foster) para el RPE de la sesión.
const rpeScale = [
  'Reposo',
  'Muy, muy fácil',
  'Fácil',
  'Moderado',
  'Algo duro',
  'Duro',
  'Duro +',
  'Muy duro',
  'Muy duro +',
  'Casi máximo',
  'Máximo',
];

String rpeName(int? v) => v == null || v < 0 || v > 10 ? '—' : rpeScale[v];

/// Zona de intensidad de un RPE: baja (0-3), media (4-6), alta (7-10).
String rpeZone(num v) => v <= 3 ? 'baja' : (v <= 6 ? 'media' : 'alta');

class IntensityZone {
  final String zone;
  final String label;
  final int sessions;
  final double? coachAvg;
  final double? athleteAvg;
  final double? gap;
  final double? harderPct;
  final double? easierPct;

  IntensityZone.fromJson(Map<String, dynamic> j)
      : zone = _s(j['zone']),
        label = _s(j['label']),
        sessions = _i(j['sessions']),
        coachAvg = _dN(j['coachAvg']),
        athleteAvg = _dN(j['athleteAvg']),
        gap = _dN(j['gap']),
        harderPct = _dN(j['harderPct']),
        easierPct = _dN(j['easierPct']);
}

class IntensityPoint {
  final String sessionId;
  final DateTime? date;
  final String athleteId;
  final String athleteName;
  final int planned;
  final int athlete;
  final double? blocksAvg;

  IntensityPoint.fromJson(Map<String, dynamic> j)
      : sessionId = _s(j['trainingSessionId']),
        date = _dt(j['date']),
        athleteId = _s(j['athleteId']),
        athleteName = _s(j['athleteName']),
        planned = _i(j['planned']),
        athlete = _i(j['athlete']),
        blocksAvg = _dN(j['blocksAvg']);

  int get gap => athlete - planned;
}

class AthleteCalibration {
  final String athleteId;
  final String name;
  final String? image;
  final int pairs;
  final double? bias;
  final double? mae;
  final double? agreement;
  final double? slope;
  final String pattern;

  AthleteCalibration.fromJson(Map<String, dynamic> j)
      : athleteId = _s(j['athleteId']),
        name = _s(j['name']),
        image = _sN(j['image']),
        pairs = _i(j['pairs']),
        bias = _dN(j['bias']),
        mae = _dN(j['mae']),
        agreement = _dN(j['agreement']),
        slope = _dN(j['slope']),
        pattern = _s(j['pattern']).isEmpty ? 'insuficiente' : _s(j['pattern']);
}

class IntensityCalibration {
  final String scope;
  final String name;
  final DateTime? from;
  final DateTime? to;
  final int pairs;
  final int missingPlanned;
  final double? meanPlanned;
  final double? meanAthlete;
  final double? bias;
  final double? mae;
  final double? agreement;
  final double? correlation;
  final double? slope;
  final double? intercept;
  final String pattern;
  final List<IntensityZone> zones;
  final List<IntensityPoint> points;
  final List<AthleteCalibration> athletes;

  /// RPE que probablemente reportará el atleta para cada intensidad esperada (índice 0-10).
  final Map<int, double> expected;

  IntensityCalibration.fromJson(Map<String, dynamic> j)
      : scope = _s(j['scope']),
        name = _s(j['name']),
        from = _dt(j['from']),
        to = _dt(j['to']),
        pairs = _i(j['pairs']),
        missingPlanned = _i(j['missingPlanned']),
        meanPlanned = _dN(j['meanPlanned']),
        meanAthlete = _dN(j['meanAthlete']),
        bias = _dN(j['bias']),
        mae = _dN(j['mae']),
        agreement = _dN(j['agreement']),
        correlation = _dN(j['correlation']),
        slope = _dN(j['slope']),
        intercept = _dN(j['intercept']),
        pattern = _s(j['pattern']).isEmpty ? 'insuficiente' : _s(j['pattern']),
        zones = (j['zones'] is List ? j['zones'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(IntensityZone.fromJson)
            .toList(),
        points = (j['points'] is List ? j['points'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(IntensityPoint.fromJson)
            .toList(),
        athletes = (j['athletes'] is List ? j['athletes'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(AthleteCalibration.fromJson)
            .toList(),
        expected = {
          for (final e in (j['expected'] is List ? j['expected'] as List : const []).whereType<Map<String, dynamic>>())
            _i(e['planned']): _dN(e['athlete']) ?? 0,
        };

  bool get enough => pairs >= 5;

  /// RPE que probablemente reportará el atleta si se espera [planned].
  double? expectedFor(int planned) => expected[planned];
}

/// Título y explicación de cada patrón de calibración.
(String, String) calibrationPattern(String pattern, {bool team = false}) {
  final who = team ? 'los atletas' : 'el atleta';
  final whoCap = team ? 'Los atletas' : 'El atleta';
  final feel = team ? 'sienten' : 'siente';
  final perceive = team ? 'perciben' : 'percibe';
  return switch (pattern) {
    'calibrado' => ('Bien calibrado', 'Lo que esperas de la sesión coincide con lo que $perceive $who.'),
    'compresion' => (
        'Percepción hacia la media',
        'Cuando esperas una sesión suave, $who la $feel más dura; cuando esperas una dura, la $feel más suave. '
            'Ajusta: las sesiones "bajas" quizá no lo son tanto y las "altas" pueden necesitar más estímulo.',
      ),
    'subestima' => ('Subestimas la carga', '$whoCap $feel las sesiones más duras de lo que esperas. Revisa el volumen y la recuperación.'),
    'sobreestima' => ('Sobreestimas la carga', '$whoCap $feel las sesiones más suaves de lo que esperas. Puede haber margen para exigir más.'),
    'variable' => ('Sin un patrón claro', 'Las diferencias cambian de una sesión a otra. Conversa con $who sobre cómo $perceive la carga.'),
    _ => ('Faltan datos', 'Se necesitan al menos 5 sesiones con la intensidad esperada y el RPE de $who.'),
  };
}

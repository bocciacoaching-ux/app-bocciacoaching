// Modelos del cuestionario diario de bienestar (escala McLean 2010).
//
// Todos son inmutables y tienen fromJson/toJson. Los textos del
// cuestionario (dimensiones, preguntas y opciones) llegan del backend.

// ─────────────────────────────────────────────────────────────────────────────
// Fechas
// ─────────────────────────────────────────────────────────────────────────────

/// Utilidades para fechas de "dia local" (sin zona horaria).
abstract final class WellnessDates {
  /// `assessmentDate` llega como `2026-11-18T00:00:00`: es un dia LOCAL sin
  /// zona. Se toma solo anio/mes/dia, sin convertir zonas horarias.
  static DateTime? parseLocalDay(Object? value) {
    if (value == null) return null;
    final text = value.toString();
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (match == null) return null;
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  /// Instante en UTC (`createdAt`, `updatedAt`).
  static DateTime? parseUtc(Object? value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return null;
    return parsed.isUtc
        ? parsed
        : DateTime.utc(parsed.year, parsed.month, parsed.day, parsed.hour,
            parsed.minute, parsed.second, parsed.millisecond);
  }

  /// `yyyy-MM-dd` del dia indicado.
  static String formatDay(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static DateTime dayOf(DateTime moment) =>
      DateTime(moment.year, moment.month, moment.day);

  static bool isSameDay(DateTime? a, DateTime? b) =>
      a != null &&
      b != null &&
      a.year == b.year &&
      a.month == b.month &&
      a.day == b.day;
}

int _int(Object? v, [int fallback = 0]) =>
    v is num ? v.toInt() : int.tryParse('$v') ?? fallback;

double _double(Object? v, [double fallback = 0]) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? fallback;

String? _str(Object? v) => v?.toString();

List<String> _strings(Object? v) =>
    v is List ? v.map((e) => e.toString()).toList() : const [];

List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) parse) =>
    v is List
        ? v.whereType<Map>().map((e) => parse(Map<String, dynamic>.from(e))).toList()
        : const [];

/// `MusclePain` / `musclePain` / `muscle_pain` → `musclepain`.
String normalizeWellnessField(String field) =>
    field.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();

// ─────────────────────────────────────────────────────────────────────────────
// Semaforo
// ─────────────────────────────────────────────────────────────────────────────

/// Nivel de disponibilidad (lo calcula el backend).
enum ReadinessLevel {
  green,
  yellow,
  red,
  unknown;

  /// `null` o un valor desconocido → [unknown].
  static ReadinessLevel fromString(Object? value) =>
      switch (value?.toString().trim().toLowerCase()) {
        'green' => ReadinessLevel.green,
        'yellow' => ReadinessLevel.yellow,
        'red' => ReadinessLevel.red,
        _ => ReadinessLevel.unknown,
      };

  /// Valor que usa la API (`Green`, `Yellow`, `Red`); `null` si es unknown.
  String? toJson() => switch (this) {
        ReadinessLevel.green => 'Green',
        ReadinessLevel.yellow => 'Yellow',
        ReadinessLevel.red => 'Red',
        ReadinessLevel.unknown => null,
      };
}

// ─────────────────────────────────────────────────────────────────────────────
// Cuestionario
// ─────────────────────────────────────────────────────────────────────────────

class WellnessQuestion {
  /// Clave del campo en la API (`fatigue`, `sleep`, `musclePain`...).
  final String field;
  final String dimension;
  final String question;

  /// `options[0]` = valor 1 ... `options[4]` = valor 5.
  final List<String> options;

  const WellnessQuestion({
    required this.field,
    required this.dimension,
    required this.question,
    required this.options,
  });

  factory WellnessQuestion.fromJson(Map<String, dynamic> json) =>
      WellnessQuestion(
        field: _str(json['field']) ?? '',
        dimension: _str(json['dimension']) ?? '',
        question: _str(json['question']) ?? '',
        options: _strings(json['options']),
      );

  Map<String, dynamic> toJson() => {
        'field': field,
        'dimension': dimension,
        'question': question,
        'options': options,
      };

  /// Etiqueta de la opcion elegida para [value] (1..n), o `null`.
  String? labelFor(int value) =>
      value >= 1 && value <= options.length ? options[value - 1] : null;

  bool matches(String otherField) =>
      normalizeWellnessField(field) == normalizeWellnessField(otherField);
}

class WellnessQuestionnaire {
  final int scaleVersion;
  final String name;
  final String? source;
  final int minScore;
  final int maxScore;
  final List<WellnessQuestion> items;

  const WellnessQuestionnaire({
    required this.scaleVersion,
    required this.name,
    this.source,
    required this.minScore,
    required this.maxScore,
    required this.items,
  });

  factory WellnessQuestionnaire.fromJson(Map<String, dynamic> json) =>
      WellnessQuestionnaire(
        scaleVersion: _int(json['scaleVersion'], 1),
        name: _str(json['name']) ?? '',
        source: _str(json['source']),
        minScore: _int(json['minScore'], 1),
        maxScore: _int(json['maxScore'], 5),
        items: _list(json['items'], WellnessQuestion.fromJson),
      );

  Map<String, dynamic> toJson() => {
        'scaleVersion': scaleVersion,
        'name': name,
        'source': source,
        'minScore': minScore,
        'maxScore': maxScore,
        'items': items.map((e) => e.toJson()).toList(),
      };

  /// Puntaje maximo del total (p. ej. 5 items x 5 = 25).
  int get maxTotal => maxScore * items.length;

  /// Pregunta que corresponde a [field] (`MusclePain` ↔ `musclePain`).
  WellnessQuestion? questionFor(String field) {
    for (final q in items) {
      if (q.matches(field)) return q;
    }
    return null;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Resultado y retroalimentacion
// ─────────────────────────────────────────────────────────────────────────────

class WellnessItemAlert {
  /// Item en PascalCase (`MusclePain`).
  final String item;
  final int score;
  final String message;

  const WellnessItemAlert({
    required this.item,
    required this.score,
    required this.message,
  });

  factory WellnessItemAlert.fromJson(Map<String, dynamic> json) =>
      WellnessItemAlert(
        item: _str(json['item']) ?? '',
        score: _int(json['score']),
        message: _str(json['message']) ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'item': item, 'score': score, 'message': message};
}

class WellnessFeedback {
  final ReadinessLevel level;
  final String status;
  final String title;
  final String diagnosis;
  final List<String> trainingActions;
  final List<String> lifestyleActions;
  final List<WellnessItemAlert> itemAlerts;

  const WellnessFeedback({
    required this.level,
    required this.status,
    required this.title,
    required this.diagnosis,
    this.trainingActions = const [],
    this.lifestyleActions = const [],
    this.itemAlerts = const [],
  });

  factory WellnessFeedback.fromJson(Map<String, dynamic> json) =>
      WellnessFeedback(
        level: ReadinessLevel.fromString(json['level']),
        status: _str(json['status']) ?? '',
        title: _str(json['title']) ?? '',
        diagnosis: _str(json['diagnosis']) ?? '',
        trainingActions: _strings(json['trainingActions']),
        lifestyleActions: _strings(json['lifestyleActions']),
        itemAlerts: _list(json['itemAlerts'], WellnessItemAlert.fromJson),
      );

  Map<String, dynamic> toJson() => {
        'level': level.toJson(),
        'status': status,
        'title': title,
        'diagnosis': diagnosis,
        'trainingActions': trainingActions,
        'lifestyleActions': lifestyleActions,
        'itemAlerts': itemAlerts.map((e) => e.toJson()).toList(),
      };
}

/// Registro de bienestar (`WellnessAssessment`), igual en todos los
/// endpoints.
class WellnessAssessment {
  final String dailyWellnessId;
  final String athleteId;
  final String? athleteName;
  final String? teamId;

  /// Dia LOCAL del registro (sin hora ni zona).
  final DateTime? assessmentDate;
  final int scaleVersion;
  final int fatigue;
  final int sleep;
  final int musclePain;
  final int stress;
  final int mood;
  final int totalScore;
  final double averageScore;
  final ReadinessLevel readinessLevel;
  final bool vetoApplied;
  final String? observations;

  /// Instantes en UTC.
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final WellnessFeedback? feedback;

  /// Preguntas de seguimiento (ramificaciones). `null` si el registro no
  /// las tiene o el backend todavia no las devuelve.
  final WellnessFollowUp? followUp;

  const WellnessAssessment({
    required this.dailyWellnessId,
    required this.athleteId,
    this.athleteName,
    this.teamId,
    this.assessmentDate,
    required this.scaleVersion,
    required this.fatigue,
    required this.sleep,
    required this.musclePain,
    required this.stress,
    required this.mood,
    required this.totalScore,
    required this.averageScore,
    required this.readinessLevel,
    required this.vetoApplied,
    this.observations,
    this.createdAt,
    this.updatedAt,
    this.feedback,
    this.followUp,
  });

  factory WellnessAssessment.fromJson(Map<String, dynamic> json) {
    final feedback = json['feedback'];
    return WellnessAssessment(
      dailyWellnessId: _str(json['dailyWellnessId']) ?? '',
      athleteId: _str(json['athleteId']) ?? '',
      athleteName: _str(json['athleteName']),
      teamId: _str(json['teamId']),
      assessmentDate: WellnessDates.parseLocalDay(json['assessmentDate']),
      scaleVersion: _int(json['scaleVersion'], 1),
      fatigue: _int(json['fatigue']),
      sleep: _int(json['sleep']),
      musclePain: _int(json['musclePain']),
      stress: _int(json['stress']),
      mood: _int(json['mood']),
      totalScore: _int(json['totalScore']),
      averageScore: _double(json['averageScore']),
      readinessLevel: ReadinessLevel.fromString(json['readinessLevel']),
      vetoApplied: json['vetoApplied'] == true,
      observations: _str(json['observations']),
      createdAt: WellnessDates.parseUtc(json['createdAt']),
      updatedAt: WellnessDates.parseUtc(json['updatedAt']),
      feedback: feedback is Map
          ? WellnessFeedback.fromJson(Map<String, dynamic>.from(feedback))
          : null,
      followUp: WellnessFollowUp.tryParse(json['followUp']),
    );
  }

  Map<String, dynamic> toJson() => {
        'dailyWellnessId': dailyWellnessId,
        'athleteId': athleteId,
        'athleteName': athleteName,
        'teamId': teamId,
        'assessmentDate': assessmentDate == null
            ? null
            : '${WellnessDates.formatDay(assessmentDate!)}T00:00:00',
        'scaleVersion': scaleVersion,
        'fatigue': fatigue,
        'sleep': sleep,
        'musclePain': musclePain,
        'stress': stress,
        'mood': mood,
        'totalScore': totalScore,
        'averageScore': averageScore,
        'readinessLevel': readinessLevel.toJson(),
        'vetoApplied': vetoApplied,
        'observations': observations,
        'createdAt': createdAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'feedback': feedback?.toJson(),
        if (followUp != null) 'followUp': followUp!.toJson(),
      };

  /// Registro anterior a la escala McLean (`scaleVersion: 1`): sin semaforo
  /// ni retroalimentacion.
  bool get isLegacyScale => scaleVersion < 2;

  /// Tiene semaforo para mostrar.
  bool get hasReadiness =>
      !isLegacyScale && readinessLevel != ReadinessLevel.unknown;

  /// Respuesta guardada para un campo del cuestionario.
  int? scoreFor(String field) => switch (normalizeWellnessField(field)) {
        'fatigue' => fatigue,
        'sleep' => sleep,
        'musclepain' => musclePain,
        'stress' => stress,
        'mood' => mood,
        _ => null,
      };

  /// Respuestas por campo, en el formato que espera el cuestionario.
  Map<String, int> scoresFor(WellnessQuestionnaire questionnaire) => {
        for (final q in questionnaire.items)
          if ((scoreFor(q.field) ?? 0) > 0) q.field: scoreFor(q.field)!,
      };

  bool isOnDay(DateTime day) => WellnessDates.isSameDay(assessmentDate, day);
}

// ─────────────────────────────────────────────────────────────────────────────
// Estado de hoy
// ─────────────────────────────────────────────────────────────────────────────

class WellnessTodayStatus {
  final DateTime? date;
  final String? timeZone;

  /// El usuario es atleta (los demas roles no tienen gate).
  final bool required;
  final bool completed;

  /// La app debe mostrar el cuestionario ahora.
  final bool mustComplete;
  final WellnessAssessment? assessment;

  const WellnessTodayStatus({
    this.date,
    this.timeZone,
    required this.required,
    required this.completed,
    required this.mustComplete,
    this.assessment,
  });

  factory WellnessTodayStatus.fromJson(Map<String, dynamic> json) {
    final assessment = json['assessment'];
    return WellnessTodayStatus(
      date: WellnessDates.parseLocalDay(json['date']),
      timeZone: _str(json['timeZone']),
      required: json['required'] == true,
      completed: json['completed'] == true,
      mustComplete: json['mustComplete'] == true,
      assessment: assessment is Map
          ? WellnessAssessment.fromJson(Map<String, dynamic>.from(assessment))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date == null ? null : '${WellnessDates.formatDay(date!)}T00:00:00',
        'timeZone': timeZone,
        'required': required,
        'completed': completed,
        'mustComplete': mustComplete,
        'assessment': assessment?.toJson(),
      };
}

// ─────────────────────────────────────────────────────────────────────────────
// Historial y resumen del equipo
// ─────────────────────────────────────────────────────────────────────────────

class WellnessHistory {
  final String athleteId;
  final String? athleteName;
  final int totalRecords;
  final double averageTotalScore;
  final double overallAverageScore;
  final int greenDays;
  final int yellowDays;
  final int redDays;

  /// Del mas reciente al mas antiguo.
  final List<WellnessAssessment> records;

  const WellnessHistory({
    required this.athleteId,
    this.athleteName,
    required this.totalRecords,
    required this.averageTotalScore,
    required this.overallAverageScore,
    required this.greenDays,
    required this.yellowDays,
    required this.redDays,
    required this.records,
  });

  factory WellnessHistory.fromJson(Map<String, dynamic> json) {
    final records = _list(json['records'], WellnessAssessment.fromJson);
    return WellnessHistory(
      athleteId: _str(json['athleteId']) ?? '',
      athleteName: _str(json['athleteName']),
      totalRecords: _int(json['totalRecords'], records.length),
      averageTotalScore: _double(json['averageTotalScore']),
      overallAverageScore: _double(json['overallAverageScore']),
      greenDays: _int(json['greenDays']),
      yellowDays: _int(json['yellowDays']),
      redDays: _int(json['redDays']),
      records: records,
    );
  }

  Map<String, dynamic> toJson() => {
        'athleteId': athleteId,
        'athleteName': athleteName,
        'totalRecords': totalRecords,
        'averageTotalScore': averageTotalScore,
        'overallAverageScore': overallAverageScore,
        'greenDays': greenDays,
        'yellowDays': yellowDays,
        'redDays': redDays,
        'records': records.map((e) => e.toJson()).toList(),
      };
}

class PendingAthlete {
  final String athleteId;
  final String athleteName;

  const PendingAthlete({required this.athleteId, required this.athleteName});

  factory PendingAthlete.fromJson(Map<String, dynamic> json) => PendingAthlete(
        athleteId: _str(json['athleteId']) ?? '',
        athleteName: _str(json['athleteName']) ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'athleteId': athleteId, 'athleteName': athleteName};
}

class TeamWellnessSummary {
  final String teamId;
  final DateTime? date;
  final int totalAthletes;
  final int completed;
  final int pending;
  final int green;
  final int yellow;
  final int red;

  /// En el orden recibido (rojos primero).
  final List<WellnessAssessment> assessments;
  final List<PendingAthlete> pendingAthletes;

  const TeamWellnessSummary({
    required this.teamId,
    this.date,
    required this.totalAthletes,
    required this.completed,
    required this.pending,
    required this.green,
    required this.yellow,
    required this.red,
    required this.assessments,
    required this.pendingAthletes,
  });

  factory TeamWellnessSummary.fromJson(Map<String, dynamic> json) =>
      TeamWellnessSummary(
        teamId: _str(json['teamId']) ?? '',
        date: WellnessDates.parseLocalDay(json['date']),
        totalAthletes: _int(json['totalAthletes']),
        completed: _int(json['completed']),
        pending: _int(json['pending']),
        green: _int(json['green']),
        yellow: _int(json['yellow']),
        red: _int(json['red']),
        assessments: _list(json['assessments'], WellnessAssessment.fromJson),
        pendingAthletes: _list(json['pendingAthletes'], PendingAthlete.fromJson),
      );

  Map<String, dynamic> toJson() => {
        'teamId': teamId,
        'date': date == null ? null : '${WellnessDates.formatDay(date!)}T00:00:00',
        'totalAthletes': totalAthletes,
        'completed': completed,
        'pending': pending,
        'green': green,
        'yellow': yellow,
        'red': red,
        'assessments': assessments.map((e) => e.toJson()).toList(),
        'pendingAthletes': pendingAthletes.map((e) => e.toJson()).toList(),
      };

  double get progress => totalAthletes == 0 ? 0 : completed / totalAthletes;
}

// ─────────────────────────────────────────────────────────────────────────────
// Peticion de envio
// ─────────────────────────────────────────────────────────────────────────────

/// Respuestas del cuestionario. Las claves son los `field` que envio el
/// backend en el cuestionario (no estan fijas en la app).
class WellnessAnswers {
  final Map<String, int> scores;
  final String? observations;

  /// Respuestas de seguimiento (opcional). Solo se envia si tiene datos.
  final WellnessFollowUp? followUp;

  const WellnessAnswers({
    required this.scores,
    this.observations,
    this.followUp,
  });

  /// Cuerpo de `POST /wellness/me` y `PUT /wellness/{id}`.
  ///
  /// TODO(backend): `followUp` es un campo NUEVO que el backend debe
  /// aceptar, guardar y devolver en `WellnessAssessment` (registro, historial
  /// y resumen del equipo). Mientras no exista, se envia como campo extra y
  /// la app tolera que la respuesta no lo traiga.
  Map<String, dynamic> toJson({String? teamId, bool includeTeam = true}) => {
        ...scores,
        'observations':
            (observations == null || observations!.trim().isEmpty)
                ? null
                : observations!.trim(),
        if (includeTeam) 'teamId': teamId,
        if (followUp != null && !followUp!.isEmpty)
          'followUp': followUp!.toJson(),
      };

  bool isCompleteFor(WellnessQuestionnaire questionnaire) =>
      questionnaire.items.every((q) => (scores[q.field] ?? 0) > 0);
}

// ─────────────────────────────────────────────────────────────────────────────
// Preguntas de seguimiento (ramificaciones del cuestionario)
// ─────────────────────────────────────────────────────────────────────────────
//
// TODO(backend): el backend todavia no soporta estos campos. Formato JSON
// propuesto (camelCase), dentro de `followUp` en el envio y en
// `WellnessAssessment`:
//
// {
//   "painAreas": [{"id": "deltoides_der_f", "name": "Deltoides anterior derecho"}],
//   "painSide": "unilateral" | "bilateral",
//   "painIntensity": 0..10,
//   "painNature": ["heaviness", "stiffness", "sharp", "burning"],
//   "painBehavior": "onPressure" | "coldImproves" | "duringMovement" | "atRest",
//   "fatigueType": "heaviness" | "mentalFog" | "lowEnergy",
//   "stressSources": ["sport", "personal", "workStudy", "health"]
// }
//
// Todo es opcional: los valores desconocidos se ignoran al leer.

T? _enumByName<T extends Enum>(List<T> values, Object? name) {
  final text = name?.toString();
  if (text == null) return null;
  for (final v in values) {
    if (v.name == text) return v;
  }
  return null;
}

List<T> _enumList<T extends Enum>(List<T> values, Object? raw) => raw is List
    ? [
        for (final e in raw)
          if (_enumByName(values, e) case final T v) v,
      ]
    : const [];

/// Dolor en un solo lado o en ambos.
enum PainSide { unilateral, bilateral }

/// "¿Como describirias la sensacion en esta zona?".
enum PainNature {
  heaviness,
  stiffness,

  /// Bandera roja.
  sharp,

  /// Bandera roja.
  burning;

  bool get isRedFlag => this == sharp || this == burning;
}

/// "¿Cuando sientes mas molestia?".
enum PainBehavior {
  onPressure,
  coldImproves,

  /// Bandera roja.
  duringMovement,

  /// Bandera roja.
  atRest;

  bool get isRedFlag => this == duringMovement || this == atRest;
}

/// "¿Como describirias esta fatiga?".
enum FatigueType { heaviness, mentalFog, lowEnergy }

/// "¿Cual es la fuente principal de esta tension hoy?".
enum StressSource { sport, personal, workStudy, health }

/// Zona del mapa corporal marcada con dolor.
class WellnessPainArea {
  /// Id de la zona en el mapa corporal (`deltoides_der_f`).
  final String id;

  /// Nombre legible (`Deltoides anterior derecho`).
  final String name;

  const WellnessPainArea({required this.id, required this.name});

  factory WellnessPainArea.fromJson(Map<String, dynamic> json) =>
      WellnessPainArea(
        id: _str(json['id']) ?? '',
        name: _str(json['name']) ?? _str(json['id']) ?? '',
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  @override
  bool operator ==(Object other) =>
      other is WellnessPainArea && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Respuestas de las preguntas de seguimiento. Inmutable; todos los campos
/// son opcionales.
class WellnessFollowUp {
  final List<WellnessPainArea> painAreas;
  final PainSide? painSide;

  /// Escala visual analoga (EVA) 0..10.
  final int? painIntensity;
  final List<PainNature> painNature;
  final PainBehavior? painBehavior;
  final FatigueType? fatigueType;
  final List<StressSource> stressSources;

  const WellnessFollowUp({
    this.painAreas = const [],
    this.painSide,
    this.painIntensity,
    this.painNature = const [],
    this.painBehavior,
    this.fatigueType,
    this.stressSources = const [],
  });

  static const empty = WellnessFollowUp();

  /// Lee `followUp` si es un objeto; `null` en cualquier otro caso o si no
  /// trae ningun dato.
  static WellnessFollowUp? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final f = WellnessFollowUp.fromJson(Map<String, dynamic>.from(raw));
    return f.isEmpty ? null : f;
  }

  factory WellnessFollowUp.fromJson(Map<String, dynamic> json) {
    final intensity = json['painIntensity'];
    return WellnessFollowUp(
      painAreas: _list(json['painAreas'], WellnessPainArea.fromJson)
          .where((a) => a.id.isNotEmpty)
          .toList(),
      painSide: _enumByName(PainSide.values, json['painSide']),
      painIntensity: intensity == null ? null : _int(intensity).clamp(0, 10),
      painNature: _enumList(PainNature.values, json['painNature']),
      painBehavior: _enumByName(PainBehavior.values, json['painBehavior']),
      fatigueType: _enumByName(FatigueType.values, json['fatigueType']),
      stressSources: _enumList(StressSource.values, json['stressSources']),
    );
  }

  Map<String, dynamic> toJson() => {
        if (painAreas.isNotEmpty)
          'painAreas': painAreas.map((e) => e.toJson()).toList(),
        if (painSide != null) 'painSide': painSide!.name,
        if (painIntensity != null) 'painIntensity': painIntensity,
        if (painNature.isNotEmpty)
          'painNature': painNature.map((e) => e.name).toList(),
        if (painBehavior != null) 'painBehavior': painBehavior!.name,
        if (fatigueType != null) 'fatigueType': fatigueType!.name,
        if (stressSources.isNotEmpty)
          'stressSources': stressSources.map((e) => e.name).toList(),
      };

  bool get hasPain => painAreas.isNotEmpty || painIntensity != null;

  bool get isEmpty =>
      !hasPain &&
      painSide == null &&
      painNature.isEmpty &&
      painBehavior == null &&
      fatigueType == null &&
      stressSources.isEmpty;
}

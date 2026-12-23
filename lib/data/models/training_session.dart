// Modelos para Sesiones de Entrenamiento (TrainingSession).
//
// Cada microciclo se compone de sesiones vinculadas a días de la semana.
// Una sesión tiene partes (Propulsion, Saremas, 2x1, Escenarios de juego),
// y cada parte tiene secciones con detalle de lanzamientos.
//
// Alineado al swagger v1 de BocciaCoaching API.

import 'package:get/get.dart';
import 'section_setup.dart';

// ─────────────────────────────────────────────────────────────────────
// SessionSection — sección dentro de una parte de sesión
// ─────────────────────────────────────────────────────────────────────

/// Estado de una sección de sesión.
enum SessionSectionStatus {
  programada('Programada'),
  enProceso('EnProceso'),
  terminada('Terminada'),
  finalizada('Finalizada'),
  cancelada('Cancelada');

  final String label;
  const SessionSectionStatus(this.label);
}

/// Sección de una parte de sesión de entrenamiento.
///
/// Contiene nombre, número de lanzamientos, estado, si es diagonal propia
/// o del rival, horarios e información de observación.
class SessionSection {
  final String? sessionSectionId;
  final String sessionPartId;
  final String? name;
  final int numberOfThrows;
  final String? status;
  final bool isOwnDiagonal;
  final DateTime? startTime;
  final DateTime? endTime;
  final String? observation;

  /// Montaje en la cancha: modalidad, cajón, color, distancia y manos.
  final SectionSetup setup;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Aciertos registrados por el atleta en la tanda.
  final int? hits;

  /// Tandas: las del mismo ejercicio comparten [setGroupId] (null en sesiones
  /// anteriores a las tandas, donde cada ejercicio es una sola tanda).
  final String? setGroupId;
  final int? setIndex;
  final int? setCount;

  /// Lanzamientos por tanda que eligió el entrenador (0 = sin dividir).
  final int? setSize;

  /// Meta: "volumen" o "aciertos", aciertos mínimos por tanda, aciertos
  /// pedidos y tope de lanzamientos (solo aciertos).
  final String? goalMode;
  final int? minHits;
  final int? targetHits;
  final int? plannedThrows;

  /// Tiempo de ejecución registrado (segundos).
  int? get durationSeconds =>
      startTime != null && endTime != null ? endTime!.difference(startTime!).inSeconds.clamp(0, 86400) : null;

  const SessionSection({
    this.sessionSectionId,
    required this.sessionPartId,
    this.name,
    this.numberOfThrows = 0,
    this.status,
    this.isOwnDiagonal = true,
    this.startTime,
    this.endTime,
    this.observation,
    this.setup = SectionSetup.empty,
    this.createdAt,
    this.updatedAt,
    this.hits,
    this.setGroupId,
    this.setIndex,
    this.setCount,
    this.setSize,
    this.goalMode,
    this.minHits,
    this.targetHits,
    this.plannedThrows,
  });

  SessionSection copyWith({
    String? sessionSectionId,
    String? sessionPartId,
    String? name,
    int? numberOfThrows,
    String? status,
    bool? isOwnDiagonal,
    DateTime? startTime,
    DateTime? endTime,
    String? observation,
    SectionSetup? setup,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SessionSection(
      sessionSectionId: sessionSectionId ?? this.sessionSectionId,
      sessionPartId: sessionPartId ?? this.sessionPartId,
      name: name ?? this.name,
      numberOfThrows: numberOfThrows ?? this.numberOfThrows,
      status: status ?? this.status,
      isOwnDiagonal: isOwnDiagonal ?? this.isOwnDiagonal,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      observation: observation ?? this.observation,
      setup: setup ?? this.setup,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hits: hits,
      setGroupId: setGroupId,
      setIndex: setIndex,
      setCount: setCount,
      setSize: setSize,
      goalMode: goalMode,
      minHits: minHits,
      targetHits: targetHits,
      plannedThrows: plannedThrows,
    );
  }

  /// JSON completo de respuesta (SessionSectionResponseDto).
  Map<String, dynamic> toJson() => {
        'sessionSectionId': sessionSectionId,
        'sessionPartId': sessionPartId,
        'name': name,
        'numberOfThrows': numberOfThrows,
        'status': status,
        'isOwnDiagonal': isOwnDiagonal,
        'startTime': startTime?.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        'observation': observation,
        ...setup.toJson(),
        'createdAt': createdAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  /// JSON para AddSessionSectionDto (crear sección).
  Map<String, dynamic> toCreateJson() => {
        'sessionPartId': sessionPartId,
        'name': name,
        'numberOfThrows': numberOfThrows,
        'isOwnDiagonal': isOwnDiagonal,
        if (startTime != null) 'startTime': startTime!.toIso8601String(),
        if (endTime != null) 'endTime': endTime!.toIso8601String(),
        'observation': observation,
        ...setup.toJson(),
      };

  /// JSON para UpdateSessionSectionDto (actualizar sección).
  Map<String, dynamic> toUpdateJson() => {
        'sessionSectionId': sessionSectionId,
        if (name != null) 'name': name,
        'numberOfThrows': numberOfThrows,
        if (status != null) 'status': status,
        'isOwnDiagonal': isOwnDiagonal,
        if (startTime != null) 'startTime': startTime!.toIso8601String(),
        if (endTime != null) 'endTime': endTime!.toIso8601String(),
        'observation': observation,
        // El montaje se envía completo (vacío = sin definir).
        'replaceSetup': true,
        ...setup.toJson(),
      };

  factory SessionSection.fromJson(Map<String, dynamic> json) {
    return SessionSection(
      sessionSectionId: json['sessionSectionId'] as String?,
      sessionPartId: json['sessionPartId'] as String? ?? '',
      name: json['name'] as String?,
      numberOfThrows: json['numberOfThrows'] as int? ?? 0,
      status: json['status'] as String?,
      isOwnDiagonal: json['isOwnDiagonal'] as bool? ?? true,
      startTime: json['startTime'] != null
          ? DateTime.parse(json['startTime'] as String)
          : null,
      endTime: json['endTime'] != null
          ? DateTime.parse(json['endTime'] as String)
          : null,
      observation: json['observation'] as String?,
      setup: SectionSetup.fromJson(json),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
      hits: (json['hits'] as num?)?.toInt(),
      setGroupId: json['setGroupId'] as String?,
      setIndex: (json['setIndex'] as num?)?.toInt(),
      setCount: (json['setCount'] as num?)?.toInt(),
      setSize: (json['setSize'] as num?)?.toInt(),
      goalMode: json['goalMode']?.toString().toLowerCase(),
      minHits: (json['minHits'] as num?)?.toInt(),
      targetHits: (json['targetHits'] as num?)?.toInt(),
      plannedThrows: (json['plannedThrows'] as num?)?.toInt(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// SessionExercise — un ejercicio con sus tandas
// ─────────────────────────────────────────────────────────────────────

/// Un ejercicio de la sesión con sus tandas (p. ej. "S2 · Arrime al jack",
/// 50 lanzamientos en 5 tandas de 10). Las sesiones anteriores a las tandas
/// tienen una sola tanda por ejercicio.
class SessionExercise {
  final String code;
  final String name;
  final List<SessionSection> sets;

  const SessionExercise({required this.code, required this.name, required this.sets});

  SessionSection get first => sets.first;
  SectionSetup get setup => first.setup;
  bool get ownDiagonal => first.isOwnDiagonal;
  int get throws => sets.fold(0, (a, s) => a + s.numberOfThrows);
  int get setCount => sets.length;

  static bool _isDone(SessionSection s) {
    final st = (s.status ?? '').toLowerCase();
    return st == 'terminada' || st == 'completada';
  }

  static bool _isSkipped(SessionSection s) {
    final st = (s.status ?? '').toLowerCase();
    return st == 'no_realizada' || st == 'omitida' || st == 'cancelada';
  }

  bool isDone(SessionSection s) => _isDone(s);
  bool isSkipped(SessionSection s) => _isSkipped(s);

  int get doneSets => sets.where(_isDone).length;
  int get skippedSets => sets.where(_isSkipped).length;

  /// Aciertos de las tandas con dato y lanzamientos de esas tandas.
  int get hits => sets.fold(0, (a, s) => a + (s.hits ?? 0));
  int get hitThrows => sets.where((s) => s.hits != null).fold(0, (a, s) => a + s.numberOfThrows);

  bool get isOpenGoal => first.goalMode == 'aciertos' && (first.targetHits ?? 0) > 0;

  /// "Meta 6/10 por tanda", "Solo aciertos: 5 · tope 12" o null sin meta.
  String? get goalLabel {
    if (isOpenGoal) return 'ts.soloAciertos'.trParams({'a': '${first.targetHits}', 'b': '${first.plannedThrows ?? first.numberOfThrows}'});
    final min = first.minHits ?? 0;
    if (min > 0) return 'trainingSession.metaPorTanda'.trParams({'a': '$min', 'b': '${first.numberOfThrows}'});
    return null;
  }

  /// Tandas que cumplieron los aciertos mínimos (o la meta de solo aciertos).
  int get setsOnGoal => sets.where((s) {
        if (s.hits == null) return false;
        if (isOpenGoal) return s.hits! >= (s.targetHits ?? 0);
        return s.hits! >= (s.minHits ?? 0);
      }).length;

  /// "5 tandas de 10", "4 tandas de 12–13" o "1 tanda".
  String get splitLabel {
    if (sets.length <= 1) return 'ts.unaTanda'.tr;
    final sizes = sets.map((s) => s.numberOfThrows).toList()..sort();
    final lo = sizes.first, hi = sizes.last;
    return 'mm.tandasDe'.trParams({'a': '${sets.length}', 'b': lo == hi ? '$lo' : '$lo–$hi'});
  }

  /// "S2 · Arrime al jack" → ("S2", "Arrime al jack").
  static (String, String) splitName(String? text) {
    final value = (text ?? '').trim();
    final i = value.indexOf(' · ');
    if (i > 0 && i <= 8 && !value.substring(0, i).contains(' ')) {
      return (value.substring(0, i), value.substring(i + 3).trim());
    }
    return ('', value);
  }

  /// Ejercicios de una parte, en orden, juntando las tandas del mismo ejercicio.
  static List<SessionExercise> of(List<SessionSection> sections) {
    final groups = <String, List<SessionSection>>{};
    for (var i = 0; i < sections.length; i++) {
      final s = sections[i];
      final key = s.setGroupId ?? s.sessionSectionId ?? 'i$i';
      groups.putIfAbsent(key, () => []).add(s);
    }
    return [
      for (final g in groups.values)
        () {
          g.sort((a, b) => (a.setIndex ?? 0).compareTo(b.setIndex ?? 0));
          final (code, name) = splitName(g.first.name);
          return SessionExercise(code: code, name: name, sets: g);
        }(),
    ];
  }
}

// ─────────────────────────────────────────────────────────────────────
// SessionPart — parte de una sesión (Propulsion, Saremas, 2x1, Escenarios)
// ─────────────────────────────────────────────────────────────────────

/// Las 4 partes estándar de una sesión de entrenamiento.
enum SessionPartType {
  propulsion('Propulsion'),
  saremas('Saremas'),
  dosContraUno('2x1'),
  escenariosDeJuego('Escenarios de juego');

  final String label;
  const SessionPartType(this.label);
}

/// Parte de una sesión de entrenamiento.
///
/// Una sesión se divide en 4 partes: Propulsion, Saremas, 2x1 y
/// Escenarios de juego. Cada parte contiene múltiples secciones.
class SessionPart {
  final String? sessionPartId;
  final String? name;
  final int order;
  final DateTime? createdAt;
  final List<SessionSection> sections;

  /// Bloque teórico: cuestionario del reglamento (null = bloque práctico).
  final String? quizId;

  /// RPE (0-10) que reportó el atleta al terminar el bloque y su foto de evidencia.
  final int? athleteRpe;
  final String? photoEvidence;

  /// Cómo le salió el bloque según el atleta (1-5).
  final int? athleteScore;

  /// Calificación del entrenador: RPE observado (0-10), calidad (1-5) y nota.
  final int? coachRpe;
  final int? coachScore;
  final String? coachNote;

  bool get coachRated => coachRpe != null || coachScore != null;

  const SessionPart({
    this.sessionPartId,
    this.name,
    required this.order,
    this.createdAt,
    this.sections = const [],
    this.quizId,
    this.athleteRpe,
    this.photoEvidence,
    this.athleteScore,
    this.coachRpe,
    this.coachScore,
    this.coachNote,
  });

  /// Número total de lanzamientos asignados en todas las secciones.
  int get totalThrows =>
      sections.fold(0, (sum, s) => sum + s.numberOfThrows);

  SessionPart copyWith({
    String? sessionPartId,
    String? name,
    int? order,
    DateTime? createdAt,
    List<SessionSection>? sections,
  }) {
    return SessionPart(
      sessionPartId: sessionPartId ?? this.sessionPartId,
      name: name ?? this.name,
      order: order ?? this.order,
      createdAt: createdAt ?? this.createdAt,
      sections: sections ?? this.sections,
      quizId: quizId,
      athleteRpe: athleteRpe,
      photoEvidence: photoEvidence,
      athleteScore: athleteScore,
      coachRpe: coachRpe,
      coachScore: coachScore,
      coachNote: coachNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionPartId': sessionPartId,
        'name': name,
        'order': order,
        'createdAt': createdAt?.toIso8601String(),
        'sections': sections.map((s) => s.toJson()).toList(),
      };

  /// JSON para CreateSessionPartDto (al crear sesión).
  Map<String, dynamic> toCreateJson() => {
        'name': name,
        'order': order,
        'sections': sections.map((s) => {
              'name': s.name,
              'numberOfThrows': s.numberOfThrows,
              'isOwnDiagonal': s.isOwnDiagonal,
              if (s.startTime != null)
                'startTime': s.startTime!.toIso8601String(),
              if (s.endTime != null) 'endTime': s.endTime!.toIso8601String(),
              'observation': s.observation,
              ...s.setup.toJson(),
            }).toList(),
      };

  factory SessionPart.fromJson(Map<String, dynamic> json) {
    return SessionPart(
      sessionPartId: json['sessionPartId'] as String?,
      name: json['name'] as String?,
      order: json['order'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      sections: (json['sections'] as List<dynamic>?)
              ?.map((s) =>
                  SessionSection.fromJson(s as Map<String, dynamic>))
              .toList() ??
          [],
      quizId: json['quizId']?.toString(),
      athleteRpe: (json['athleteRpe'] as num?)?.toInt(),
      photoEvidence: (json['photoEvidence']?.toString() ?? '').isEmpty ? null : json['photoEvidence'].toString(),
      athleteScore: (json['athleteScore'] as num?)?.toInt(),
      coachRpe: (json['coachRpe'] as num?)?.toInt(),
      coachScore: (json['coachScore'] as num?)?.toInt(),
      coachNote: (json['coachNote']?.toString() ?? '').isEmpty ? null : json['coachNote'].toString(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// TrainingSession — sesión de entrenamiento completa
// ─────────────────────────────────────────────────────────────────────

/// Estado de una sesión de entrenamiento.
enum TrainingSessionStatus {
  programada('Programada'),
  enProceso('EnProceso'),
  terminada('Terminada'),
  finalizada('Finalizada'),
  cancelada('Cancelada');

  final String label;
  const TrainingSessionStatus(this.label);
}

/// Estado de la sesión en el idioma de la app ("Programada", "EnProceso"… son datos de la API).
String sessionStatusText(String? status) => switch (status) {
      'Programada' => 'ic.estProgramada'.tr,
      'EnProceso' => 'ic.enCurso'.tr,
      'Terminada' => 'ic.estTerminada'.tr,
      'Finalizada' => 'ts.finalizada'.tr,
      'Cancelada' => 'ic.estCancelada'.tr,
      _ => status ?? '',
    };

/// Días de la semana disponibles para sesiones.
enum DayOfWeek {
  lunes('Lunes'),
  martes('Martes'),
  miercoles('Miercoles'),
  jueves('Jueves'),
  viernes('Viernes'),
  sabado('Sabado'),
  domingo('Domingo');

  final String label;
  const DayOfWeek(this.label);
}

/// Sesión de entrenamiento completa (TrainingSessionResponseDto).
///
/// Vinculada a un microciclo, contiene duración, horarios, evidencias
/// fotográficas, porcentaje de lanzamientos y las 4 partes de la sesión.
///
/// El máximo de lanzamientos se calcula como:
/// `maxThrows = (throwPercentage / 100) * totalThrowsBase`
class TrainingSession {
  final String? trainingSessionId;
  final String microcycleId;
  final String? dayOfWeek;
  final int duration;
  final String? status;
  final DateTime? startTime;
  final DateTime? endTime;
  final String? photoEvidence1;
  final String? photoEvidence2;
  final String? photoEvidence3;
  final String? photoEvidence4;
  final double throwPercentage;
  final int totalThrowsBase;
  final int maxThrows;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<SessionPart> parts;

  /// Fatiga percibida (RPE 0-10) que reportó el atleta al iniciar.
  final int? startFatigueRpe;

  /// Intensidad que esperaba el entrenador (RPE 0-10), fijada antes de que el atleta entrene.
  final int? plannedRpe;

  /// Hora programada ("HH:mm"); puede haber varias sesiones el mismo día.
  final String? scheduledTime;

  /// Retroalimentación del atleta al terminar: esfuerzo (1-10), cómo se sintió (1-5) y comentario.
  final int? athleteRpe;
  final int? athleteSatisfaction;
  final String? athleteFeedback;
  final DateTime? feedbackAt;

  /// Distancia (m) al escenario cuando el atleta inició la sesión.
  final double? startDistanceMeters;

  const TrainingSession({
    this.trainingSessionId,
    required this.microcycleId,
    this.dayOfWeek,
    this.duration = 0,
    this.status,
    this.startTime,
    this.endTime,
    this.photoEvidence1,
    this.photoEvidence2,
    this.photoEvidence3,
    this.photoEvidence4,
    this.throwPercentage = 0.0,
    this.totalThrowsBase = 0,
    this.maxThrows = 0,
    this.createdAt,
    this.updatedAt,
    this.parts = const [],
    this.startFatigueRpe,
    this.plannedRpe,
    this.scheduledTime,
    this.athleteRpe,
    this.athleteSatisfaction,
    this.athleteFeedback,
    this.feedbackAt,
    this.startDistanceMeters,
  });

  /// Calcula el máximo de lanzamientos basado en porcentaje y base.
  int get calculatedMaxThrows =>
      ((throwPercentage / 100.0) * totalThrowsBase).round();

  /// Número total de lanzamientos asignados en todas las partes/secciones.
  int get assignedThrows =>
      parts.fold(0, (sum, p) => sum + p.totalThrows);

  /// Lanzamientos restantes disponibles para asignar.
  int get remainingThrows => maxThrows - assignedThrows;

  /// Lista de evidencias fotográficas no nulas.
  List<String> get photoEvidences => [
        if (photoEvidence1 != null) photoEvidence1!,
        if (photoEvidence2 != null) photoEvidence2!,
        if (photoEvidence3 != null) photoEvidence3!,
        if (photoEvidence4 != null) photoEvidence4!,
      ];

  TrainingSession copyWith({
    String? trainingSessionId,
    String? microcycleId,
    String? dayOfWeek,
    int? duration,
    String? status,
    DateTime? startTime,
    DateTime? endTime,
    String? photoEvidence1,
    String? photoEvidence2,
    String? photoEvidence3,
    String? photoEvidence4,
    double? throwPercentage,
    int? totalThrowsBase,
    int? maxThrows,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<SessionPart>? parts,
  }) {
    return TrainingSession(
      trainingSessionId: trainingSessionId ?? this.trainingSessionId,
      microcycleId: microcycleId ?? this.microcycleId,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      duration: duration ?? this.duration,
      status: status ?? this.status,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      photoEvidence1: photoEvidence1 ?? this.photoEvidence1,
      photoEvidence2: photoEvidence2 ?? this.photoEvidence2,
      photoEvidence3: photoEvidence3 ?? this.photoEvidence3,
      photoEvidence4: photoEvidence4 ?? this.photoEvidence4,
      throwPercentage: throwPercentage ?? this.throwPercentage,
      totalThrowsBase: totalThrowsBase ?? this.totalThrowsBase,
      maxThrows: maxThrows ?? this.maxThrows,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      parts: parts ?? this.parts,
      startFatigueRpe: startFatigueRpe,
      plannedRpe: plannedRpe,
      scheduledTime: scheduledTime,
      athleteRpe: athleteRpe,
      athleteSatisfaction: athleteSatisfaction,
      athleteFeedback: athleteFeedback,
      feedbackAt: feedbackAt,
      startDistanceMeters: startDistanceMeters,
    );
  }

  Map<String, dynamic> toJson() => {
        'trainingSessionId': trainingSessionId,
        'microcycleId': microcycleId,
        'dayOfWeek': dayOfWeek,
        'duration': duration,
        'status': status,
        'startTime': startTime?.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        'photoEvidence1': photoEvidence1,
        'photoEvidence2': photoEvidence2,
        'photoEvidence3': photoEvidence3,
        'photoEvidence4': photoEvidence4,
        'throwPercentage': throwPercentage,
        'totalThrowsBase': totalThrowsBase,
        'maxThrows': maxThrows,
        'createdAt': createdAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'parts': parts.map((p) => p.toJson()).toList(),
      };

  /// JSON para CreateTrainingSessionDto.
  Map<String, dynamic> toCreateJson() => {
        'microcycleId': microcycleId,
        'dayOfWeek': dayOfWeek,
        'duration': duration,
        if (startTime != null) 'startTime': startTime!.toIso8601String(),
        if (endTime != null) 'endTime': endTime!.toIso8601String(),
        'throwPercentage': throwPercentage,
        'totalThrowsBase': totalThrowsBase,
        'parts': parts.map((p) => p.toCreateJson()).toList(),
      };

  /// JSON para UpdateTrainingSessionDto.
  Map<String, dynamic> toUpdateJson() => {
        'trainingSessionId': trainingSessionId,
        if (status != null) 'status': status,
        if (duration > 0) 'duration': duration,
        if (startTime != null) 'startTime': startTime!.toIso8601String(),
        if (endTime != null) 'endTime': endTime!.toIso8601String(),
        if (throwPercentage > 0) 'throwPercentage': throwPercentage,
        if (totalThrowsBase > 0) 'totalThrowsBase': totalThrowsBase,
        if (dayOfWeek != null) 'dayOfWeek': dayOfWeek,
      };

  factory TrainingSession.fromJson(Map<String, dynamic> json) {
    return TrainingSession(
      trainingSessionId: json['trainingSessionId'] as String?,
      microcycleId: json['microcycleId'] as String? ?? '',
      dayOfWeek: json['dayOfWeek'] as String?,
      duration: json['duration'] as int? ?? 0,
      status: json['status'] as String?,
      startTime: json['startTime'] != null
          ? DateTime.parse(json['startTime'] as String)
          : null,
      endTime: json['endTime'] != null
          ? DateTime.parse(json['endTime'] as String)
          : null,
      photoEvidence1: json['photoEvidence1'] as String?,
      photoEvidence2: json['photoEvidence2'] as String?,
      photoEvidence3: json['photoEvidence3'] as String?,
      photoEvidence4: json['photoEvidence4'] as String?,
      throwPercentage:
          (json['throwPercentage'] as num?)?.toDouble() ?? 0.0,
      totalThrowsBase: json['totalThrowsBase'] as int? ?? 0,
      maxThrows: json['maxThrows'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
      parts: (json['parts'] as List<dynamic>?)
              ?.map((p) =>
                  SessionPart.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [],
      startFatigueRpe: (json['startFatigueRpe'] as num?)?.toInt(),
      plannedRpe: (json['plannedRpe'] as num?)?.toInt(),
      scheduledTime: (json['scheduledTime']?.toString() ?? '').isEmpty ? null : json['scheduledTime'].toString(),
      athleteRpe: (json['athleteRpe'] as num?)?.toInt(),
      athleteSatisfaction: (json['athleteSatisfaction'] as num?)?.toInt(),
      athleteFeedback: json['athleteFeedback'] as String?,
      feedbackAt: json['feedbackAt'] != null ? DateTime.tryParse(json['feedbackAt'].toString()) : null,
      startDistanceMeters: (json['startDistanceMeters'] as num?)?.toDouble(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// TrainingSessionSummary — resumen liviano de una sesión
// ─────────────────────────────────────────────────────────────────────

/// Resumen de sesión de entrenamiento (TrainingSessionSummaryDto).
///
/// Se usa en listas y vistas previas donde no se necesita el detalle
/// completo de partes y secciones.
class TrainingSessionSummary {
  final String trainingSessionId;
  final String microcycleId;
  final String? dayOfWeek;
  final int duration;
  final String? status;
  final double throwPercentage;
  final int maxThrows;
  final int totalParts;
  final int totalSections;
  final DateTime? createdAt;

  /// Hora programada ("HH:mm"); ordena varias sesiones del mismo día.
  final String? scheduledTime;

  const TrainingSessionSummary({
    required this.trainingSessionId,
    required this.microcycleId,
    this.dayOfWeek,
    this.duration = 0,
    this.status,
    this.throwPercentage = 0.0,
    this.maxThrows = 0,
    this.totalParts = 0,
    this.totalSections = 0,
    this.createdAt,
    this.scheduledTime,
  });

  Map<String, dynamic> toJson() => {
        'trainingSessionId': trainingSessionId,
        'microcycleId': microcycleId,
        'dayOfWeek': dayOfWeek,
        'duration': duration,
        'status': status,
        'throwPercentage': throwPercentage,
        'maxThrows': maxThrows,
        'totalParts': totalParts,
        'totalSections': totalSections,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory TrainingSessionSummary.fromJson(Map<String, dynamic> json) {
    return TrainingSessionSummary(
      trainingSessionId: json['trainingSessionId'] as String? ?? '',
      microcycleId: json['microcycleId'] as String? ?? '',
      dayOfWeek: json['dayOfWeek'] as String?,
      duration: json['duration'] as int? ?? 0,
      status: json['status'] as String?,
      throwPercentage:
          (json['throwPercentage'] as num?)?.toDouble() ?? 0.0,
      maxThrows: json['maxThrows'] as int? ?? 0,
      totalParts: json['totalParts'] as int? ?? 0,
      totalSections: json['totalSections'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      scheduledTime: (json['scheduledTime']?.toString() ?? '').isEmpty ? null : json['scheduledTime'].toString(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// AthleteSessionSummary — resumen de sesión con contexto de macrociclo
// ─────────────────────────────────────────────────────────────────────

/// Resumen de sesión para un atleta (AthleteSessionSummaryDto).
///
/// Incluye contexto de macrociclo y microciclo, además de fechas
/// calculadas por el backend. Se obtiene vía
/// `POST /api/TrainingSession/Athlete/GetSessionsByDateRange`.
class AthleteSessionSummary {
  final String trainingSessionId;
  final String microcycleId;
  final String? macrocycleName;
  final int microcycleNumber;
  final DateTime? microcycleStartDate;
  final DateTime? microcycleEndDate;
  final String? microcycleType;
  final String? dayOfWeek;
  final int duration;
  final String? status;
  final DateTime? startTime;
  final DateTime? endTime;
  final double throwPercentage;
  final int maxThrows;
  final int totalParts;
  final int totalSections;
  final DateTime? createdAt;

  const AthleteSessionSummary({
    required this.trainingSessionId,
    required this.microcycleId,
    this.macrocycleName,
    this.microcycleNumber = 0,
    this.microcycleStartDate,
    this.microcycleEndDate,
    this.microcycleType,
    this.dayOfWeek,
    this.duration = 0,
    this.status,
    this.startTime,
    this.endTime,
    this.throwPercentage = 0.0,
    this.maxThrows = 0,
    this.totalParts = 0,
    this.totalSections = 0,
    this.createdAt,
  });

  /// Estado normalizado: la API lo envía en minúsculas ("programada",
  /// "en_proceso", "terminada", "finalizada", "cancelada").
  String get statusKey {
    final s = (status ?? '').trim().toLowerCase().replaceAll(' ', '_');
    return s == 'enproceso' ? 'en_proceso' : s;
  }

  /// True si la sesión aún no se ha completado.
  bool get isPending =>
      statusKey.isEmpty || statusKey == 'programada' || statusKey == 'pendiente' || statusKey == 'en_proceso';

  /// True si la sesión ya terminó o fue finalizada.
  bool get isCompleted => statusKey == 'terminada' || statusKey == 'finalizada';

  Map<String, dynamic> toJson() => {
        'trainingSessionId': trainingSessionId,
        'microcycleId': microcycleId,
        'macrocycleName': macrocycleName,
        'microcycleNumber': microcycleNumber,
        'microcycleStartDate': microcycleStartDate?.toIso8601String(),
        'microcycleEndDate': microcycleEndDate?.toIso8601String(),
        'microcycleType': microcycleType,
        'dayOfWeek': dayOfWeek,
        'duration': duration,
        'status': status,
        'startTime': startTime?.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        'throwPercentage': throwPercentage,
        'maxThrows': maxThrows,
        'totalParts': totalParts,
        'totalSections': totalSections,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory AthleteSessionSummary.fromJson(Map<String, dynamic> json) {
    return AthleteSessionSummary(
      trainingSessionId: json['trainingSessionId'] as String? ?? '',
      microcycleId: json['microcycleId'] as String? ?? '',
      macrocycleName: json['macrocycleName'] as String?,
      microcycleNumber: json['microcycleNumber'] as int? ?? 0,
      microcycleStartDate: json['microcycleStartDate'] != null
          ? DateTime.parse(json['microcycleStartDate'] as String)
          : null,
      microcycleEndDate: json['microcycleEndDate'] != null
          ? DateTime.parse(json['microcycleEndDate'] as String)
          : null,
      microcycleType: json['microcycleType'] as String?,
      dayOfWeek: json['dayOfWeek'] as String?,
      duration: json['duration'] as int? ?? 0,
      status: json['status'] as String?,
      startTime: json['startTime'] != null
          ? DateTime.parse(json['startTime'] as String)
          : null,
      endTime: json['endTime'] != null
          ? DateTime.parse(json['endTime'] as String)
          : null,
      throwPercentage:
          (json['throwPercentage'] as num?)?.toDouble() ?? 0.0,
      maxThrows: json['maxThrows'] as int? ?? 0,
      totalParts: json['totalParts'] as int? ?? 0,
      totalSections: json['totalSections'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
    );
  }
}

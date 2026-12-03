import 'evaluation_hands.dart';

/// Modelo del atleta dentro de una evaluación de dirección activa.
class AthleteInDirectionEvaluationDto {
  final String athleteId;
  final String athleteName;
  final String athleteEmail;
  final String coachId;
  final String coachName;

  const AthleteInDirectionEvaluationDto({
    required this.athleteId,
    required this.athleteName,
    required this.athleteEmail,
    required this.coachId,
    required this.coachName,
  });

  factory AthleteInDirectionEvaluationDto.fromJson(Map<String, dynamic> json) {
    return AthleteInDirectionEvaluationDto(
      athleteId: json['athleteId'] as String? ?? '',
      athleteName: json['athleteName'] as String? ?? '',
      athleteEmail: json['athleteEmail'] as String? ?? '',
      coachId: json['coachId'] as String? ?? '',
      coachName: json['coachName'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'athleteId': athleteId,
        'athleteName': athleteName,
        'athleteEmail': athleteEmail,
        'coachId': coachId,
        'coachName': coachName,
      };
}

/// Modelo de un lanzamiento dentro de una evaluación de dirección.
class DirectionEvaluationThrowDto {
  final String evaluationDetailDirectionId;
  final int boxNumber;
  final int throwOrder;
  final double? targetDistance;
  final double? scoreObtained;
  final String? observations;
  final bool status;
  final String athleteId;
  final String athleteName;
  final bool deviatedRight;
  final bool deviatedLeft;
  final bool isStrength;
  final bool isCadence;
  final bool isDirection;
  final bool isTrajectory;
  final String? createdAt;
  final String? updatedAt;

  /// derecha | izquierda (null = sin especificar).
  final String? hand;

  const DirectionEvaluationThrowDto({
    required this.evaluationDetailDirectionId,
    required this.boxNumber,
    required this.throwOrder,
    this.targetDistance,
    this.scoreObtained,
    this.observations,
    required this.status,
    required this.athleteId,
    required this.athleteName,
    required this.deviatedRight,
    required this.deviatedLeft,
    this.isStrength = false,
    this.isCadence = false,
    this.isDirection = false,
    this.isTrajectory = false,
    this.createdAt,
    this.updatedAt,
    this.hand,
  });

  factory DirectionEvaluationThrowDto.fromJson(Map<String, dynamic> json) {
    return DirectionEvaluationThrowDto(
      evaluationDetailDirectionId:
          json['evaluationDetailDirectionId'] as String? ?? '',
      boxNumber: (json['boxNumber'] as num?)?.toInt() ?? 0,
      throwOrder: (json['throwOrder'] as num?)?.toInt() ?? 0,
      targetDistance: (json['targetDistance'] as num?)?.toDouble(),
      scoreObtained: (json['scoreObtained'] as num?)?.toDouble(),
      observations: json['observations'] as String?,
      status: json['status'] as bool? ?? true,
      athleteId: json['athleteId'] as String? ?? '',
      athleteName: json['athleteName'] as String? ?? '',
      deviatedRight: json['deviatedRight'] as bool? ?? false,
      deviatedLeft: json['deviatedLeft'] as bool? ?? false,
      isStrength: json['isStrength'] as bool? ?? false,
      isCadence: json['isCadence'] as bool? ?? false,
      isDirection: json['isDirection'] as bool? ?? false,
      isTrajectory: json['isTrajectory'] as bool? ?? false,
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
      hand: json['hand'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'evaluationDetailDirectionId': evaluationDetailDirectionId,
        'boxNumber': boxNumber,
        'throwOrder': throwOrder,
        'targetDistance': targetDistance,
        'scoreObtained': scoreObtained,
        'observations': observations,
        'status': status,
        'athleteId': athleteId,
        'athleteName': athleteName,
        'deviatedRight': deviatedRight,
        'deviatedLeft': deviatedLeft,
        'isStrength': isStrength,
        'isCadence': isCadence,
        'isDirection': isDirection,
        'isTrajectory': isTrajectory,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };
}

/// Evaluación de dirección activa completa.
class ActiveDirectionEvaluation {
  final String assessDirectionId;
  final String evaluationDate;
  final String description;
  final String state;
  final String teamId;
  final String teamName;
  final String createdByCoachId;
  final String createdByCoachName;
  final String createdByCoachEmail;
  final String? createdAt;
  final String? updatedAt;
  final List<AthleteInDirectionEvaluationDto> athletes;
  final List<DirectionEvaluationThrowDto> throws;

  /// Mano de la evaluación: una (derecha / izquierda) o ambas (simultánea).
  final EvaluationHandSetup handSetup;

  const ActiveDirectionEvaluation({
    required this.assessDirectionId,
    required this.evaluationDate,
    required this.description,
    required this.state,
    required this.teamId,
    required this.teamName,
    required this.createdByCoachId,
    required this.createdByCoachName,
    required this.createdByCoachEmail,
    this.createdAt,
    this.updatedAt,
    this.athletes = const [],
    this.throws = const [],
    this.handSetup = const EvaluationHandSetup(hand: null),
  });

  factory ActiveDirectionEvaluation.fromJson(Map<String, dynamic> json) {
    return ActiveDirectionEvaluation(
      assessDirectionId: json['assessDirectionId'] as String? ?? '',
      evaluationDate: json['evaluationDate'] as String? ?? '',
      description: json['description'] as String? ?? '',
      state: json['state'] as String? ?? '',
      teamId: json['teamId'] as String? ?? '',
      teamName: json['teamName'] as String? ?? '',
      createdByCoachId: json['createdByCoachId'] as String? ?? '',
      createdByCoachName: json['createdByCoachName'] as String? ?? '',
      createdByCoachEmail: json['createdByCoachEmail'] as String? ?? '',
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
      handSetup: EvaluationHandSetup.fromApi(json['handMode'], json['hand']),
      athletes: (json['athletes'] as List?)
              ?.map((a) => AthleteInDirectionEvaluationDto.fromJson(
                  a as Map<String, dynamic>))
              .toList() ??
          [],
      throws: (json['throws'] as List?)
              ?.map((t) => DirectionEvaluationThrowDto.fromJson(
                  t as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() => {
        'assessDirectionId': assessDirectionId,
        'evaluationDate': evaluationDate,
        'description': description,
        'state': state,
        'teamId': teamId,
        'teamName': teamName,
        'createdByCoachId': createdByCoachId,
        'createdByCoachName': createdByCoachName,
        'createdByCoachEmail': createdByCoachEmail,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'athletes': athletes.map((a) => a.toJson()).toList(),
        'throws': throws.map((t) => t.toJson()).toList(),
      };

  /// Número de lanzamientos ya completados.
  int get completedThrowsCount => throws.length;
}

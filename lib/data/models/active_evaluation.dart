import 'evaluation_hands.dart';

class ActiveEvaluationAthlete {
  final String athleteId;
  final String athleteName;
  final String athleteEmail;
  final String coachId;
  final String coachName;

  ActiveEvaluationAthlete({
    required this.athleteId,
    required this.athleteName,
    required this.athleteEmail,
    required this.coachId,
    required this.coachName,
  });

  factory ActiveEvaluationAthlete.fromJson(Map<String, dynamic> json) {
    return ActiveEvaluationAthlete(
      athleteId: json['athleteId']?.toString() ?? '',
      athleteName: json['athleteName']?.toString() ?? '',
      athleteEmail: json['athleteEmail']?.toString() ?? '',
      coachId: json['coachId']?.toString() ?? '',
      coachName: json['coachName']?.toString() ?? '',
    );
  }
}

class ActiveEvaluationThrow {
  final String evaluationDetailStrengthId;
  final int boxNumber;
  final int throwOrder;
  final double targetDistance;
  final double scoreObtained;
  final String observations;
  final bool status;
  final String athleteId;
  final String athleteName;
  final String? createdAt;
  final String? updatedAt;

  /// derecha | izquierda (null = sin especificar).
  final String? hand;

  ActiveEvaluationThrow({
    required this.evaluationDetailStrengthId,
    required this.boxNumber,
    required this.throwOrder,
    required this.targetDistance,
    required this.scoreObtained,
    required this.observations,
    required this.status,
    required this.athleteId,
    required this.athleteName,
    this.createdAt,
    this.updatedAt,
    this.hand,
  });

  factory ActiveEvaluationThrow.fromJson(Map<String, dynamic> json) {
    return ActiveEvaluationThrow(
      evaluationDetailStrengthId: json['evaluationDetailStrengthId']?.toString() ?? '',
      boxNumber: (json['boxNumber'] as num?)?.toInt() ?? 0,
      throwOrder: (json['throwOrder'] as num?)?.toInt() ?? 0,
      targetDistance: (json['targetDistance'] as num?)?.toDouble() ?? 0.0,
      scoreObtained: (json['scoreObtained'] as num?)?.toDouble() ?? 0.0,
      observations: json['observations']?.toString() ?? '',
      status: json['status'] != false,
      athleteId: json['athleteId']?.toString() ?? '',
      athleteName: json['athleteName']?.toString() ?? '',
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      hand: json['hand']?.toString(),
    );
  }
}

class ActiveEvaluation {
  final String assessStrengthId;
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
  final List<ActiveEvaluationAthlete> athletes;
  final List<ActiveEvaluationThrow> throws;

  /// Mano de la evaluación: una (derecha / izquierda) o ambas (simultánea).
  final EvaluationHandSetup handSetup;

  ActiveEvaluation({
    required this.assessStrengthId,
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

  factory ActiveEvaluation.fromJson(Map<String, dynamic> json) {
    return ActiveEvaluation(
      assessStrengthId: json['assessStrengthId']?.toString() ?? '',
      evaluationDate: json['evaluationDate']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      teamId: json['teamId']?.toString() ?? '',
      teamName: json['teamName']?.toString() ?? '',
      createdByCoachId: json['createdByCoachId']?.toString() ?? '',
      createdByCoachName: json['createdByCoachName']?.toString() ?? '',
      createdByCoachEmail: json['createdByCoachEmail']?.toString() ?? '',
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      handSetup: EvaluationHandSetup.fromApi(json['handMode'], json['hand']),
      athletes: (json['athletes'] as List?)
              ?.map((a) => ActiveEvaluationAthlete.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
      throws: (json['throws'] as List?)
              ?.map((t) => ActiveEvaluationThrow.fromJson(t as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  /// Número de lanzamientos ya completados.
  int get completedThrowsCount => throws.length;
}

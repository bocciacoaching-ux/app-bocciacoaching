import 'evaluation_hands.dart';
import 'saremas_plan.dart';

/// Modelo de una evaluación SAREMAS+ activa devuelta por la API.
///
/// Responde al endpoint GET /api/AssessSaremas/GetActiveEvaluation/{teamId}/{coachId}.
class ActiveSaremasEvaluation {
  final String saremasEvalId;
  final DateTime evaluationDate;
  final String? description;
  final String teamId;
  final String coachId;
  final String? state;
  final List<SaremasAthleteInEvaluationDto> athletes;

  /// Mano de la evaluación: una (derecha / izquierda) o ambas (simultánea).
  final EvaluationHandSetup handSetup;

  /// Diseño de la prueba (lanzamientos y rúbricas). Estándar en evaluaciones anteriores.
  final SaremasPlan? plan;
  final String? templateId;
  final String? templateName;

  const ActiveSaremasEvaluation({
    required this.saremasEvalId,
    required this.evaluationDate,
    this.description,
    required this.teamId,
    required this.coachId,
    this.state,
    this.athletes = const [],
    this.handSetup = const EvaluationHandSetup(hand: null),
    this.plan,
    this.templateId,
    this.templateName,
  });

  /// Lanzamientos registrados (todas las manos).
  int get completedThrowsCount => athletes.fold<int>(0, (s, a) => s + a.throws_.length);

  /// Atleta evaluado (SAREMAS+ es individual).
  String get athleteName => athletes.isEmpty ? '' : (athletes.first.name ?? '');

  factory ActiveSaremasEvaluation.fromJson(Map<String, dynamic> json) {
    // La API devuelve los lanzamientos al nivel de la evaluación: se reparten por atleta.
    final topThrows = (json['throws'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return ActiveSaremasEvaluation(
      saremasEvalId: (json['saremasEvalId'] ?? json['saremasEvaluationId'] ?? '').toString(),
      evaluationDate: DateTime.parse(json['evaluationDate'] as String),
      description: json['description'] as String?,
      teamId: json['teamId'] as String,
      coachId: json['coachId'] as String,
      state: json['state'] as String?,
      handSetup: EvaluationHandSetup.fromApi(json['handMode'], json['hand']),
      plan: json['plan'] is Map<String, dynamic> ? SaremasPlan.fromJson(json['plan'] as Map<String, dynamic>) : null,
      templateId: json['templateId']?.toString(),
      templateName: json['templateName']?.toString(),
      athletes: (json['athletes'] as List<dynamic>?)
              ?.map((e) {
                final a = Map<String, dynamic>.from(e as Map);
                if (a['throws'] == null) {
                  a['throws'] = topThrows.where((t) => t['athleteId']?.toString() == a['athleteId']?.toString()).toList();
                }
                return SaremasAthleteInEvaluationDto.fromJson(a);
              })
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() => {
        'saremasEvalId': saremasEvalId,
        'evaluationDate': evaluationDate.toIso8601String(),
        'description': description,
        'teamId': teamId,
        'coachId': coachId,
        'state': state,
        'athletes': athletes.map((a) => a.toJson()).toList(),
      };
}

/// Atleta dentro de una evaluación SAREMAS+ activa.
class SaremasAthleteInEvaluationDto {
  final String athleteId;
  final String? name;
  final List<SaremasThrowApiDto> throws_;

  const SaremasAthleteInEvaluationDto({
    required this.athleteId,
    this.name,
    this.throws_ = const [],
  });

  factory SaremasAthleteInEvaluationDto.fromJson(Map<String, dynamic> json) {
    return SaremasAthleteInEvaluationDto(
      athleteId: json['athleteId'].toString(),
      name: (json['name'] ?? json['athleteName']) as String?,
      throws_: (json['throws'] as List<dynamic>?)
              ?.map((e) =>
                  SaremasThrowApiDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() => {
        'athleteId': athleteId,
        'name': name,
        'throws': throws_.map((t) => t.toJson()).toList(),
      };
}

/// Lanzamiento SAREMAS+ tal como lo devuelve la API.
class SaremasThrowApiDto {
  final String? saremasThrowId;
  final int throwNumber;
  final String? diagonal;
  final String? technicalComponent;

  /// Puntaje de 0 a 5: el exacto si se guardó, o el entero de las evaluaciones anteriores.
  final double scoreObtained;
  final String? observations;
  final String? failureTags;
  final String? status;
  final String? athleteId;
  final String? athleteName;
  final String? saremasEvalId;
  final double? whiteBallX;
  final double? whiteBallY;
  final double? colorBallX;
  final double? colorBallY;
  final double? estimatedDistance;
  final double? launchPointX;
  final double? launchPointY;
  final double? distanceToLaunchPoint;

  /// Posición de la cancha marcada para su grupo de 6 lanzamientos (metros).
  final double? positionX;
  final double? positionY;

  /// derecha | izquierda (null = sin especificar).
  final String? hand;

  const SaremasThrowApiDto({
    this.saremasThrowId,
    required this.throwNumber,
    this.diagonal,
    this.technicalComponent,
    required this.scoreObtained,
    this.observations,
    this.failureTags,
    this.status,
    this.athleteId,
    this.athleteName,
    this.saremasEvalId,
    this.whiteBallX,
    this.whiteBallY,
    this.colorBallX,
    this.colorBallY,
    this.estimatedDistance,
    this.launchPointX,
    this.launchPointY,
    this.distanceToLaunchPoint,
    this.positionX,
    this.positionY,
    this.hand,
  });

  /// Convierte el failureTags (String separado por comas) a lista.
  List<String> get failureTagsList {
    if (failureTags == null || failureTags!.isEmpty) return [];
    return failureTags!.split(',').map((e) => e.trim()).toList();
  }

  factory SaremasThrowApiDto.fromJson(Map<String, dynamic> json) {
    return SaremasThrowApiDto(
      saremasThrowId: json['saremasThrowId'] as String?,
      throwNumber: json['throwNumber'] as int? ?? 0,
      diagonal: json['diagonal'] as String?,
      technicalComponent: json['technicalComponent'] as String?,
      scoreObtained: ((json['scoreValue'] ?? json['scoreObtained']) as num?)?.toDouble() ?? 0,
      observations: json['observations'] as String?,
      failureTags: json['failureTags'] as String?,
      status: json['status']?.toString(),
      athleteId: json['athleteId'] as String?,
      athleteName: json['athleteName'] as String?,
      saremasEvalId: json['saremasEvalId'] as String?,
      whiteBallX: (json['whiteBallX'] as num?)?.toDouble(),
      whiteBallY: (json['whiteBallY'] as num?)?.toDouble(),
      colorBallX: (json['colorBallX'] as num?)?.toDouble(),
      colorBallY: (json['colorBallY'] as num?)?.toDouble(),
      estimatedDistance: (json['estimatedDistance'] as num?)?.toDouble(),
      launchPointX: (json['launchPointX'] as num?)?.toDouble(),
      launchPointY: (json['launchPointY'] as num?)?.toDouble(),
      distanceToLaunchPoint:
          (json['distanceToLaunchPoint'] as num?)?.toDouble(),
      positionX: (json['positionX'] as num?)?.toDouble(),
      positionY: (json['positionY'] as num?)?.toDouble(),
      hand: json['hand'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'saremasThrowId': saremasThrowId,
        'throwNumber': throwNumber,
        'diagonal': diagonal,
        'technicalComponent': technicalComponent,
        'scoreObtained': scoreObtained,
        'observations': observations,
        'failureTags': failureTags,
        'status': status,
        'athleteId': athleteId,
        'athleteName': athleteName,
        'saremasEvalId': saremasEvalId,
        'whiteBallX': whiteBallX,
        'whiteBallY': whiteBallY,
        'colorBallX': colorBallX,
        'colorBallY': colorBallY,
        'estimatedDistance': estimatedDistance,
        'launchPointX': launchPointX,
        'launchPointY': launchPointY,
        'distanceToLaunchPoint': distanceToLaunchPoint,
        'positionX': positionX,
        'positionY': positionY,
      };
}

import 'package:get/get.dart';
import 'dart:convert';
import '../network/http_logger.dart';
import '../offline/offline_outbox.dart';
import '../constants/app_config.dart';
import '../../data/models/active_saremas_evaluation.dart';
import '../../data/models/saremas_evaluation_summary.dart';
import '../../data/models/saremas_evaluation_details.dart';
import '../../data/models/saremas_statistics.dart';
import '../../data/models/saremas_athlete_history.dart';

class AssessSaremasService {
  final String _base = AppConfig.baseUrl;

  // POST /api/AssessSaremas/AddEvaluation
  Future<Map<String, dynamic>?> addEvaluation({
    required String description,
    required String teamId,
    required String coachId,
    // Modalidad de mano: 'una' (con [hand]) o 'elegir' (ambas, se elige en cada lanzamiento).
    String? handMode,
    String? hand,
    // Prueba diseñada: id de la plantilla (null = estándar) y su diseño.
    String? templateId,
    Map<String, dynamic>? plan,
  }) async {
    // Sin conexión, la evaluación arranca con un id temporal y todo se guarda
    // en el teléfono (OfflineOutbox) hasta que vuelva la señal.
    final tempId = OfflineOutbox.newTempId();
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessSaremas/AddEvaluation',
        body: {
          'description': description,
          'teamId': teamId,
          'coachId': coachId,
          if (handMode != null) 'handMode': handMode,
          if (hand != null) 'hand': hand,
          if (templateId != null) 'templateId': templateId,
          if (plan != null) 'plan': plan,
        },
        groupId: tempId,
        label: 'assessSaremas.saremas'.trParams({'a': '$description'}),
        captureTempId: tempId,
        captureKeys: const ['saremasEvaluationId', 'saremasEvalId'],
      );
      if (response == null) {
        return {
          'data': {'saremasEvaluationId': tempId},
          'offline': true,
        };
      }
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /api/AssessSaremas/AthletesToEvaluated
  Future<Map<String, dynamic>?> addAthleteToEvaluation({
    required String coachId,
    required String athleteId,
    required String saremasEvalId,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessSaremas/AthletesToEvaluated',
        body: {
          'coachId': coachId,
          'athleteId': athleteId,
          'saremasEvalId': saremasEvalId,
        },
        groupId: saremasEvalId,
        label: 'assessSaremas.saremasAtletas'.tr,
      );
      if (response == null) return const {'offline': true};
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /api/AssessSaremas/AddDetailsToEvaluation
  Future<Map<String, dynamic>?> addDetailsToEvaluation({
    required int throwNumber,
    String? diagonal,
    String? technicalComponent,
    required double scoreObtained,
    String? observations,
    String? failureTags,
    // La API lo espera como verdadero/falso: con un texto rechaza el lanzamiento.
    bool status = true,
    required String athleteId,
    required String saremasEvalId,
    double? whiteBallX,
    double? whiteBallY,
    double? colorBallX,
    double? colorBallY,
    double? estimatedDistance,
    double? launchPointX,
    double? launchPointY,
    double? distanceToLaunchPoint,
    double? positionX,
    double? positionY,
    String? hand,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessSaremas/AddDetailsToEvaluation',
        groupId: saremasEvalId,
        label: 'assessSaremas.saremasLanzamientos'.tr,
        body: {
          'throwNumber': throwNumber,
          'diagonal': diagonal,
          'technicalComponent': technicalComponent,
          // El entero lo usan las versiones anteriores de la API; el exacto va aparte.
          'scoreObtained': scoreObtained.round(),
          'scoreValue': scoreObtained,
          'observations': observations,
          'failureTags': failureTags,
          'status': status,
          'athleteId': athleteId,
          'saremasEvalId': saremasEvalId,
          'whiteBallX': whiteBallX,
          'whiteBallY': whiteBallY,
          'colorBallX': colorBallX,
          'colorBallY': colorBallY,
          'estimatedDistance': estimatedDistance,
          'launchPointX': launchPointX,
          'launchPointY': launchPointY,
          'distanceToLaunchPoint': distanceToLaunchPoint,
          if (positionX != null) 'positionX': positionX,
          if (positionY != null) 'positionY': positionY,
          if (hand != null) 'hand': hand,
        },
      );
      if (response == null) return const {'offline': true};
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessSaremas/GetActiveEvaluation/{teamId}/{coachId}
  Future<ActiveSaremasEvaluation?> getActiveEvaluation(
      String teamId, String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse(
            '$_base/AssessSaremas/GetActiveEvaluation/$teamId/$coachId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] != null) {
          return ActiveSaremasEvaluation.fromJson(
              body['data'] as Map<String, dynamic>);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // PUT /api/AssessSaremas/UpdateState
  Future<Map<String, dynamic>?> updateState({
    required String saremasEvalId,
    required DateTime evaluationDate,
    String? description,
    required String teamId,
    String? state,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'PUT',
        path: '/AssessSaremas/UpdateState',
        body: {
          'saremasEvalId': saremasEvalId,
          'evaluationDate': evaluationDate.toIso8601String(),
          'description': description,
          'teamId': teamId,
          'state': state,
        },
        groupId: saremasEvalId,
        label: 'assessSaremas.saremasCierre'.tr,
      );
      if (response == null) return const {'offline': true};
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /api/AssessSaremas/Cancel
  Future<Map<String, dynamic>?> cancel({
    required String saremasEvalId,
    required String coachId,
    String? reason,
  }) async {
    // Una evaluación que solo existe en el teléfono se descarta de la cola.
    if (OfflineOutbox.isTempId(saremasEvalId)) {
      await OfflineOutbox.instance.discardGroup(saremasEvalId);
      return const {'offline': true};
    }
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/AssessSaremas/Cancel'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'saremasEvalId': saremasEvalId,
          'coachId': coachId,
          'reason': reason,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessSaremas/GetTeamEvaluations/{teamId}
  Future<List<SaremasEvaluationSummaryDto>?> getTeamEvaluations(
      String teamId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessSaremas/GetTeamEvaluations/$teamId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) => SaremasEvaluationSummaryDto.fromJson(
                  e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessSaremas/GetEvaluationDetails/{saremasEvalId}
  Future<SaremasEvaluationDetailsDto?> getEvaluationDetails(
      String saremasEvalId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse(
            '$_base/AssessSaremas/GetEvaluationDetails/$saremasEvalId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] != null) {
          return SaremasEvaluationDetailsDto.fromJson(
              body['data'] as Map<String, dynamic>);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessSaremas/GetEvaluationStatistics/{saremasEvalId}
  Future<List<SaremasStatisticsDto>?> getEvaluationStatistics(
      String saremasEvalId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse(
            '$_base/AssessSaremas/GetEvaluationStatistics/$saremasEvalId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) => SaremasStatisticsDto.fromJson(
                  e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessSaremas/GetAthleteHistory/{athleteId}
  Future<SaremasAthleteHistoryDto?> getAthleteHistory(String athleteId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessSaremas/GetAthleteHistory/$athleteId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] != null) {
          return SaremasAthleteHistoryDto.fromJson(
              body['data'] as Map<String, dynamic>);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessSaremas/CoachHasEvaluations/{coachId}
  Future<Map<String, dynamic>?> coachHasEvaluations(String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessSaremas/CoachHasEvaluations/$coachId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

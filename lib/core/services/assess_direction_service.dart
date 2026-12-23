import 'package:get/get.dart';
import 'dart:convert';
import '../network/http_logger.dart';
import '../offline/offline_outbox.dart';
import '../constants/app_config.dart';
import '../../data/models/active_direction_evaluation.dart';
import '../../data/models/direction_evaluation.dart';
import '../../data/models/direction_statistics.dart';

class AssessDirectionService {
  final String _base = AppConfig.baseUrl;

  // POST /api/AssessDirection/AddEvaluation
  Future<Map<String, dynamic>?> addEvaluation({
    required String description,
    required String teamId,
    required String coachId,
    // Modalidad de mano: 'una' (con [hand]) o 'ambas' (simultánea).
    String? handMode,
    String? hand,
  }) async {
    // Sin conexión, la evaluación arranca con un id temporal y todo se guarda
    // en el teléfono (OfflineOutbox) hasta que vuelva la señal.
    final tempId = OfflineOutbox.newTempId();
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessDirection/AddEvaluation',
        body: {
          'description': description,
          'teamId': teamId,
          'coachId': coachId,
          if (handMode != null) 'handMode': handMode,
          if (hand != null) 'hand': hand,
        },
        groupId: tempId,
        label: 'assessDirection.direccion'.trParams({'a': '$description'}),
        captureTempId: tempId,
        captureKeys: const ['assessDirectionId', 'id'],
      );
      if (response == null) {
        return {
          'data': {'assessDirectionId': tempId},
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

  // POST /api/AssessDirection/AthletesToEvaluated
  Future<Map<String, dynamic>?> addAthleteToEvaluation({
    required String coachId,
    required String athleteId,
    required String assessDirectionId,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessDirection/AthletesToEvaluated',
        body: {
          'coachId': coachId,
          'athleteId': athleteId,
          'assessDirectionId': assessDirectionId,
        },
        groupId: assessDirectionId,
        label: 'assessDirection.direccionAtletas'.tr,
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

  // POST /api/AssessDirection/AddDetailsToEvaluation
  Future<bool?> addDetailsToEvaluation({
    required int boxNumber,
    required int throwOrder,
    double? targetDistance,
    double? scoreObtained,
    String? observations,
    required bool status,
    required String athleteId,
    required String assessDirectionId,
    required double coordinateX,
    required double coordinateY,
    required bool deviatedRight,
    required bool deviatedLeft,
    bool isStrength = false,
    bool isCadence = false,
    bool isDirection = false,
    bool isTrajectory = false,
    String? hand,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessDirection/AddDetailsToEvaluation',
        groupId: assessDirectionId,
        label: 'assessDirection.direccionLanzamientos'.tr,
        body: {
          'boxNumber': boxNumber,
          'throwOrder': throwOrder,
          'targetDistance': targetDistance,
          'scoreObtained': scoreObtained,
          'observations': observations,
          'status': status,
          'athleteId': athleteId,
          'assessDirectionId': assessDirectionId,
          'coordinateX': coordinateX,
          'coordinateY': coordinateY,
          'deviatedRight': deviatedRight,
          'deviatedLeft': deviatedLeft,
          'isStrength': isStrength,
          'isCadence': isCadence,
          'isDirection': isDirection,
          'isTrajectory': isTrajectory,
          if (hand != null) 'hand': hand,
        },
      );
      if (response == null) return true;
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is bool) return decoded;
        return null;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessDirection/GetActiveEvaluation/{teamId}/{coachId}
  Future<ActiveDirectionEvaluation?> getActiveEvaluation(
      String teamId, String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse(
            '$_base/AssessDirection/GetActiveEvaluation/$teamId/$coachId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] != null) {
          return ActiveDirectionEvaluation.fromJson(
              body['data'] as Map<String, dynamic>);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessDirection/DebugEvaluations/{teamId}
  Future<void> debugEvaluations(String teamId) async {
    try {
      await HttpLogger.get(
        Uri.parse('$_base/AssessDirection/DebugEvaluations/$teamId'),
      );
    } catch (_) {
      // debug endpoint
    }
  }

  // PUT /api/AssessDirection/UpdateState
  Future<Map<String, dynamic>?> updateState({
    required String id,
    required DateTime evaluationDate,
    String? description,
    required String teamId,
    String? state,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'PUT',
        path: '/AssessDirection/UpdateState',
        groupId: id,
        label: 'assessDirection.direccionCierre'.tr,
        body: {
          'id': id,
          'evaluationDate': evaluationDate.toIso8601String(),
          'description': description,
          'teamId': teamId,
          'state': state,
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

  // POST /api/AssessDirection/Cancel
  Future<Map<String, dynamic>?> cancel({
    required String assessDirectionId,
    required String coachId,
    String? reason,
  }) async {
    // Una evaluación que solo existe en el teléfono se descarta de la cola.
    if (OfflineOutbox.isTempId(assessDirectionId)) {
      await OfflineOutbox.instance.discardGroup(assessDirectionId);
      return const {'offline': true};
    }
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/AssessDirection/Cancel'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'assessDirectionId': assessDirectionId,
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

  // GET /api/AssessDirection/GetTeamEvaluations/{teamId}
  Future<List<DirectionEvaluationSummaryDto>?> getTeamEvaluations(
      String teamId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessDirection/GetTeamEvaluations/$teamId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) => DirectionEvaluationSummaryDto.fromJson(
                  e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessDirection/GetEvaluationStatistics/{assessDirectionId}
  Future<List<DirectionAthleteStatisticsDto>?> getEvaluationStatistics(
      String assessDirectionId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse(
            '$_base/AssessDirection/GetEvaluationStatistics/$assessDirectionId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) => DirectionAthleteStatisticsDto.fromJson(
                  e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessDirection/GetEvaluationDetails/{assessDirectionId}
  Future<DirectionEvaluationDetailsDto?> getEvaluationDetails(
      String assessDirectionId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse(
            '$_base/AssessDirection/GetEvaluationDetails/$assessDirectionId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] != null) {
          return DirectionEvaluationDetailsDto.fromJson(
              body['data'] as Map<String, dynamic>);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessDirection/CoachHasEvaluations/{coachId}
  Future<Map<String, dynamic>?> coachHasEvaluations(String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessDirection/CoachHasEvaluations/$coachId'),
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

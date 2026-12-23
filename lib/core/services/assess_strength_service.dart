import 'package:get/get.dart';
import 'dart:convert';
import '../network/http_logger.dart';
import '../offline/offline_outbox.dart';
import '../constants/app_config.dart';

class AssessStrengthService {
  final String _base = AppConfig.baseUrl;

  // POST /api/AssessStrength/AddEvaluation
  Future<Map<String, dynamic>?> addEvaluation({
    required String description,
    required String teamId,
    required String coachId,
    // Modalidad de mano: 'una' (con [hand]) o 'ambas' (simultánea).
    String? handMode,
    String? hand,
  }) async {
    // Sin conexión, la evaluación arranca igual con un id temporal: todo se
    // guarda en el teléfono (OfflineOutbox) y se envía al volver la señal.
    final tempId = OfflineOutbox.newTempId();
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessStrength/AddEvaluation',
        body: {
          'description': description,
          'teamId': teamId,
          'coachId': coachId,
          if (handMode != null) 'handMode': handMode,
          if (hand != null) 'hand': hand,
        },
        groupId: tempId,
        label: 'assessStrength.fuerza'.trParams({'a': '$description'}),
        captureTempId: tempId,
        captureKeys: const ['assessStrengthId'],
      );
      if (response == null) {
        return {
          'data': {'assessStrengthId': tempId},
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

  /// POST /api/AssessStrength/Import — carga una evaluación hecha a mano (Excel).
  /// Devuelve (ok, mensaje). El mensaje viene de la API cuando la rechaza.
  Future<(bool, String)> importEvaluation({
    required String teamId,
    required String athleteId,
    required DateTime evaluationDate,
    required List<Map<String, dynamic>> throws,
    String? hand,
    String? fileName,
  }) async {
    try {
      final d = evaluationDate;
      final day = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final response = await HttpLogger.post(
        Uri.parse('$_base/AssessStrength/Import'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'teamId': teamId,
          'athleteId': athleteId,
          'evaluationDate': day,
          if (hand != null) 'hand': hand,
          if (fileName != null) 'fileName': fileName,
          'throws': throws,
        }),
      );
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      final message = body is Map ? (body['message'] as String?) : null;
      if (response.statusCode == 200 && body is Map && body['success'] == true) {
        return (true, message ?? 'assessStrength.evaluacionImportada'.tr);
      }
      if (response.statusCode == 403) return (false, 'assessStrength.noTienesPermisoPara'.tr);
      return (false, message ?? 'assessStrength.noPudoImportarEvaluacion'.tr);
    } catch (_) {
      return (false, 'assessStrength.noPudoConectarRevisa'.tr);
    }
  }

  // POST /api/AssessStrength/AthletesToEvaluated
  Future<List<dynamic>?> addAthleteToEvaluation({
    required String coachId,
    required String athleteId,
    required String assessStrengthId,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessStrength/AthletesToEvaluated',
        body: {
          'coachId': coachId,
          'athleteId': athleteId,
          'assessStrengthId': assessStrengthId,
        },
        groupId: assessStrengthId,
        label: 'assessStrength.fuerzaAtletas'.tr,
      );
      if (response == null) return const [];
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as List<dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /api/AssessStrength/AddDeatilsToEvaluation
  Future<List<dynamic>?> addDetailsToEvaluation({
    required int boxNumber,
    required int throwOrder,
    double? targetDistance,
    double? scoreObtained,
    String? observations,
    required bool status,
    required String athleteId,
    required String assessStrengthId,
    double? coordinateX,
    double? coordinateY,
    bool isStrength = false,
    bool isCadence = false,
    bool isDirection = false,
    bool isTrajectory = false,
    String? hand,
  }) async {
    try {
      final response = await OfflineOutbox.instance.sendOrQueue(
        method: 'POST',
        path: '/AssessStrength/AddDeatilsToEvaluation',
        groupId: assessStrengthId,
        label: 'assessStrength.fuerzaLanzamientos'.tr,
        body: {
          'boxNumber': boxNumber,
          'throwOrder': throwOrder,
          'targetDistance': targetDistance,
          'scoreObtained': scoreObtained,
          'observations': observations,
          'status': status,
          'athleteId': athleteId,
          'assessStrengthId': assessStrengthId,
          'coordinateX': coordinateX,
          'coordinateY': coordinateY,
          'isStrength': isStrength,
          'isCadence': isCadence,
          'isDirection': isDirection,
          'isTrajectory': isTrajectory,
          if (hand != null) 'hand': hand,
        },
      );
      if (response == null) return const [];
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as List<dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessStrength/GetActiveEvaluation/{teamId}/{coachId}
  Future<Map<String, dynamic>?> getActiveEvaluation(String teamId, String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessStrength/GetActiveEvaluation/$teamId/$coachId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // PUT /api/AssessStrength/UpdateState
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
        path: '/AssessStrength/UpdateState',
        body: {
          'id': id,
          'evaluationDate': evaluationDate.toIso8601String(),
          'description': description,
          'teamId': teamId,
          'state': state,
        },
        groupId: id,
        label: 'assessStrength.fuerzaCierre'.tr,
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

  // POST /api/AssessStrength/Cancel
  Future<Map<String, dynamic>?> cancel({
    required String assessStrengthId,
    required String coachId,
    String? reason,
  }) async {
    // Una evaluación que solo existe en el teléfono se descarta de la cola.
    if (OfflineOutbox.isTempId(assessStrengthId)) {
      await OfflineOutbox.instance.discardGroup(assessStrengthId);
      return const {'offline': true};
    }
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/AssessStrength/Cancel'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'assessStrengthId': assessStrengthId,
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

  // GET /api/AssessStrength/DebugEvaluations/{teamId}
  Future<void> debugEvaluations(String teamId) async {
    try {
      await HttpLogger.get(
        Uri.parse('$_base/AssessStrength/DebugEvaluations/$teamId'),
      );
    } catch (_) {
      // debug endpoint
    }
  }

  // GET /api/AssessStrength/GetTeamEvaluations/{teamId}
  Future<Map<String, dynamic>?> getTeamEvaluations(String teamId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessStrength/GetTeamEvaluations/$teamId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessStrength/GetEvaluationStatistics/{assessStrengthId}
  Future<Map<String, dynamic>?> getEvaluationStatistics(String assessStrengthId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessStrength/GetEvaluationStatistics/$assessStrengthId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessStrength/GetEvaluationDetails/{assessStrengthId}
  Future<Map<String, dynamic>?> getEvaluationDetails(String assessStrengthId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessStrength/GetEvaluationDetails/$assessStrengthId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /api/AssessStrength/CoachHasEvaluations/{coachId}
  Future<Map<String, dynamic>?> coachHasEvaluations(String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/AssessStrength/CoachHasEvaluations/$coachId'),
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

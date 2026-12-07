import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../network/http_logger.dart';
import '../constants/app_config.dart';
import '../../data/models/macrocycle.dart';
import '../../data/models/macrocycle_summary.dart';

/// Servicio HTTP para el controlador Macrocycle del backend.
///
/// Endpoints alineados al swagger v1 de BocciaCoaching API.
/// Todos los macrocycleId son **String** en la API.
class MacrocycleService {
  final String _base = AppConfig.baseUrl;

  // ─── POST /api/Macrocycle/Create ────────────────────────────────
  /// Crea un macrociclo completo (con events, mesocycles, microcycles).
  /// Retorna MacrocycleResponseDtoResponseContract.
  Future<Map<String, dynamic>?> create({
    required String athleteId,
    String? athleteName,
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    String? notes,
    required String coachId,
    required String teamId,
    List<Map<String, dynamic>>? events,
    List<Map<String, dynamic>>? mesocycles,
    List<Map<String, dynamic>>? microcycles,
    String? planningModel,
  }) async {
    try {
      final body = {
        if (planningModel != null) 'planningModel': planningModel,
        'athleteId': athleteId,
        'athleteName': athleteName,
        'name': name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'notes': notes,
        'coachId': coachId,
        'teamId': teamId,
        if (events != null) 'events': events,
        if (mesocycles != null) 'mesocycles': mesocycles,
        if (microcycles != null) 'microcycles': microcycles,
      };
      final response = await HttpLogger.post(
        Uri.parse('$_base/Macrocycle/Create'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      debugPrint('[MacrocycleService] Create error: $e');
      return null;
    }
  }

  // ─── GET /api/Macrocycle/GetByAthlete/{athleteId} ───────────────
  /// Retorna MacrocycleSummaryDtoListResponseContract.
  Future<List<MacrocycleSummaryDto>?> getByAthlete(String athleteId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/Macrocycle/GetByAthlete/$athleteId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) =>
                  MacrocycleSummaryDto.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── GET /api/Macrocycle/GetByTeam/{teamId} ─────────────────────
  /// Retorna MacrocycleSummaryDtoListResponseContract.
  Future<List<MacrocycleSummaryDto>?> getByTeam(String teamId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/Macrocycle/GetByTeam/$teamId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) =>
                  MacrocycleSummaryDto.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── GET /api/Macrocycle/GetById/{macrocycleId} ─────────────────
  /// macrocycleId es String. Retorna MacrocycleResponseDtoResponseContract.
  Future<Macrocycle?> getById(String macrocycleId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/Macrocycle/GetById/$macrocycleId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] != null) {
          return Macrocycle.fromJson(body['data'] as Map<String, dynamic>);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── GET /api/Macrocycle/GetTeamOverview/{teamId} ───────────────
  /// Lista liviana del equipo: datos generales, eventos, etapas y conteos de
  /// mesociclos y semanas (sin semanas ni días). Devuelve `null` si la API
  /// no responde y una lista vacía si el endpoint no existe (API anterior).
  Future<({List<Macrocycle>? items, bool unsupported})> getTeamOverview(String teamId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/Macrocycle/GetTeamOverview/$teamId'),
        showErrorNotices: false,
      );
      if (response.statusCode == 404 || response.statusCode == 405) {
        return (items: null, unsupported: true);
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (
            items: (body['data'] as List)
                .whereType<Map<String, dynamic>>()
                .map(Macrocycle.fromJson)
                .toList(),
            unsupported: false,
          );
        }
      }
      return (items: null, unsupported: false);
    } catch (e) {
      debugPrint('[MacrocycleService] GetTeamOverview error: $e');
      return (items: null, unsupported: false);
    }
  }

  // ─── PUT /api/Macrocycle/ChangePlanningModel ────────────────────
  /// Replanifica con "bloques" (ATR) o "clasico". Retorna el macrociclo completo.
  Future<Map<String, dynamic>?> changePlanningModel({
    required String macrocycleId,
    required String planningModel,
  }) =>
      _put('ChangePlanningModel', {
        'macrocycleId': macrocycleId,
        'planningModel': planningModel,
      });

  // ─── PUT /api/Macrocycle/Update ─────────────────────────────────
  /// Actualiza un macrociclo (UpdateMacrocycleDto).
  /// macrocycleId es String. Puede incluir events.
  Future<Map<String, dynamic>?> update({
    required String macrocycleId,
    required String athleteId,
    String? athleteName,
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    String? notes,
    required String coachId,
    required String teamId,
  }) async {
    try {
      final response = await HttpLogger.put(
        Uri.parse('$_base/Macrocycle/Update'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'macrocycleId': macrocycleId,
          'athleteId': athleteId,
          'athleteName': athleteName,
          'name': name,
          'startDate': startDate.toIso8601String(),
          'endDate': endDate.toIso8601String(),
          'notes': notes,
          'coachId': coachId,
          'teamId': teamId,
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

  // ─── DELETE /api/Macrocycle/Delete/{macrocycleId} ────────────────
  /// macrocycleId es String. Retorna BooleanResponseContract.
  Future<Map<String, dynamic>?> delete(String macrocycleId) async {
    try {
      final response = await HttpLogger.delete(
        Uri.parse('$_base/Macrocycle/Delete/$macrocycleId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── POST /api/Macrocycle/AddEvent ──────────────────────────────
  /// AddMacrocycleEventDto — macrocycleId es String.
  /// Retorna MacrocycleResponseDtoResponseContract.
  Future<Map<String, dynamic>?> addEvent({
    required String macrocycleId,
    required String name,
    required String type,
    required DateTime startDate,
    required DateTime endDate,
    String? location,
    String? placeCode,
    String? notes,
    String? level,
  }) async {
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/Macrocycle/AddEvent'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'macrocycleId': macrocycleId,
          'name': name,
          'type': type,
          'level': level,
          'startDate': startDate.toIso8601String(),
          'endDate': endDate.toIso8601String(),
          'location': location,
          'placeCode': placeCode,
          'notes': notes,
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

  // ─── PUT /api/Macrocycle/UpdateEvent ────────────────────────────
  /// UpdateMacrocycleEventDto — macrocycleEventId y macrocycleId son String.
  /// Retorna MacrocycleResponseDtoResponseContract.
  Future<Map<String, dynamic>?> updateEvent({
    required String macrocycleEventId,
    required String macrocycleId,
    required String name,
    required String type,
    required DateTime startDate,
    required DateTime endDate,
    String? location,
    String? placeCode,
    String? notes,
    String? level,
  }) async {
    try {
      final response = await HttpLogger.put(
        Uri.parse('$_base/Macrocycle/UpdateEvent'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'macrocycleEventId': macrocycleEventId,
          'macrocycleId': macrocycleId,
          'name': name,
          'type': type,
          'level': level,
          'startDate': startDate.toIso8601String(),
          'endDate': endDate.toIso8601String(),
          'location': location,
          'placeCode': placeCode,
          'notes': notes,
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

  // ─── DELETE /api/Macrocycle/DeleteEvent/{eventId} ────────────────
  /// eventId es String. Retorna MacrocycleResponseDtoResponseContract.
  Future<Map<String, dynamic>?> deleteEvent(String eventId) async {
    try {
      final response = await HttpLogger.delete(
        Uri.parse('$_base/Macrocycle/DeleteEvent/$eventId'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── PUT /api/Macrocycle/UpdateMicrocycle ────────────────────────
  /// UpdateMicrocycleDto — macrocycleId es String.
  /// Campos: microcycleId (int), macrocycleId (String), type, hasPeakPerformance,
  /// trainingDistribution.
  /// Retorna BooleanResponseContract.
  Future<Map<String, dynamic>?> updateMicrocycle({
    required String microcycleId,
    required String macrocycleId,
    String? type,
    bool? hasPeakPerformance,
    Map<String, dynamic>? trainingDistribution,
    String? microcycleTypeId,
  }) async {
    try {
      final response = await HttpLogger.put(
        Uri.parse('$_base/Macrocycle/UpdateMicrocycle'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'microcycleId': microcycleId,
          'macrocycleId': macrocycleId,
          if (type != null) 'type': type,
          if (hasPeakPerformance != null)
            'hasPeakPerformance': hasPeakPerformance,
          if (trainingDistribution != null)
            'trainingDistribution': trainingDistribution,
          if (microcycleTypeId != null) 'microcycleTypeId': microcycleTypeId,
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

  // ─── PUT /api/Macrocycle/UpdatePeriod ────────────────────────────
  /// Cambia nombre o tipo de una etapa. Retorna el macrociclo completo.
  Future<Map<String, dynamic>?> updatePeriod({
    required String macrocyclePeriodId,
    String? name,
    String? type,
  }) =>
      _put('UpdatePeriod', {
        'macrocyclePeriodId': macrocyclePeriodId,
        if (name != null) 'name': name,
        if (type != null) 'type': type,
      });

  // ─── PUT /api/Macrocycle/UpdateMesocycle ─────────────────────────
  /// Cambia nombre, tipo u objetivo de un mesociclo.
  Future<Map<String, dynamic>?> updateMesocycle({
    required String mesocycleId,
    String? name,
    String? type,
    String? objective,
  }) =>
      _put('UpdateMesocycle', {
        'mesocycleId': mesocycleId,
        if (name != null) 'name': name,
        if (type != null) 'type': type,
        if (objective != null) 'objective': objective,
      });

  Future<Map<String, dynamic>?> _put(String action, Map<String, dynamic> body) async {
    try {
      final response = await HttpLogger.put(
        Uri.parse('$_base/Macrocycle/$action'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      debugPrint('[MacrocycleService] $action error: $e');
      return null;
    }
  }

  // ─── GET /api/Macrocycle/GetCoachMacrocycles/{coachId} ──────────
  /// Retorna MacrocycleSummaryDtoListResponseContract.
  Future<List<MacrocycleSummaryDto>?> getCoachMacrocycles(String coachId) async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/Macrocycle/GetCoachMacrocycles/$coachId'),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) =>
                  MacrocycleSummaryDto.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── POST /api/Macrocycle/Duplicate/{macrocycleId} ──────────────
  /// macrocycleId es String.
  /// Body: DuplicateMacrocycleDto con newAthleteId, newAthleteName, newStartDate.
  /// Retorna MacrocycleResponseDtoResponseContract.
  Future<Map<String, dynamic>?> duplicate(
    String macrocycleId, {
    required int newAthleteId,
    String? newAthleteName,
    DateTime? newStartDate,
  }) async {
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/Macrocycle/Duplicate/$macrocycleId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'newAthleteId': newAthleteId,
          'newAthleteName': newAthleteName,
          if (newStartDate != null)
            'newStartDate': newStartDate.toIso8601String(),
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
}

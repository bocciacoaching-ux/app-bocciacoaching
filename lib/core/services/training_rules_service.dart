import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Reglas del equipo para las sesiones de entrenamiento de sus atletas.
class TeamTrainingSettings {
  final String teamId;
  final bool requireLocation;
  final String? venueName;
  final double? venueLatitude;
  final double? venueLongitude;
  final int venueRadiusMeters;
  final bool requirePhotos;
  final int minPhotos;
  final bool enforcePace;

  /// Lanzamientos por tanda por defecto (null = no dividir los ejercicios).
  final int? throwsPerSet;
  final DateTime? updatedAt;

  const TeamTrainingSettings({
    required this.teamId,
    this.requireLocation = false,
    this.venueName,
    this.venueLatitude,
    this.venueLongitude,
    this.venueRadiusMeters = 150,
    this.requirePhotos = false,
    this.minPhotos = 1,
    this.enforcePace = true,
    this.throwsPerSet,
    this.updatedAt,
  });

  bool get hasVenue => venueLatitude != null && venueLongitude != null;

  factory TeamTrainingSettings.fromJson(Map<String, dynamic> j) {
    double? d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    int i(Object? v, int def) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? def;
    return TeamTrainingSettings(
      teamId: j['teamId']?.toString() ?? '',
      requireLocation: j['requireLocation'] == true,
      venueName: j['venueName']?.toString(),
      venueLatitude: d(j['venueLatitude']),
      venueLongitude: d(j['venueLongitude']),
      venueRadiusMeters: i(j['venueRadiusMeters'], 150),
      requirePhotos: j['requirePhotos'] == true,
      minPhotos: i(j['minPhotos'], 1),
      enforcePace: j['enforcePace'] != false,
      throwsPerSet: (j['throwsPerSet'] as num?)?.toInt(),
      updatedAt: j['updatedAt'] == null ? null : DateTime.tryParse(j['updatedAt'].toString()),
    );
  }

  Map<String, dynamic> toJson() => {
        'teamId': teamId,
        'requireLocation': requireLocation,
        'venueName': venueName,
        'venueLatitude': venueLatitude,
        'venueLongitude': venueLongitude,
        'venueRadiusMeters': venueRadiusMeters,
        'requirePhotos': requirePhotos,
        'minPhotos': minPhotos,
        'enforcePace': enforcePace,
        'throwsPerSet': throwsPerSet,
      };
}

class RulesResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const RulesResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Reglas de entrenamiento del equipo (`/api/v1/teams/{id}/training-settings`) y bloques
/// de la sesión (`/api/v1/training-sessions/{id}/blocks`, `/api/v1/session-blocks/{id}`).
class TrainingRulesService {
  TrainingRulesService._();
  static final TrainingRulesService instance = TrainingRulesService._();

  String get _v1 => '${AppConfig.baseUrl}/v1';
  static const _json = {'Content-Type': 'application/json'};

  Future<RulesResult<TeamTrainingSettings>> settings(String teamId) => _call(
        () => HttpLogger.get(Uri.parse('$_v1/teams/$teamId/training-settings'), headers: _json, showErrorNotices: false),
        (d) => TeamTrainingSettings.fromJson(d as Map<String, dynamic>),
        'trainingRules.noPudieronCargarReglas'.tr,
      );

  Future<RulesResult<TeamTrainingSettings>> save(TeamTrainingSettings s) => _call(
        () => HttpLogger.put(
          Uri.parse('$_v1/teams/${s.teamId}/training-settings'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode(s.toJson()),
        ),
        (d) => TeamTrainingSettings.fromJson(d as Map<String, dynamic>),
        'trainingRules.noPudieronGuardarReglas'.tr,
      );

  /// Crea un bloque (componente) vacío al final de la sesión.
  Future<RulesResult<bool>> addBlock(String sessionId, String name) => _call(
        () => HttpLogger.post(
          Uri.parse('$_v1/training-sessions/$sessionId/blocks'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({'name': name}),
        ),
        (_) => true,
        'exerciseBank.noPudoCrearBloque'.tr,
      );

  Future<RulesResult<bool>> updateBlock(String partId, {required String name, int? order}) => _call(
        () => HttpLogger.put(
          Uri.parse('$_v1/session-blocks/$partId'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({'name': name, 'order': order}),
        ),
        (_) => true,
        'trainingRules.noPudoActualizarBloque'.tr,
      );

  Future<RulesResult<bool>> deleteBlock(String partId) => _call(
        () => HttpLogger.delete(Uri.parse('$_v1/session-blocks/$partId'), headers: _json, showErrorNotices: false),
        (_) => true,
        'exerciseBank.noPudoBorrarBloque'.tr,
      );

  Future<RulesResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return RulesResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return RulesResult(error: 'trainingRules.servidorAunNoTiene'.tr);
      }
      if (res.statusCode == 403) return RulesResult(error: message ?? 'trainingRules.noTienesPermisosPara'.tr);
      return RulesResult(error: message ?? fallback);
    } catch (_) {
      return RulesResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}

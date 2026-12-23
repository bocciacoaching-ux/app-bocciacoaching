import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/achievement.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class AchievementResult<T> {
  final T? data;
  final String? error;
  const AchievementResult({this.data, this.error});
  bool get ok => error == null;
}

/// Logros del atleta (api/v1/me/achievements) y de un atleta para su entrenador.
class AchievementService {
  AchievementService._();
  static final AchievementService instance = AchievementService._();

  String get _me => '${AppConfig.baseUrl}/v1/me/achievements';
  static const _json = {'Content-Type': 'application/json'};

  Future<AchievementResult<AchievementsSummary>> mine() => _call(
        () => HttpLogger.get(Uri.parse(_me), headers: _json, showErrorNotices: false),
        (d) => AchievementsSummary.fromJson(d as Map<String, dynamic>),
        'achievement.noPudieronCargarTus'.tr,
      );

  /// Logros de un atleta (para su entrenador; solo lectura).
  Future<AchievementResult<AchievementsSummary>> ofAthlete(String athleteId) => _call(
        () => HttpLogger.get(Uri.parse('${AppConfig.baseUrl}/v1/athletes/$athleteId/achievements'),
            headers: _json, showErrorNotices: false),
        (d) => AchievementsSummary.fromJson(d as Map<String, dynamic>),
        'achievement.noPudieronCargarLogros'.tr,
      );

  /// Medallas de varios atletas (miniaturas de perfil).
  Future<AchievementResult<List<MedalTally>>> medals(List<String> athleteIds) => _call(
        () => HttpLogger.get(
            Uri.parse('${AppConfig.baseUrl}/v1/achievements/medals')
                .replace(queryParameters: {'athleteIds': athleteIds.join(',')}),
            headers: _json,
            showErrorNotices: false),
        (d) => (d as List<dynamic>).map((e) => MedalTally.fromJson(e as Map<String, dynamic>)).toList(),
        'achievement.noPudieronCargarMedallas'.tr,
      );

  Future<AchievementResult<List<AchievementCoach>>> coaches() => _call(
        () => HttpLogger.get(Uri.parse('$_me/coaches'), headers: _json, showErrorNotices: false),
        (d) => (d as List<dynamic>).map((e) => AchievementCoach.fromJson(e as Map<String, dynamic>)).toList(),
        'achievement.noPudieronCargarTus2'.tr,
      );

  /// Equipos actuales y los usados en logros anteriores (otros equipos o clubes).
  Future<AchievementResult<List<AchievementTeam>>> teams() => _call(
        () => HttpLogger.get(Uri.parse('$_me/teams'), headers: _json, showErrorNotices: false),
        (d) => (d as List<dynamic>).map((e) => AchievementTeam.fromJson(e as Map<String, dynamic>)).toList(),
        'teamMembership.noPudieronCargarTus'.tr,
      );

  Future<AchievementResult<Achievement>> save(Achievement a) => _call(
        () => a.id == null
            ? HttpLogger.post(Uri.parse(_me), headers: _json, body: jsonEncode(a.toJson()), showErrorNotices: false)
            : HttpLogger.put(Uri.parse('$_me/${a.id}'),
                headers: _json, body: jsonEncode(a.toJson()), showErrorNotices: false),
        (d) => Achievement.fromJson(d as Map<String, dynamic>),
        'achievement.noPudoGuardarLogro'.tr,
      );

  Future<AchievementResult<bool>> delete(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_me/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'achievement.noPudoEliminarLogro'.tr,
      );

  Future<AchievementResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return AchievementResult(data: parse(body['data']));
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return AchievementResult(error: 'achievement.servidorAunNoTiene'.tr);
      }
      return AchievementResult(error: message ?? fallback);
    } catch (_) {
      return AchievementResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}

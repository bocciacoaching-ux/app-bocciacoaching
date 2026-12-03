import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/team_macrocycle.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class TeamMacroResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const TeamMacroResult({this.data, this.error, this.message});
}

/// Macrociclo general del equipo (`/api/v1/team-macrocycles`).
class TeamMacrocycleService {
  TeamMacrocycleService._();
  static final TeamMacrocycleService instance = TeamMacrocycleService._();

  String get _base => '${AppConfig.baseUrl}/v1/team-macrocycles';
  static const _json = {'Content-Type': 'application/json'};

  Future<TeamMacroResult<List<TeamMacrocycleSummary>>> list(String teamId) => _call(
        () => HttpLogger.get(Uri.parse(_base).replace(queryParameters: {'teamId': teamId}), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(TeamMacrocycleSummary.fromJson).toList(),
        'No se pudieron cargar los macrociclos generales.',
      );

  Future<TeamMacroResult<TeamMacrocycle>> get(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$id'), showErrorNotices: false),
        (d) => TeamMacrocycle.fromJson(d as Map<String, dynamic>),
        'No se pudo cargar el macrociclo general.',
      );

  Future<TeamMacroResult<TeamMacrocycle>> save(TeamMacrocycle macro, List<String> athleteIds) {
    final body = jsonEncode(macro.toSaveJson(athleteIds: athleteIds));
    return _call(
      () => macro.id == null
          ? HttpLogger.post(Uri.parse(_base), headers: _json, body: body, showErrorNotices: false)
          : HttpLogger.put(Uri.parse('$_base/${macro.id}'), headers: _json, body: body, showErrorNotices: false),
      (d) => TeamMacrocycle.fromJson(d as Map<String, dynamic>),
      'No se pudo guardar el macrociclo general.',
    );
  }

  Future<TeamMacroResult<bool>> delete(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id'), showErrorNotices: false),
        (_) => true,
        'No se pudo eliminar el macrociclo general.',
      );

  Future<TeamMacroResult<TeamMacroGenerateResult>> generate(String id) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$id/generate'), headers: _json, body: '{}', showErrorNotices: false),
        (d) => TeamMacroGenerateResult.fromJson(d as Map<String, dynamic>),
        'No se pudieron generar los macrociclos.',
      );

  Future<TeamMacroResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return TeamMacroResult(data: parse(body['data']), message: message);
      }
      if (res.statusCode == 404 && message == null || res.statusCode == 405) {
        return const TeamMacroResult(error: 'El servidor aún no tiene el macrociclo general. Despliega la API.');
      }
      return TeamMacroResult(error: message ?? fallback);
    } catch (_) {
      return const TeamMacroResult(error: 'No se pudo conectar con el servidor. Revisa tu conexión.');
    }
  }
}

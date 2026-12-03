import 'dart:convert';

import '../../data/models/team_home.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'time_zone_service.dart';

/// Resultado de pedir el resumen del equipo.
class TeamHomeResult {
  final TeamHome? data;
  final String? error;

  /// La API desplegada aún no tiene el endpoint (404/405).
  final bool unsupported;
  const TeamHomeResult({this.data, this.error, this.unsupported = false});
}

/// Inicio del entrenador: `GET /api/v1/teams/{teamId}/home` (una sola consulta).
class TeamHomeService {
  TeamHomeService._();
  static final TeamHomeService instance = TeamHomeService._();

  Future<TeamHomeResult> fetch(String teamId) async {
    try {
      final res = await HttpLogger.get(
        Uri.parse('${AppConfig.baseUrl}/v1/teams/$teamId/home'),
        headers: {'X-Time-Zone': TimeZoneService.instance.timeZone},
        showErrorNotices: false,
      );
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic> && body['data'] is Map<String, dynamic>) {
        return TeamHomeResult(data: TeamHome.fromJson(body['data'] as Map<String, dynamic>));
      }
      if (res.statusCode == 404 && (body is! Map || body['message'] == null) || res.statusCode == 405) {
        return const TeamHomeResult(unsupported: true, error: 'El servidor aún no tiene el resumen del equipo.');
      }
      final message = body is Map ? body['message']?.toString() : null;
      return TeamHomeResult(error: message ?? 'No se pudo cargar el resumen del equipo.');
    } catch (_) {
      return const TeamHomeResult(error: 'No se pudo conectar con el servidor. Revisa tu conexión.');
    }
  }
}

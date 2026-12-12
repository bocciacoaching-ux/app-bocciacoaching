import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/wellness.dart';
import '../reports/team_wellness.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_config.dart';
import '../errors/wellness_exceptions.dart';
import '../network/api_response.dart';
import '../network/http_logger.dart';
import 'time_zone_service.dart';

/// API del cuestionario diario de bienestar (`/api/v1/wellness`).
///
/// - Usa [HttpLogger], que ya anade `Authorization: Bearer` y renueva la
///   sesion ante un 401.
/// - Anade `X-Time-Zone` (zona IANA del dispositivo) a TODAS las peticiones
///   de bienestar: el backend decide que es "hoy" con ella.
/// - Devuelve modelos o lanza un [WellnessException] tipado con el
///   `message` del backend.
class WellnessService {
  final String _base = AppConfig.baseUrl;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  // ── Cuestionario ─────────────────────────────────────────────────────

  /// GET /wellness/questionnaire
  Future<WellnessQuestionnaire> getQuestionnaire() => _request(
        'GET',
        ApiEndpoints.wellnessQuestionnaire,
        parse: (d) => WellnessQuestionnaire.fromJson(_map(d)),
      );

  // ── Atleta ───────────────────────────────────────────────────────────

  /// GET /wellness/me/today — estado de hoy del usuario.
  Future<WellnessTodayStatus> getMyToday() => _request(
        'GET',
        ApiEndpoints.wellnessMeToday,
        parse: (d) => WellnessTodayStatus.fromJson(_map(d)),
      );

  /// POST /wellness/me — el atleta envia el de hoy (201). 409 si ya existe.
  Future<WellnessAssessment> submitMine(
    WellnessAnswers answers, {
    String? teamId,
  }) =>
      _request(
        'POST',
        ApiEndpoints.wellnessMe,
        body: answers.toJson(teamId: teamId),
        parse: (d) => WellnessAssessment.fromJson(_map(d)),
      );

  /// PUT /wellness/{id} — corregir (el atleta, solo el de hoy).
  Future<WellnessAssessment> update(
    String dailyWellnessId,
    WellnessAnswers answers,
  ) =>
      _request(
        'PUT',
        ApiEndpoints.wellnessById(dailyWellnessId),
        body: answers.toJson(includeTeam: false),
        parse: (d) => WellnessAssessment.fromJson(_map(d)),
      );

  /// GET /wellness/{id}
  Future<WellnessAssessment> getById(String dailyWellnessId) => _request(
        'GET',
        ApiEndpoints.wellnessById(dailyWellnessId),
        parse: (d) => WellnessAssessment.fromJson(_map(d)),
      );

  // ── Entrenador ───────────────────────────────────────────────────────

  /// POST /wellness — registro asistido por el entrenador. [assessmentDate]
  /// opcional (por defecto hoy); un dia futuro devuelve 400.
  Future<WellnessAssessment> submitForAthlete({
    required String athleteId,
    required WellnessAnswers answers,
    DateTime? assessmentDate,
    String? teamId,
  }) =>
      _request(
        'POST',
        ApiEndpoints.wellness,
        body: {
          'athleteId': athleteId,
          if (assessmentDate != null)
            'assessmentDate': WellnessDates.formatDay(assessmentDate),
          ...answers.toJson(teamId: teamId),
        },
        parse: (d) => WellnessAssessment.fromJson(_map(d)),
      );

  /// GET /athletes/{athleteId}/wellness — historial.
  Future<WellnessHistory> getAthleteHistory(String athleteId) => _request(
        'GET',
        ApiEndpoints.athleteWellness(athleteId),
        parse: (d) => WellnessHistory.fromJson(_map(d)),
      );

  /// GET /athletes/{athleteId}/wellness/today — 404 si no lo hizo.
  Future<WellnessAssessment> getAthleteToday(String athleteId) => _request(
        'GET',
        ApiEndpoints.athleteWellnessToday(athleteId),
        parse: (d) => WellnessAssessment.fromJson(_map(d)),
      );

  /// GET /athletes/{athleteId}/wellness/{yyyy-MM-dd}
  Future<WellnessAssessment> getAthleteByDate(String athleteId, DateTime day) =>
      _request(
        'GET',
        ApiEndpoints.athleteWellnessByDate(
            athleteId, WellnessDates.formatDay(day)),
        parse: (d) => WellnessAssessment.fromJson(_map(d)),
      );

  /// GET /teams/{teamId}/wellness/summary?date= — sin [date] es hoy.
  Future<TeamWellnessSummary> getTeamSummary(String teamId, {DateTime? date}) =>
      _request(
        'GET',
        ApiEndpoints.teamWellnessSummary(teamId),
        query: date == null ? null : {'date': WellnessDates.formatDay(date)},
        parse: (d) => TeamWellnessSummary.fromJson(_map(d)),
      );

  /// GET /teams/{teamId}/wellness/history?days=&to= — registros del equipo (entrenador).
  Future<TeamWellnessHistory> getTeamHistory(String teamId, {int days = 30, DateTime? to}) =>
      _request(
        'GET',
        ApiEndpoints.teamWellnessHistory(teamId),
        query: {'days': '$days', if (to != null) 'to': WellnessDates.formatDay(to)},
        parse: (d) => TeamWellnessHistory.fromJson(_map(d)),
      );

  // ── Infraestructura ──────────────────────────────────────────────────

  Future<T> _request<T>(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    required T Function(Object data) parse,
  }) async {
    var uri = Uri.parse('$_base$path');
    if (query != null) uri = uri.replace(queryParameters: query);
    final encoded = body == null ? null : jsonEncode(body);

    final http.Response response;
    try {
      // Los avisos globales (403/429) se desactivan: las pantallas de
      // bienestar muestran el `message` del backend.
      response = switch (method) {
        'POST' => await HttpLogger.post(uri,
            headers: _headers, body: encoded, showErrorNotices: false),
        'PUT' => await HttpLogger.put(uri,
            headers: _headers, body: encoded, showErrorNotices: false),
        _ => await HttpLogger.get(uri,
            headers: _headers, showErrorNotices: false),
      };
    } catch (_) {
      throw const WellnessNetworkError(
          'Sin conexión a Internet. Comprueba tu red e inténtalo de nuevo.');
    }

    final json = _decode(response.body);
    final envelope = json == null
        ? null
        : ApiResponse<Object>.fromJson(json, (data) => data);
    final message = envelope?.message;
    final status = response.statusCode;

    if (status >= 200 && status < 300) {
      if (envelope != null && envelope.success && envelope.data != null) {
        try {
          return parse(envelope.data!);
        } catch (_) {
          throw const WellnessNetworkError(
              'La respuesta del servidor no tiene el formato esperado.');
        }
      }
      throw WellnessNetworkError(
          message ?? 'La respuesta del servidor está vacía.',
          statusCode: status);
    }

    throw switch (status) {
      400 => WellnessValidation(
          message ?? 'Revisa las respuestas: hay datos inválidos.',
          fieldErrors: _fieldErrors(json?['data']),
        ),
      401 => WellnessNetworkError(
          message ?? 'Tu sesión expiró. Inicia sesión de nuevo.',
          statusCode: 401),
      403 => WellnessForbidden(
          message ?? 'No tienes permiso para ver esta información.'),
      404 => WellnessNotFound(message ?? 'No se encontró el registro.'),
      409 => WellnessAlreadySubmitted(
          message ?? 'Ya respondiste el cuestionario de hoy.'),
      429 => WellnessNetworkError(
          message ?? 'Espera un minuto e inténtalo de nuevo', statusCode: 429),
      _ => WellnessNetworkError(
          message ?? 'Error en el servidor. Inténtalo más tarde.',
          statusCode: status),
    };
  }

  static Map<String, dynamic>? _decode(String body) {
    if (body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _map(Object data) =>
      data is Map<String, dynamic> ? data : Map<String, dynamic>.from(data as Map);

  /// `data` de un 400: `{ "campo": ["error"] }` → claves normalizadas.
  static Map<String, List<String>> _fieldErrors(Object? data) {
    if (data is! Map) return const {};
    final result = <String, List<String>>{};
    data.forEach((key, value) {
      final normalized = normalizeWellnessField(key.toString());
      final errors = value is List
          ? value.map((e) => e.toString()).toList()
          : [value.toString()];
      result[normalized] = errors;
    });
    return result;
  }
}

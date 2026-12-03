import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/athlete_training.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'time_zone_service.dart';

class TrainingResult<T> {
  final T? data;
  final String? error;
  const TrainingResult({this.data, this.error});
  bool get ok => error == null && data != null;
}

/// Modo entrenamiento del atleta autenticado (`/api/v1/me/training`).
class AthleteTrainingService {
  AthleteTrainingService._();
  static final AthleteTrainingService instance = AthleteTrainingService._();

  String get _base => '${AppConfig.baseUrl}/v1/me/training';
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  Future<TrainingResult<TrainingStreak>> streak() => _call(
        () => HttpLogger.get(Uri.parse('$_base/streak'), headers: _headers, showErrorNotices: false),
        (d) => TrainingStreak.fromJson(d as Map<String, dynamic>),
        'No se pudo cargar tu racha.',
      );

  Future<TrainingResult<TrainingPlayer>> session(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/sessions/$id'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo cargar la sesión.',
      );

  Future<TrainingResult<TrainingPlayer>> start(String id) => _call(
        () => HttpLogger.post(Uri.parse('$_base/sessions/$id/start'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo iniciar la sesión.',
      );

  /// [done]: true (la hizo), false (no la hizo), null (deshacer).
  Future<TrainingResult<bool>> setSection(String sectionId, bool? done) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/sections/$sectionId'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'done': done}),
        ),
        (_) => true,
        'No se pudo guardar el ejercicio.',
      );

  Future<TrainingResult<TrainingFinishResult>> finish(String id) => _call(
        () => HttpLogger.post(Uri.parse('$_base/sessions/$id/finish'), headers: _headers, showErrorNotices: false),
        (d) => TrainingFinishResult.fromJson(d as Map<String, dynamic>),
        'No se pudo terminar la sesión.',
      );

  Future<TrainingResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return TrainingResult(data: parse(body['data']));
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return const TrainingResult(error: 'El servidor aún no tiene el modo entrenamiento. Despliega la API.');
      }
      return TrainingResult(error: message ?? fallback);
    } catch (_) {
      return const TrainingResult(error: 'Sin conexión con el servidor. Revisa tu internet.');
    }
  }
}

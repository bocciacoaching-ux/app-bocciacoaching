import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../data/models/athlete_training.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'auth_service.dart';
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

  /// Inicia la sesión. Si el equipo exige estar en el escenario, se envía la ubicación.
  /// Inicia la sesión. [fatigueRpe]: fatiga percibida al llegar (0-10).
  Future<TrainingResult<TrainingPlayer>> start(String id,
          {double? latitude, double? longitude, double? accuracy, int? fatigueRpe}) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_base/sessions/$id/start'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({
            'latitude': latitude,
            'longitude': longitude,
            'accuracy': accuracy,
            if (fatigueRpe != null) 'fatigueRpe': fatigueRpe,
          }),
        ),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo iniciar la sesión.',
      );

  /// [done]: true (la hizo), false (no la hizo), null (deshacer). [hits]: aciertos de la tanda.
  Future<TrainingResult<TrainingSectionSaved>> setSection(String sectionId, bool? done, {int? hits}) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/sections/$sectionId'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'done': done, 'hits': hits}),
        ),
        (d) => TrainingSectionSaved(
          durationSeconds: d is Map && d['durationSeconds'] is num ? (d['durationSeconds'] as num).toInt() : null,
        ),
        'No se pudo guardar el ejercicio.',
      );

  /// Termina la sesión con la retroalimentación del atleta.
  Future<TrainingResult<TrainingFinishResult>> finish(String id, {int? rpe, int? satisfaction, String? comment}) => _call(
        () => HttpLogger.post(
          Uri.parse('$_base/sessions/$id/finish'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'rpe': rpe, 'satisfaction': satisfaction, 'comment': comment}),
        ),
        (d) => TrainingFinishResult.fromJson(d as Map<String, dynamic>),
        'No se pudo terminar la sesión.',
      );

  /// Sube una foto de evidencia (multipart). Devuelve la sesión actualizada.
  Future<TrainingResult<TrainingPlayer>> uploadPhoto(String id, Uint8List bytes, String fileName) => _call(
        () async {
          final req = http.MultipartRequest('POST', Uri.parse('$_base/sessions/$id/photos'));
          final token = await AuthService.instance.validAccessToken();
          if (token != null) req.headers['Authorization'] = 'Bearer $token';
          req.headers['X-Time-Zone'] = TimeZoneService.instance.timeZone;
          req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName.isEmpty ? 'evidencia.jpg' : fileName));
          return http.Response.fromStream(await req.send());
        },
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo subir la foto.',
      );

  /// RPE (0-10) al terminar un bloque.
  Future<TrainingResult<TrainingPlayer>> setPartRpe(String partId, int rpe) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/parts/$partId/rpe'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'rpe': rpe}),
        ),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo guardar el RPE del bloque.',
      );

  /// Foto de evidencia de un bloque (una por bloque).
  Future<TrainingResult<TrainingPlayer>> uploadPartPhoto(String partId, Uint8List bytes, String fileName) => _call(
        () async {
          final req = http.MultipartRequest('POST', Uri.parse('$_base/parts/$partId/photo'));
          final token = await AuthService.instance.validAccessToken();
          if (token != null) req.headers['Authorization'] = 'Bearer $token';
          req.headers['X-Time-Zone'] = TimeZoneService.instance.timeZone;
          req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName.isEmpty ? 'bloque.jpg' : fileName));
          return http.Response.fromStream(await req.send());
        },
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo subir la foto del bloque.',
      );

  Future<TrainingResult<TrainingPlayer>> deletePartPhoto(String partId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/parts/$partId/photo'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo borrar la foto del bloque.',
      );

  Future<TrainingResult<TrainingPlayer>> deletePhoto(String id, int slot) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/sessions/$id/photos/$slot'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'No se pudo borrar la foto.',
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

class TrainingSectionSaved {
  final int? durationSeconds;
  const TrainingSectionSaved({this.durationSeconds});
}
